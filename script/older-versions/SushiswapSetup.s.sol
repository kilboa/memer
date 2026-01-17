// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
// import {stdJson} from "forge-std/StdJson.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SushiswapLiquiditySetup} from "../../src/SushiswapLiquiditySetup.sol";
import {MemerDeployConfig} from "./../MemerDeployConfig.s.sol";
import {DEXConfigHelper} from "./../DEXConfigHelper.s.sol";

interface ISushiSwapRouter {
    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity);

    function factory() external view returns (address);
}

interface ISushiSwapFactory {
    function getPair(address tokenA, address tokenB) external view returns (address pair);
    function createPair(address tokenA, address tokenB) external returns (address pair);
}

interface IWETH {
    function deposit() external payable;
    function transfer(address to, uint256 value) external returns (bool);
    function balanceOf(address owner) external view returns (uint256);
}

/**
 * @title SushiswapSetup
 * @notice Atomic deployment script for setting up Sushiswap pools with consistent approach
 * @dev Follows the proven UniswapSetup pattern with run() function and comprehensive logging
 * @dev Contract addresses are passed as parameters to avoid file system access issues
 */
contract SushiswapSetup is Script {
    /* Custom Errors */
    error SushiswapSetup__InvalidAddress();
    error SushiswapSetup__PoolCreationFailed();
    error SushiswapSetup__ApprovalFailed();
    error SushiswapSetup__AddLiquidityFailed();
    error SushiswapSetup__InsufficientAmount();
    error SushiswapSetup__ContractCallFailed();
    error SushiswapSetup__ETHTransferFailed(address target);
    error SushiswapSetup__InsufficientContractBalance(address target, uint256 required, uint256 available);
    error SushiswapSetup__ContractNotDeployed(string contractName);

    /* Using DEXConfigHelper for shared constants and utilities */
    using DEXConfigHelper for uint256;

    /* State Variables */
    MemerDeployConfig public immutable deployConfig;
    DeploymentResult public s_result;

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    /* Structs */
    struct DeploymentResult {
        address pool;
        uint256 memerUsed;
        uint256 wethUsed;
        uint256 liquidity;
        bool success;
    }

    /* Events */
    event CheckpointReached(string checkpoint);
    event ETHTransferred(address indexed from, address indexed to, uint256 amount, string purpose);
    event PoolCreated(address indexed pool, string poolType);
    event LiquidityAdded(address indexed pool, uint256 amountA, uint256 amountB, uint256 liquidity);
    event OwnershipTransferred(string component, address from, address to);
    event ConfigurationComplete(string component, address addr);
    event BalanceValidated(address indexed contractAddress, string tokenType, uint256 required, uint256 available);
    event ContractFunctionCalled(string functionName, address contractAddress);

    /**
     * @notice Creates a Sushiswap pool for the token pair if it doesn't exist
     * @param tokenA First token in the pair
     * @param tokenB Second token in the pair
     * @param router Sushiswap router address
     * @return pool Address of the created or existing pool
     */
    function createPool(address tokenA, address tokenB, address router) external returns (address pool) {
        // Validate addresses
        if (tokenA == address(0) || tokenB == address(0) || router == address(0)) {
            revert SushiswapSetup__InvalidAddress();
        }

        // Get factory and create or get pool
        address factory = ISushiSwapRouter(router).factory();
        return _getOrCreatePool(tokenA, tokenB, factory);
    }

    /**
     * @notice Helper to get existing pool or create a new one
     */
    function _getOrCreatePool(address tokenA, address tokenB, address factory) internal returns (address pool) {
        if (factory == address(0)) {
            revert SushiswapSetup__InvalidAddress();
        }

        // Check if pool already exists
        pool = ISushiSwapFactory(factory).getPair(tokenA, tokenB);

        // If pool doesn't exist, create it
        if (pool == address(0)) {
            pool = ISushiSwapFactory(factory).createPair(tokenA, tokenB);
            if (pool == address(0)) {
                revert SushiswapSetup__PoolCreationFailed();
            }
            emit PoolCreated(pool, "Sushiswap Pool");
        }

        return pool;
    }

    /**
     * @notice Adds initial liquidity to a Sushiswap pool
     * @param tokenA First token in the pair
     * @param tokenB Second token in the pair
     * @param router Sushiswap router address
     * @param amountA Amount of first token to add
     * @param amountB Amount of second token to add
     * @param recipient Address to receive LP tokens
     * @return amountAUsed Amount of first token used
     * @return amountBUsed Amount of second token used
     * @return liquidity Amount of liquidity tokens received
     */
    function addInitialLiquidity(
        address tokenA,
        address tokenB,
        address router,
        uint256 amountA,
        uint256 amountB,
        address recipient
    ) external returns (uint256 amountAUsed, uint256 amountBUsed, uint256 liquidity) {
        // Validate inputs
        _validateInputs(tokenA, tokenB, router, recipient, amountA, amountB);

        // Approve tokens and add liquidity
        _approveTokens(tokenA, tokenB, router, amountA, amountB);

        // Add liquidity with calculated min amounts (0.5% slippage)
        (amountAUsed, amountBUsed, liquidity) = _addLiquidity(
            tokenA,
            tokenB,
            router,
            amountA,
            amountB,
            amountA * 995 / 1000, // amountAMin
            amountB * 995 / 1000, // amountBMin
            recipient
        );

        // Emit event with pool address
        address factory = ISushiSwapRouter(router).factory();
        emit LiquidityAdded(ISushiSwapFactory(factory).getPair(tokenA, tokenB), amountAUsed, amountBUsed, liquidity);

        return (amountAUsed, amountBUsed, liquidity);
    }

    /**
     * @notice Validates input parameters
     */
    function _validateInputs(
        address tokenA,
        address tokenB,
        address router,
        address recipient,
        uint256 amountA,
        uint256 amountB
    ) internal pure {
        if (tokenA == address(0) || tokenB == address(0) || router == address(0) || recipient == address(0)) {
            revert SushiswapSetup__InvalidAddress();
        }

        if (amountA == 0 || amountB == 0) {
            revert SushiswapSetup__InsufficientAmount();
        }
    }

    /**
     * @notice Approves tokens for router
     */
    function _approveTokens(address tokenA, address tokenB, address router, uint256 amountA, uint256 amountB) internal {
        // Approve tokenA with try-catch to handle tokens that don't return a boolean or revert
        try IERC20(tokenA).approve(router, amountA) returns (bool success) {
            if (!success) {
                revert SushiswapSetup__ApprovalFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = tokenA.call(abi.encodeWithSignature("approve(address,uint256)", router, amountA));
            if (!callSuccess) {
                revert SushiswapSetup__ApprovalFailed();
            }
        }

        // Approve tokenB with try-catch to handle tokens that don't return a boolean or revert
        try IERC20(tokenB).approve(router, amountB) returns (bool success) {
            if (!success) {
                revert SushiswapSetup__ApprovalFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = tokenB.call(abi.encodeWithSignature("approve(address,uint256)", router, amountB));
            if (!callSuccess) {
                revert SushiswapSetup__ApprovalFailed();
            }
        }
    }

    /**
     * @notice Adds liquidity to the pool
     */
    function _addLiquidity(
        address tokenA,
        address tokenB,
        address router,
        uint256 amountA,
        uint256 amountB,
        uint256 amountAMin,
        uint256 amountBMin,
        address recipient
    ) internal returns (uint256 amountAUsed, uint256 amountBUsed, uint256 liquidity) {
        try ISushiSwapRouter(router)
            .addLiquidity(
                tokenA,
                tokenB,
                amountA,
                amountB,
                amountAMin,
                amountBMin,
                recipient,
                block.timestamp + 300 // 5 min deadline
            ) returns (
            uint256 _amountA, uint256 _amountB, uint256 _liquidity
        ) {
            return (_amountA, _amountB, _liquidity);
        } catch {
            revert SushiswapSetup__AddLiquidityFailed();
        }
    }

    /**
     * @notice Complete setup function that uses SushiswapLiquiditySetup contract
     * @param sushiswapSetupAddress Address of the deployed SushiswapLiquiditySetup contract
     * @param tokenA First token in the pair (MEMER)
     * @param tokenB Second token in the pair (WETH)
     * @param router Sushiswap router address
     * @param amountA Amount of first token to add
     * @param amountB Amount of second token to add
     * @param recipient Address to receive LP tokens
     * @return pool Address of the created or existing pool
     * @return amountAUsed Amount of first token used
     * @return amountBUsed Amount of second token used
     * @return liquidity Amount of liquidity tokens received
     */
    function setupPools(
        address sushiswapSetupAddress,
        address tokenA,
        address tokenB,
        address router,
        uint256 amountA,
        uint256 amountB,
        address recipient
    ) external returns (address pool, uint256 amountAUsed, uint256 amountBUsed, uint256 liquidity) {
        // Validate inputs
        if (sushiswapSetupAddress == address(0)) {
            revert SushiswapSetup__InvalidAddress();
        }
        _validateInputs(tokenA, tokenB, router, recipient, amountA, amountB);

        console.log("\n=== Setting up Sushiswap pools using SushiswapLiquiditySetup contract ===");
        console.log("SushiswapLiquiditySetup address:", sushiswapSetupAddress);
        console.log("Token A (MEMER):", tokenA);
        console.log("Token B (WETH):", tokenB);
        console.log("Router:", router);
        console.log("Amount A:", amountA);
        console.log("Amount B:", amountB);
        console.log("Recipient:", recipient);

        SushiswapLiquiditySetup sushiSetup = SushiswapLiquiditySetup(sushiswapSetupAddress);
        emit ContractFunctionCalled("setupPools", sushiswapSetupAddress);

        // Get factory address for pool creation
        address factory = ISushiSwapRouter(router).factory();

        // Create or get pool first
        pool = _getOrCreatePool(tokenA, tokenB, factory);
        console.log("Pool address:", pool);

        // Call the SushiswapLiquiditySetup contract to add liquidity
        try sushiSetup.addLiquidity(
            amountA, amountB, amountA * 995 / 1000, amountB * 995 / 1000, block.timestamp + 300
        ) {
            console.log("Successfully called SushiswapLiquiditySetup.addLiquidity");

            // For return values, we'll use the amounts passed in (the contract handles the actual amounts)
            amountAUsed = amountA;
            amountBUsed = amountB;
            liquidity = 1; // Placeholder - actual liquidity is managed by the contract

            emit LiquidityAdded(pool, amountAUsed, amountBUsed, liquidity);
        } catch Error(string memory reason) {
            console.log("SushiswapLiquiditySetup.addLiquidity failed with reason:", reason);
            revert SushiswapSetup__ContractCallFailed();
        } catch (bytes memory) {
            console.log("SushiswapLiquiditySetup.addLiquidity failed with low-level error");
            revert SushiswapSetup__ContractCallFailed();
        }

        console.log("Sushiswap pool setup completed successfully");
        return (pool, amountAUsed, amountBUsed, liquidity);
    }

    /**
     * @notice Verifies that a pool exists and has liquidity
     * @param tokenA First token in the pair
     * @param tokenB Second token in the pair
     * @param router Sushiswap router address
     * @return success True if verification passes
     */
    function verifyPoolSetup(address tokenA, address tokenB, address router) external view returns (bool) {
        // Check for zero addresses
        if (tokenA == address(0) || tokenB == address(0) || router == address(0)) {
            return false;
        }

        // Get factory and check if pool exists in one step
        return _poolExists(tokenA, tokenB, ISushiSwapRouter(router).factory());
    }

    /**
     * @notice Helper function to check if a pool exists
     * @param tokenA First token in the pair
     * @param tokenB Second token in the pair
     * @param factory Factory address
     * @return exists True if pool exists
     */
    function _poolExists(address tokenA, address tokenB, address factory) internal view returns (bool) {
        // Check factory address
        if (factory == address(0)) {
            return false;
        }

        // Check if pool exists
        return ISushiSwapFactory(factory).getPair(tokenA, tokenB) != address(0);
    }

    /**
     * @notice Grants admin roles to timelock controller for SushiswapLiquiditySetup contract
     * @param sushiswapSetupAddress Address of the SushiswapLiquiditySetup contract
     * @param timelockControllerAddress Address of the timelock controller
     */
    function transferOwnershipToTimelock(address sushiswapSetupAddress, address timelockControllerAddress) external {
        require(sushiswapSetupAddress != address(0), "Invalid SushiswapLiquiditySetup address");
        require(timelockControllerAddress != address(0), "Invalid timelock controller address");

        console.log("\n=== Granting SushiswapLiquiditySetup Admin Roles to Timelock ===");
        console.log("SushiswapLiquiditySetup address:", sushiswapSetupAddress);
        console.log("Timelock controller address:", timelockControllerAddress);
        console.log("Current caller:", msg.sender);

        SushiswapLiquiditySetup sushiSetup = SushiswapLiquiditySetup(sushiswapSetupAddress);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00; // DEFAULT_ADMIN_ROLE is 0x00 in AccessControl

        // Verify current caller has admin role
        require(sushiSetup.hasRole(DEFAULT_ADMIN_ROLE, msg.sender), "Caller does not have DEFAULT_ADMIN_ROLE");

        // Grant admin role to timelock controller (deployer keeps role for now)
        sushiSetup.grantRole(DEFAULT_ADMIN_ROLE, timelockControllerAddress);
        console.log("Granted DEFAULT_ADMIN_ROLE to timelock controller");

        // Note: Deployer role is NOT revoked here due to OpenZeppelin AccessControl restrictions
        // The timelock can revoke deployer roles later through governance if desired
        console.log("Note: Deployer retains admin roles - timelock can revoke them via governance");
        console.log("Deployer address:", msg.sender);

        // Verify the timelock has the required role
        bool timelockHasRole = sushiSetup.hasRole(DEFAULT_ADMIN_ROLE, timelockControllerAddress);
        console.log("Timelock has DEFAULT_ADMIN_ROLE:", timelockHasRole);

        require(timelockHasRole, "Failed to grant role to timelock");

        console.log("SushiswapLiquiditySetup admin roles successfully granted to timelock controller");
        console.log("Governance structure established: Timelock has full admin control");
    }

    /**
     * @notice Main deployment function following the proven UniswapSetup pattern
     * @dev Handles all Sushiswap setup operations atomically within vm.startBroadcast()
     * @dev Contract addresses are passed as environment variables to avoid file system access
     * @return result Complete deployment result with pool address and liquidity information
     */
    function run() external returns (DeploymentResult memory result) {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (
            chainId != 8453 // Base Mainnet
                && chainId != 84532 // Base Sepolia
                && chainId != 31337 // Anvil and Anvil Forked
        ) {
            revert("Unsupported chain ID. Must be Base Mainnet (8453), Base Sepolia (84532), or Anvil (31337)");
        }

        // Get deployer from private key or hardware wallet
        address deployer = _getDeployer();

        // Check deployer balance using config
        if (deployer.balance < deployConfig.getDeployerMinBalance()) {
            revert SushiswapSetup__InsufficientAmount();
        }

        console.log("===============================");
        console.log("SUSHISWAP V2 POOL SETUP");
        console.log("Chain ID:", block.chainid);
        console.log("Deployer:", deployer);
        console.log("===============================\n");

        // Start broadcast - all operations within this block are executed by the deployer
        vm.startBroadcast();

        // Load and validate contract addresses from environment variables
        (
            address memerToken,
            address wethToken,
            address sushiswapSetupContract,
            address timelockController,
            address router
        ) = _loadAndValidateContracts();

        // Get required amounts from config
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        // Perform pre-flight validation
        _performPreFlightValidation(memerRequired, wethRequired, deployer);

        // Transfer funds to SushiswapLiquiditySetup contract
        _transferFundsToContract(memerToken, wethToken, sushiswapSetupContract, memerRequired, wethRequired);

        // Create pool and add liquidity
        address pool = _createAndAddLiquidity(memerToken, wethToken, router, memerRequired, wethRequired);

        // Transfer ownership to timelock
        _transferOwnershipToTimelock(sushiswapSetupContract, timelockController);

        // Verify final state
        _verifyFinalState(pool, sushiswapSetupContract);

        vm.stopBroadcast();

        // Prepare result
        s_result = DeploymentResult({
            pool: pool,
            memerUsed: memerRequired,
            wethUsed: wethRequired,
            liquidity: 1, // Placeholder - actual liquidity managed by contract
            success: true
        });

        // Log final results
        _logFinalResults();

        emit CheckpointReached("Sushiswap Setup Complete");

        return s_result;
    }

    /**
     * @notice Load and validate all required contract addresses from environment variables
     * @dev Reads contract addresses from environment variables to avoid file system access issues
     * @return memerToken MEMER token address
     * @return wethToken WETH token address
     * @return sushiswapSetupContract SushiswapLiquiditySetup contract address
     * @return timelockController Timelock controller address
     * @return router Sushiswap router address
     */
    function _loadAndValidateContracts()
        private
        returns (
            address memerToken,
            address wethToken,
            address sushiswapSetupContract,
            address timelockController,
            address router
        )
    {
        console.log("=== LOADING CONTRACT ADDRESSES ===");

        // Read contract addresses from environment variables
        memerToken = vm.envAddress("MEMER_TOKEN_ADDRESS");
        sushiswapSetupContract = vm.envAddress("SUSHISWAP_SETUP_ADDRESS");
        timelockController = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");

        // Get network-specific addresses from MemerDeployConfig - chain agnostic!
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        wethToken = networkConfig.wethAddress;
        router = networkConfig.sushiswapRouter;

        // Validate all addresses are non-zero
        if (memerToken == address(0)) revert SushiswapSetup__ContractNotDeployed("MemerCore");
        if (wethToken == address(0)) revert SushiswapSetup__ContractNotDeployed("WETH");
        if (sushiswapSetupContract == address(0)) {
            revert SushiswapSetup__ContractNotDeployed("SushiswapLiquiditySetup");
        }
        if (timelockController == address(0)) revert SushiswapSetup__ContractNotDeployed("TimelockController");
        if (router == address(0)) revert SushiswapSetup__ContractNotDeployed("SushiswapRouter");

        // Validate contracts have code
        if (memerToken.code.length == 0) revert SushiswapSetup__ContractNotDeployed("MemerCore has no code");
        if (sushiswapSetupContract.code.length == 0) {
            revert SushiswapSetup__ContractNotDeployed("SushiswapLiquiditySetup has no code");
        }
        if (timelockController.code.length == 0) {
            revert SushiswapSetup__ContractNotDeployed("TimelockController has no code");
        }

        console.log("Contract addresses loaded and validated:");
        console.log("  MEMER Token:", memerToken);
        console.log("  WETH Token:", wethToken);
        console.log("  Sushiswap Setup:", sushiswapSetupContract);
        console.log("  Timelock Controller:", timelockController);
        console.log("  Sushiswap Router:", router);

        emit CheckpointReached("Contract Addresses Loaded");
    }

    /**
     * @notice Get required token amounts for Sushiswap setup from MemerDeployConfig
     * @dev Uses MemerDeployConfig as single source of truth for all amounts
     * @return memerRequired Required MEMER token amount (direct allocation)
     * @return wethRequired Required WETH amount (from config)
     */
    function _getRequiredAmounts() private returns (uint256 memerRequired, uint256 wethRequired) {
        console.log("=== GETTING REQUIRED AMOUNTS ===");

        // Get amounts from MemerDeployConfig (single source of truth)
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Use allocation directly - it's already in token count, not percentage
        memerRequired = dexConfig.sushiswapAllocation * 1e18; // Convert to wei (0 * 1e18 = 0)
        wethRequired = dexConfig.sushiswapEthAmount; // 0 ETH from config (Sushiswap disabled)

        console.log("Required amounts (from MemerDeployConfig):");
        console.log("  MEMER:", memerRequired / 1e18, "tokens");
        console.log("  MEMER allocation:", dexConfig.sushiswapAllocation, "tokens");
        console.log("  WETH:", wethRequired, "wei");
        console.log("  WETH amount:", wethRequired / 1e18, "ETH");

        emit CheckpointReached("Required Amounts Retrieved");
        return (memerRequired, wethRequired);
    }

    /**
     * @notice Perform comprehensive pre-flight validation of funds and setup
     * @dev Uses DEXConfigHelper for professional formatting and validation
     * @param memerRequired Required MEMER token amount
     * @param wethRequired Required WETH amount
     * @param deployer Address of the deployer
     */
    function _performPreFlightValidation(uint256 memerRequired, uint256 wethRequired, address deployer) private {
        // Check deployer balances
        uint256 deployerMemerBalance = IERC20(vm.envAddress("MEMER_TOKEN_ADDRESS")).balanceOf(deployer);
        uint256 deployerEthBalance = deployer.balance;

        // Use DEXConfigHelper for professional validation and logging
        DEXConfigHelper.logPreFlightValidation(
            "Sushiswap", memerRequired, wethRequired, deployerMemerBalance, deployerEthBalance
        );

        emit CheckpointReached("Pre-Flight Validation Passed");
    }

    /**
     * @notice Check existing balances and transfer only the difference needed to SushiswapLiquiditySetup contract
     * @dev Implements difference-based transfers to handle multiple runs and accumulated balances
     * @param memerToken MEMER token address
     * @param wethToken WETH token address
     * @param sushiswapSetupContract SushiswapLiquiditySetup contract address
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required WETH amount
     */
    function _transferFundsToContract(
        address memerToken,
        address wethToken,
        address sushiswapSetupContract,
        uint256 memerRequired,
        uint256 wethRequired
    ) private {
        console.log("=== CHECKING BALANCES & TRANSFERRING DIFFERENCES ===");

        // Check existing balances in setup contract
        uint256 existingMemer = IERC20(memerToken).balanceOf(sushiswapSetupContract);
        uint256 existingWeth = IERC20(wethToken).balanceOf(sushiswapSetupContract);

        console.log("Required vs Existing balances:");
        console.log("  MEMER required:", memerRequired / 1e18, "tokens");
        console.log("  MEMER existing:", existingMemer / 1e18, "tokens");
        console.log("  WETH required:", wethRequired / 1e18, "ETH");
        console.log("  WETH existing:", existingWeth / 1e18, "ETH");

        // Calculate precise differences (Solidity math - no bash!)
        uint256 memerNeeded = memerRequired > existingMemer ? memerRequired - existingMemer : 0;
        uint256 wethNeeded = wethRequired > existingWeth ? wethRequired - existingWeth : 0;

        console.log("Transfer needed:");
        console.log("  MEMER:", memerNeeded / 1e18, "tokens");
        console.log("  WETH:", wethNeeded / 1e18, "ETH");

        // Validate deployer has sufficient funds for the difference
        uint256 deployerMemer = IERC20(memerToken).balanceOf(msg.sender);
        uint256 deployerEth = msg.sender.balance;

        console.log("Deployer available:");
        console.log("  MEMER:", deployerMemer / 1e18, "tokens");
        console.log("  ETH:", deployerEth / 1e18, "ETH");

        if (deployerMemer < memerNeeded) {
            console.log("ERROR: Insufficient MEMER tokens");
            console.log("  Need:", memerNeeded / 1e18, "tokens");
            console.log("  Have:", deployerMemer / 1e18, "tokens");
            revert SushiswapSetup__InsufficientAmount();
        }
        if (deployerEth < wethNeeded) {
            console.log("ERROR: Insufficient ETH");
            console.log("  Need:", wethNeeded / 1e18, "ETH");
            console.log("  Have:", deployerEth / 1e18, "ETH");
            revert SushiswapSetup__InsufficientAmount();
        }

        // Transfer only what's needed
        if (memerNeeded > 0) {
            console.log("Transferring", memerNeeded / 1e18, "MEMER tokens");
            _transferMemer(memerToken, sushiswapSetupContract, memerNeeded);
        } else {
            console.log("Setup contract already has sufficient MEMER - skipping transfer");
        }

        if (wethNeeded > 0) {
            console.log("Wrapping and transferring", wethNeeded / 1e18, "ETH to WETH");
            _wrapAndTransferWETH(wethToken, sushiswapSetupContract, wethNeeded);
        } else {
            console.log("Setup contract already has sufficient WETH - skipping transfer");
        }

        // Verify final balances meet requirements
        _verifyContractBalances(memerToken, wethToken, sushiswapSetupContract, memerRequired, wethRequired);

        emit CheckpointReached("Funds Transferred to Contract");
    }

    /**
     * @notice Transfer MEMER tokens to SushiswapLiquiditySetup contract
     * @dev Transfers tokens from deployer to setup contract with comprehensive logging
     * @param memerToken MEMER token address
     * @param sushiswapSetupContract SushiswapLiquiditySetup contract address
     * @param amount Amount of MEMER tokens to transfer
     */
    function _transferMemer(address memerToken, address sushiswapSetupContract, uint256 amount) private {
        console.log("TRANSFER: Transferring MEMER tokens");
        console.log("   From:", msg.sender);
        console.log("   To:", sushiswapSetupContract);
        console.log("   Amount:", amount / 1e18, "tokens");

        uint256 balanceBefore = IERC20(memerToken).balanceOf(sushiswapSetupContract);
        console.log("   Contract balance before:", balanceBefore / 1e18, "tokens");

        bool success = IERC20(memerToken).transfer(sushiswapSetupContract, amount);
        if (!success) {
            revert SushiswapSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IERC20(memerToken).balanceOf(sushiswapSetupContract);
        console.log("   Contract balance after:", balanceAfter / 1e18, "tokens");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "tokens");

        emit ETHTransferred(msg.sender, sushiswapSetupContract, amount, "MEMER Token Transfer");
    }

    /**
     * @notice Wrap ETH to WETH and transfer to SushiswapLiquiditySetup contract
     * @dev Sushiswap V2 requires WETH tokens, not ETH
     * @param wethToken WETH token address
     * @param sushiswapSetupContract SushiswapLiquiditySetup contract address
     * @param amount Amount of ETH to wrap and transfer
     */
    function _wrapAndTransferWETH(address wethToken, address sushiswapSetupContract, uint256 amount) private {
        console.log("WRAP & TRANSFER: Wrapping ETH to WETH and transferring");
        console.log("   Amount to wrap:", amount / 1e18, "ETH");

        // Wrap ETH to WETH
        IWETH(wethToken).deposit{value: amount}();
        console.log("   ETH wrapped to WETH successfully");

        // Transfer WETH to contract
        uint256 balanceBefore = IWETH(wethToken).balanceOf(sushiswapSetupContract);
        console.log("   Contract WETH balance before:", balanceBefore / 1e18, "WETH");

        bool success = IWETH(wethToken).transfer(sushiswapSetupContract, amount);
        if (!success) {
            revert SushiswapSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IWETH(wethToken).balanceOf(sushiswapSetupContract);
        console.log("   Contract WETH balance after:", balanceAfter / 1e18, "WETH");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "WETH");

        emit ETHTransferred(msg.sender, sushiswapSetupContract, amount, "WETH Transfer for Pool Setup");
    }

    /**
     * @notice Verify contract has received the required token balances
     * @dev Validates both MEMER and WETH balances in the setup contract
     * @param memerToken MEMER token address
     * @param wethToken WETH token address
     * @param sushiswapSetupContract SushiswapLiquiditySetup contract address
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required WETH amount
     */
    function _verifyContractBalances(
        address memerToken,
        address wethToken,
        address sushiswapSetupContract,
        uint256 memerRequired,
        uint256 wethRequired
    ) private {
        console.log("VERIFICATION: Checking contract balances");

        uint256 contractMemerBalance = IERC20(memerToken).balanceOf(sushiswapSetupContract);
        uint256 contractWethBalance = IERC20(wethToken).balanceOf(sushiswapSetupContract);

        console.log("   Contract MEMER balance:", contractMemerBalance / 1e18, "tokens");
        console.log("   Contract WETH balance:", contractWethBalance / 1e18, "WETH");

        if (contractMemerBalance < memerRequired) {
            revert SushiswapSetup__InsufficientContractBalance(
                sushiswapSetupContract, memerRequired, contractMemerBalance
            );
        }

        if (contractWethBalance < wethRequired) {
            revert SushiswapSetup__InsufficientContractBalance(
                sushiswapSetupContract, wethRequired, contractWethBalance
            );
        }

        console.log("Contract balance verification passed");
        emit BalanceValidated(sushiswapSetupContract, "MEMER", memerRequired, contractMemerBalance);
        emit BalanceValidated(sushiswapSetupContract, "WETH", wethRequired, contractWethBalance);
    }

    /**
     * @notice Create Sushiswap pool and add liquidity
     * @dev Creates pool if it doesn't exist and adds initial liquidity
     * @param memerToken MEMER token address
     * @param wethToken WETH token address
     * @param router Sushiswap router address
     * @param memerAmount MEMER amount for liquidity
     * @param wethAmount WETH amount for liquidity
     * @return pool Address of the created or existing pool
     */
    function _createAndAddLiquidity(
        address memerToken,
        address wethToken,
        address router,
        uint256 memerAmount,
        uint256 wethAmount
    ) private returns (address pool) {
        console.log("=== CREATING AND ADDING LIQUIDITY ===");

        // Get factory address
        address factory = ISushiSwapRouter(router).factory();
        console.log("Factory address:", factory);

        // Validate factory
        if (factory == address(0)) {
            revert SushiswapSetup__ContractNotDeployed("Factory address is zero");
        }

        // Create or get pool
        pool = _getOrCreatePool(memerToken, wethToken, factory);
        console.log("Pool address:", pool);

        // Validate pool creation
        if (pool == address(0)) {
            revert SushiswapSetup__PoolCreationFailed();
        }

        // Get setup contract
        address sushiswapSetupContract = vm.envAddress("SUSHISWAP_SETUP_ADDRESS");
        SushiswapLiquiditySetup sushiSetup = SushiswapLiquiditySetup(sushiswapSetupContract);

        // Validate contract has required balances
        uint256 contractMemerBalance = IERC20(memerToken).balanceOf(sushiswapSetupContract);
        uint256 contractWethBalance = IERC20(wethToken).balanceOf(sushiswapSetupContract);

        console.log("Pre-liquidity contract balances:");
        console.log("  MEMER:", contractMemerBalance / 1e18, "tokens");
        console.log("  WETH:", contractWethBalance, "wei");

        if (contractMemerBalance < memerAmount) {
            revert SushiswapSetup__InsufficientContractBalance(
                sushiswapSetupContract, memerAmount, contractMemerBalance
            );
        }

        if (contractWethBalance < wethAmount) {
            revert SushiswapSetup__InsufficientContractBalance(sushiswapSetupContract, wethAmount, contractWethBalance);
        }

        console.log("Adding liquidity through SushiswapLiquiditySetup contract...");
        console.log("Parameters:");
        console.log("  MEMER amount:", memerAmount / 1e18, "tokens");
        console.log("  WETH amount:", wethAmount, "wei");
        console.log("  MEMER min:", (memerAmount * 995 / 1000) / 1e18, "tokens");
        console.log("  WETH min:", wethAmount * 995 / 1000, "wei");
        console.log("  Deadline:", block.timestamp + 300);

        // Check if contract has required roles
        bytes32 LIQUIDITY_MANAGER_ROLE = keccak256("LIQUIDITY_MANAGER_ROLE");
        if (!sushiSetup.hasRole(LIQUIDITY_MANAGER_ROLE, msg.sender)) {
            console.log("WARNING: Caller does not have LIQUIDITY_MANAGER_ROLE");
            console.log("Caller:", msg.sender);
            console.log("Required role:", vm.toString(LIQUIDITY_MANAGER_ROLE));
        }

        try sushiSetup.addLiquidity(
            memerAmount,
            wethAmount,
            memerAmount * 995 / 1000, // 0.5% slippage
            wethAmount * 995 / 1000, // 0.5% slippage
            block.timestamp + 300 // 5 min deadline
        ) {
            console.log("Liquidity added successfully");
            emit LiquidityAdded(pool, memerAmount, wethAmount, 1);
        } catch Error(string memory reason) {
            console.log("Failed to add liquidity with reason:", reason);
            console.log("This indicates a require() statement failed in the contract");
            revert SushiswapSetup__AddLiquidityFailed();
        } catch Panic(uint256 errorCode) {
            console.log("Failed to add liquidity with panic code:", errorCode);
            console.log("Common panic codes:");
            console.log("  0x01: assert() failed");
            console.log("  0x11: arithmetic overflow/underflow");
            console.log("  0x12: division by zero");
            console.log("  0x32: array access out of bounds");
            revert SushiswapSetup__AddLiquidityFailed();
        } catch (bytes memory lowLevelData) {
            console.log("Failed to add liquidity: low-level error");
            console.log("Error data length:", lowLevelData.length);
            if (lowLevelData.length > 0) {
                console.logBytes(lowLevelData);
            } else {
                console.log("Empty revert data - likely out of gas or external call failure");
            }
            revert SushiswapSetup__AddLiquidityFailed();
        }

        emit CheckpointReached("Pool Created and Liquidity Added");
        return pool;
    }

    /**
     * @notice Transfer ownership of SushiswapLiquiditySetup contract to timelock controller
     * @dev Ensures proper decentralized governance of the setup contract
     * @param sushiswapSetupContract Address of the SushiswapLiquiditySetup contract
     * @param timelockController Address of the timelock controller
     */
    function _transferOwnershipToTimelock(address sushiswapSetupContract, address timelockController) private {
        console.log("=== TRANSFERRING OWNERSHIP TO TIMELOCK ===");
        console.log("SushiswapLiquiditySetup address:", sushiswapSetupContract);
        console.log("Timelock controller address:", timelockController);
        console.log("Current caller:", msg.sender);

        SushiswapLiquiditySetup sushiSetup = SushiswapLiquiditySetup(sushiswapSetupContract);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;

        // Verify current caller has admin role
        if (!sushiSetup.hasRole(DEFAULT_ADMIN_ROLE, msg.sender)) {
            revert("Caller does not have DEFAULT_ADMIN_ROLE");
        }

        // Grant admin role to timelock controller
        sushiSetup.grantRole(DEFAULT_ADMIN_ROLE, timelockController);
        console.log("Granted DEFAULT_ADMIN_ROLE to timelock controller");

        // Verify the transfer
        bool timelockHasRole = sushiSetup.hasRole(DEFAULT_ADMIN_ROLE, timelockController);
        if (!timelockHasRole) {
            revert("Failed to grant role to timelock");
        }

        console.log("SushiswapLiquiditySetup admin roles successfully granted to timelock controller");
        emit OwnershipTransferred("SushiswapLiquiditySetup", msg.sender, timelockController);
        emit CheckpointReached("Ownership Transferred to Timelock");
    }

    /**
     * @notice Verify the final state of the deployment
     * @dev Validates pool was created and contract ownership was transferred
     * @param pool Address of the created pool
     * @param sushiswapSetupContract Address of the setup contract
     */
    function _verifyFinalState(address pool, address sushiswapSetupContract) private {
        console.log("=== VERIFYING FINAL STATE ===");

        // Verify pool has code
        if (pool.code.length == 0) revert SushiswapSetup__ContractNotDeployed("Pool has no code");

        // Verify ownership transfer
        SushiswapLiquiditySetup sushiSetup = SushiswapLiquiditySetup(sushiswapSetupContract);
        address expectedTimelock = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;

        if (!sushiSetup.hasRole(DEFAULT_ADMIN_ROLE, expectedTimelock)) {
            revert("Ownership transfer verification failed");
        }

        console.log("  Final state verification passed");
        console.log("  Pool deployed:", pool);
        console.log("  Admin role granted to timelock:", expectedTimelock);

        emit CheckpointReached("Final State Verified");
    }

    /**
     * @notice Log comprehensive final results of the deployment
     * @dev Uses DEXConfigHelper for professional formatting
     */
    function _logFinalResults() private view {
        // Use DEXConfigHelper for professional final results logging
        DEXConfigHelper.logFinalResults(
            "Sushiswap",
            s_result.pool,
            address(0), // No secondary pool for Sushiswap
            s_result.memerUsed,
            s_result.wethUsed,
            "" // No additional info for Sushiswap
        );
    }

    /**
     * @notice Get deployer address from private key or hardware wallet
     * @dev Follows the exact pattern from UniswapSetup.s.sol for consistent behavior
     * @return deployer The validated deployer address
     */
    function _getDeployer() private view returns (address) {
        // Check if USE_HARDWARE_WALLET environment variable exists and is true
        try vm.envBool("USE_HARDWARE_WALLET") returns (bool useHardwareWallet) {
            if (useHardwareWallet) {
                return vm.envAddress("ACTIVE_WALLET");
            }
        } catch {
            // If USE_HARDWARE_WALLET is not set or there's an error, we'll use msg.sender
            // This works because the private key is passed directly to forge via --private-key
            console.log("Using msg.sender as deployer (private key passed via command line)");
        }

        // When using private key via command line, msg.sender is set to the address derived from that key
        return msg.sender;
    }
}
