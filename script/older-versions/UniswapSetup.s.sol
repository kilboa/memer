// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
// import {stdJson} from "forge-std/StdJson.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {UniswapLiquiditySetup} from "../../src/UniswapLiquiditySetup.sol";
import {PriceCalculationLib} from "../../src/libraries/PriceCalculationLib.sol";
import {DEXConfigHelper} from "./../DEXConfigHelper.s.sol";
import {MemerDeployConfig} from "./../MemerDeployConfig.s.sol";

interface IUniswapV3Factory {
    function createPool(address tokenA, address tokenB, uint24 fee) external returns (address pool);
}

interface IUniswapV3Pool {
    function initialize(uint160 sqrtPriceX96) external;
}

interface IWETH {
    function deposit() external payable;
    function transfer(address to, uint256 value) external returns (bool);
    function balanceOf(address owner) external view returns (uint256);
}

interface INonfungiblePositionManager {
    struct MintParams {
        address token0;
        address token1;
        uint24 fee;
        int24 tickLower;
        int24 tickUpper;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        address recipient;
        uint256 deadline;
    }

    function mint(MintParams calldata params)
        external
        payable
        returns (uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1);
}

/**
 * @title UniswapSetup
 * @notice Atomic deployment script for setting up Uniswap V3 pools with consistent price calculations
 * @dev Follows the proven IntegratedMemerDeploy pattern with run() function and comprehensive logging
 * @dev Contract addresses are passed as parameters to avoid file system access issues
 */
contract UniswapSetup is Script {
    using PriceCalculationLib for uint256;
    using DEXConfigHelper for uint256;

    /* Custom Errors */
    error UniswapSetup__InvalidAddress();
    error UniswapSetup__PoolCreationFailed();
    error UniswapSetup__PoolInitializationFailed();
    error UniswapSetup__ApprovalFailed();
    error UniswapSetup__AddLiquidityFailed();
    error UniswapSetup__InsufficientAmount();
    error UniswapSetup__ETHTransferFailed(address target);
    error UniswapSetup__InsufficientContractBalance(address target, uint256 required, uint256 available);
    error UniswapSetup__ContractNotDeployed(string contractName);

    /* Constant Pool Fee Tiers */
    uint24 private constant FEE_TIER_LOW = 3000; // 0.3%
    uint24 private constant FEE_TIER_HIGH = 10000; // 1%

    /* V3 Tick Constants for Full Range Liquidity */
    int24 private constant MIN_TICK = -887272; // Full range lower
    int24 private constant MAX_TICK = 887272; // Full range upper

    /* State Variables */
    MemerDeployConfig public immutable deployConfig;
    DeploymentResult public s_result;

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    /* Structs */
    struct DeploymentResult {
        address lowFeePool;
        address highFeePool;
        uint160 sqrtPriceX96;
        uint256 memerUsed;
        uint256 wethUsed;
        bool success;
    }

    /* Events */
    event CheckpointReached(string checkpoint);
    event ETHTransferred(address indexed from, address indexed to, uint256 amount, string purpose);
    event PoolCreated(address indexed pool, uint24 fee, string poolType);
    event PoolInitialized(address indexed pool, uint160 sqrtPriceX96);
    event LiquidityAdded(address indexed pool, uint256 tokenId, uint256 amount0, uint256 amount1, uint128 liquidity);
    event PriceCalculated(uint256 memerAmount, uint256 wethAmount, uint160 sqrtPriceX96);
    event OwnershipTransferred(string component, address from, address to);
    event ConfigurationComplete(string component, address addr);
    event BalanceValidated(address indexed contractAddress, string tokenType, uint256 required, uint256 available);

    /**
     * @notice Main deployment function following the proven IntegratedMemerDeploy pattern
     * @dev Handles all Uniswap setup operations atomically within vm.startBroadcast()
     * @dev Contract addresses are passed as environment variables to avoid file system access
     * @return result Complete deployment result with pool addresses and price information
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

        // Get deployer from private key or hardware wallet - CRITICAL for proper ETH transfers
        address deployer = _getDeployer();

        // Check deployer balance using config - following IntegratedMemerDeploy pattern
        if (deployer.balance < deployConfig.getDeployerMinBalance()) {
            revert UniswapSetup__InsufficientAmount();
        }

        console.log("===============================");
        console.log("UNISWAP V3 POOL SETUP");
        console.log("Chain ID:", block.chainid);
        console.log("Deployer:", deployer);
        console.log("===============================\n");

        // Start broadcast - all operations within this block are executed by the deployer
        vm.startBroadcast();

        // Load and validate contract addresses from environment variables
        (
            address memerToken,
            address wethToken,
            address uniswapSetupContract,
            address timelockController,
            address factory
        ) = _loadAndValidateContracts();

        // Get required amounts from config
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        // Perform pre-flight validation
        _performPreFlightValidation(memerRequired, wethRequired, deployer);

        // Transfer funds to UniswapLiquiditySetup contract
        _transferFundsToContract(memerToken, uniswapSetupContract, memerRequired, wethRequired);

        // Create and initialize pools
        (address lowFeePool, address highFeePool, uint160 sqrtPriceX96) =
            _createAndInitializePools(memerToken, wethToken, factory, memerRequired, wethRequired);

        // Transfer ownership to timelock
        _transferOwnershipToTimelock(uniswapSetupContract, timelockController);

        // Verify final state
        _verifyFinalState(lowFeePool, highFeePool, uniswapSetupContract);

        vm.stopBroadcast();

        // Prepare result
        s_result = DeploymentResult({
            lowFeePool: lowFeePool,
            highFeePool: highFeePool,
            sqrtPriceX96: sqrtPriceX96,
            memerUsed: memerRequired,
            wethUsed: wethRequired,
            success: true
        });

        // Log final results
        _logFinalResults();

        emit CheckpointReached("Uniswap Setup Complete");

        return s_result;
    }

    /**
     * @notice Load and validate all required contract addresses from environment variables
     * @dev Reads contract addresses from environment variables to avoid file system access issues
     * @return memerToken MEMER token address
     * @return wethToken WETH token address
     * @return uniswapSetupContract UniswapLiquiditySetup contract address
     * @return timelockController Timelock controller address
     * @return factory Uniswap V3 factory address
     */
    function _loadAndValidateContracts()
        private
        returns (
            address memerToken,
            address wethToken,
            address uniswapSetupContract,
            address timelockController,
            address factory
        )
    {
        console.log("=== LOADING CONTRACT ADDRESSES ===");

        // Read contract addresses from environment variables
        memerToken = vm.envAddress("MEMER_TOKEN_ADDRESS");
        uniswapSetupContract = vm.envAddress("UNISWAP_SETUP_ADDRESS");
        timelockController = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");

        // Get network-specific addresses from MemerDeployConfig - chain agnostic!
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        wethToken = networkConfig.wethAddress;
        factory = networkConfig.uniswapV3Factory;

        // Validate all addresses are non-zero
        if (memerToken == address(0)) revert UniswapSetup__ContractNotDeployed("MemerCore");
        if (wethToken == address(0)) revert UniswapSetup__ContractNotDeployed("WETH");
        if (uniswapSetupContract == address(0)) revert UniswapSetup__ContractNotDeployed("UniswapLiquiditySetup");
        if (timelockController == address(0)) revert UniswapSetup__ContractNotDeployed("TimelockController");
        if (factory == address(0)) revert UniswapSetup__ContractNotDeployed("UniswapV3Factory");

        // Validate contracts have code
        if (memerToken.code.length == 0) revert UniswapSetup__ContractNotDeployed("MemerCore has no code");
        if (uniswapSetupContract.code.length == 0) {
            revert UniswapSetup__ContractNotDeployed("UniswapLiquiditySetup has no code");
        }
        if (timelockController.code.length == 0) {
            revert UniswapSetup__ContractNotDeployed("TimelockController has no code");
        }

        console.log("Contract addresses loaded and validated:");
        console.log("  MEMER Token:", memerToken);
        console.log("  WETH Token:", wethToken);
        console.log("  Uniswap Setup:", uniswapSetupContract);
        console.log("  Timelock Controller:", timelockController);
        console.log("  Uniswap Factory:", factory);

        emit CheckpointReached("Contract Addresses Loaded");
    }

    /**
     * @notice Get required token amounts from MemerDeployConfig
     * @dev Uses MemerDeployConfig as the single source of truth for required amounts
     * @return memerRequired Required MEMER token amount
     * @return wethRequired Required WETH/ETH amount
     */
    function _getRequiredAmounts() private returns (uint256 memerRequired, uint256 wethRequired) {
        console.log("=== GETTING REQUIRED AMOUNTS ===");

        // Get amounts directly from MemerDeployConfig (single source of truth)
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();
        memerRequired = dexConfig.uniswapAllocation * 1e18; // Convert to wei (320M MEMER)
        wethRequired = dexConfig.uniswapEthAmount; // 1.2 ETH

        console.log("Required amounts (from MemerDeployConfig):");
        console.log("  MEMER:", memerRequired / 1e18, "tokens");
        console.log("  MEMER allocation:", dexConfig.uniswapAllocation / 1e6, "M tokens");
        console.log("  ETH:", wethRequired / 1e18, "ETH");

        emit CheckpointReached("Required Amounts Retrieved");
    }

    /**
     * @notice Perform comprehensive pre-flight validation of funds and setup
     * @dev Validates deployer has sufficient funds and contracts are properly configured
     * @param memerRequired Required MEMER token amount
     * @param wethRequired Required WETH/ETH amount
     * @param deployer Address of the deployer
     */
    function _performPreFlightValidation(uint256 memerRequired, uint256 wethRequired, address deployer) private {
        // Check deployer balances
        uint256 deployerMemerBalance = IERC20(vm.envAddress("MEMER_TOKEN_ADDRESS")).balanceOf(deployer);
        uint256 deployerEthBalance = deployer.balance;

        // Use helper for professional formatted validation
        DEXConfigHelper.logPreFlightValidation(
            "Uniswap", memerRequired, wethRequired, deployerMemerBalance, deployerEthBalance
        );

        // Emit balance validation events for compatibility
        emit BalanceValidated(deployer, "MEMER", memerRequired, deployerMemerBalance);
        emit BalanceValidated(deployer, "ETH", wethRequired, deployerEthBalance);

        emit CheckpointReached("Pre-Flight Validation Passed");
    }

    /**
     * @notice Check existing balances and transfer only the difference needed to UniswapLiquiditySetup contract
     * @dev Implements difference-based transfers to handle multiple runs and accumulated balances
     * @param memerToken MEMER token address
     * @param uniswapSetupContract UniswapLiquiditySetup contract address
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required ETH amount
     */
    function _transferFundsToContract(
        address memerToken,
        address uniswapSetupContract,
        uint256 memerRequired,
        uint256 wethRequired
    ) private {
        console.log("=== CHECKING BALANCES & TRANSFERRING DIFFERENCES ===");

        // Check existing balances in setup contract
        uint256 existingMemer = IERC20(memerToken).balanceOf(uniswapSetupContract);
        uint256 existingEth = uniswapSetupContract.balance;

        console.log("Required vs Existing balances:");
        console.log("  MEMER required:", memerRequired / 1e18, "tokens");
        console.log("  MEMER existing:", existingMemer / 1e18, "tokens");
        console.log("  ETH required:", wethRequired / 1e18, "ETH");
        console.log("  ETH existing:", existingEth / 1e18, "ETH");

        // Calculate precise differences (Solidity math - no bash!)
        uint256 memerNeeded = memerRequired > existingMemer ? memerRequired - existingMemer : 0;
        uint256 ethNeeded = wethRequired > existingEth ? wethRequired - existingEth : 0;

        console.log("Transfer needed:");
        console.log("  MEMER:", memerNeeded / 1e18, "tokens");
        console.log("  ETH:", ethNeeded / 1e18, "ETH");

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
            revert UniswapSetup__InsufficientAmount();
        }
        if (deployerEth < ethNeeded) {
            console.log("ERROR: Insufficient ETH");
            console.log("  Need:", ethNeeded / 1e18, "ETH");
            console.log("  Have:", deployerEth / 1e18, "ETH");
            revert UniswapSetup__InsufficientAmount();
        }

        // Transfer only what's needed
        if (memerNeeded > 0) {
            console.log("Transferring", memerNeeded / 1e18, "MEMER tokens");
            _transferMemer(memerToken, uniswapSetupContract, memerNeeded);
        } else {
            console.log("Setup contract already has sufficient MEMER - skipping transfer");
        }

        if (ethNeeded > 0) {
            console.log("Transferring", ethNeeded / 1e18, "ETH");
            _transferETH(uniswapSetupContract, ethNeeded);
        } else {
            console.log("Setup contract already has sufficient ETH - skipping transfer");
        }

        // Verify final balances meet requirements
        _verifyContractBalances(memerToken, uniswapSetupContract, memerRequired, wethRequired);

        emit CheckpointReached("Funds Transferred to Contract");
    }

    /**
     * @notice Transfer MEMER tokens to UniswapLiquiditySetup contract
     * @dev Transfers tokens from deployer to setup contract with comprehensive logging
     * @param memerToken MEMER token address
     * @param uniswapSetupContract UniswapLiquiditySetup contract address
     * @param amount Amount of MEMER tokens to transfer
     */
    function _transferMemer(address memerToken, address uniswapSetupContract, uint256 amount) private {
        console.log("TRANSFER: Transferring MEMER tokens");
        console.log("   From:", msg.sender);
        console.log("   To:", uniswapSetupContract);
        console.log("   Amount:", amount / 1e18, "tokens");

        uint256 balanceBefore = IERC20(memerToken).balanceOf(uniswapSetupContract);
        console.log("   Contract balance before:", balanceBefore / 1e18, "tokens");

        bool success = IERC20(memerToken).transfer(uniswapSetupContract, amount);
        if (!success) {
            revert UniswapSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IERC20(memerToken).balanceOf(uniswapSetupContract);
        console.log("   Contract balance after:", balanceAfter / 1e18, "tokens");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "tokens");

        emit ETHTransferred(msg.sender, uniswapSetupContract, amount, "MEMER Token Transfer");
    }

    /**
     * @notice Transfer ETH to UniswapLiquiditySetup contract
     * @dev Sends ETH from deployer to setup contract with comprehensive logging and validation
     * @param target UniswapLiquiditySetup contract address
     * @param amount Amount of ETH to transfer in wei
     */
    function _transferETH(address target, uint256 amount) private {
        console.log("TRANSFER: Transferring ETH");
        console.log("   From:", msg.sender);
        console.log("   To:", target);
        console.log("   Amount:", amount / 1e18, "ETH");
        console.log("   Amount (wei):", amount);

        // Check deployer has sufficient balance
        uint256 deployerBalance = msg.sender.balance;
        if (deployerBalance < amount) {
            revert UniswapSetup__InsufficientContractBalance(msg.sender, amount, deployerBalance);
        }

        uint256 balanceBefore = target.balance;
        console.log("   Contract balance before:", balanceBefore / 1e18, "ETH");

        // Use the proven _sendETH pattern from IntegratedMemerDeploy
        _sendETH(target, amount);

        uint256 balanceAfter = target.balance;
        console.log("   Contract balance after:", balanceAfter / 1e18, "ETH");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "ETH");

        emit ETHTransferred(msg.sender, target, amount, "ETH Transfer for Pool Setup");
    }

    /**
     * @notice Send ETH to target address with error handling
     * @dev Uses the proven pattern from IntegratedMemerDeploy.s.sol
     * @param target Address to send ETH to
     * @param amount Amount of ETH to send in wei
     */
    function _sendETH(address target, uint256 amount) private {
        (bool success,) = target.call{value: amount}("");
        if (!success) revert UniswapSetup__ETHTransferFailed(target);
    }

    /**
     * @notice Verify contract has received the required token balances
     * @dev Validates both MEMER and ETH balances in the setup contract
     * @param memerToken MEMER token address
     * @param uniswapSetupContract UniswapLiquiditySetup contract address
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required ETH amount
     */
    function _verifyContractBalances(
        address memerToken,
        address uniswapSetupContract,
        uint256 memerRequired,
        uint256 wethRequired
    ) private {
        console.log("VERIFICATION: Checking contract balances");

        uint256 contractMemerBalance = IERC20(memerToken).balanceOf(uniswapSetupContract);
        uint256 contractEthBalance = uniswapSetupContract.balance;

        console.log("   Contract MEMER balance:", contractMemerBalance / 1e18, "tokens");
        console.log("   Contract ETH balance:", contractEthBalance / 1e18, "ETH");

        if (contractMemerBalance < memerRequired) {
            revert UniswapSetup__InsufficientContractBalance(uniswapSetupContract, memerRequired, contractMemerBalance);
        }

        if (contractEthBalance < wethRequired) {
            revert UniswapSetup__InsufficientContractBalance(uniswapSetupContract, wethRequired, contractEthBalance);
        }

        console.log("Contract balance verification passed");
        emit BalanceValidated(uniswapSetupContract, "MEMER", memerRequired, contractMemerBalance);
        emit BalanceValidated(uniswapSetupContract, "ETH", wethRequired, contractEthBalance);
    }

    /**
     * @notice Create and initialize Uniswap V3 pools with calculated prices
     * @dev Creates both low-fee (0.3%) and high-fee (1%) pools with consistent pricing
     * @param tokenA First token in the pair (MEMER)
     * @param tokenB Second token in the pair (WETH)
     * @param factory Uniswap V3 factory address
     * @param memerAmount MEMER token amount for price calculation
     * @param wethAmount WETH amount for price calculation
     * @return lowFeePool Address of the 0.3% fee pool
     * @return highFeePool Address of the 1% fee pool
     * @return sqrtPriceX96 Calculated initial price
     */
    function _createAndInitializePools(
        address tokenA,
        address tokenB,
        address factory,
        uint256 memerAmount,
        uint256 wethAmount
    ) private returns (address lowFeePool, address highFeePool, uint160 sqrtPriceX96) {
        console.log("=== CREATING AND INITIALIZING POOLS ===");

        // Calculate sqrtPriceX96 using shared library
        sqrtPriceX96 = PriceCalculationLib.calculateSqrtPriceX96(memerAmount, wethAmount);
        console.log("Calculated sqrtPriceX96:", sqrtPriceX96);
        emit PriceCalculated(memerAmount, wethAmount, sqrtPriceX96);

        // Create pools
        (lowFeePool, highFeePool) = _createPools(tokenA, tokenB, factory);

        // Initialize pools with calculated price
        _initializePools(lowFeePool, highFeePool, sqrtPriceX96);

        // Add liquidity to the primary pool (low fee)
        _addLiquidityToPool(lowFeePool, FEE_TIER_LOW, memerAmount, wethAmount);

        // Validate liquidity addition success
        _validateLiquiditySuccess();

        console.log("Uniswap V3 pools created and initialized:");
        console.log("  Low fee pool (0.3%):", lowFeePool);
        console.log("  High fee pool (1%):", highFeePool);
        console.log("  Initial sqrtPriceX96:", sqrtPriceX96);

        emit CheckpointReached("Pools Created, Initialized, and Liquidity Added");
    }

    /**
     * @notice Create the low and high fee tier pools
     * @dev Creates both 0.3% and 1% fee pools using Uniswap V3 factory
     * @param tokenA First token address
     * @param tokenB Second token address
     * @param factory Uniswap V3 factory address
     * @return lowFeePool Address of the low fee pool
     * @return highFeePool Address of the high fee pool
     */
    function _createPools(address tokenA, address tokenB, address factory)
        private
        returns (address lowFeePool, address highFeePool)
    {
        console.log("Creating Uniswap V3 pools...");

        // Create low fee pool (0.3%)
        try IUniswapV3Factory(factory).createPool(tokenA, tokenB, FEE_TIER_LOW) returns (address _lowFeePool) {
            lowFeePool = _lowFeePool;
            console.log("  Low fee pool created:", lowFeePool);
            emit PoolCreated(lowFeePool, FEE_TIER_LOW, "Low Fee Pool (0.3%)");
        } catch {
            revert UniswapSetup__PoolCreationFailed();
        }

        // Create high fee pool (1%)
        try IUniswapV3Factory(factory).createPool(tokenA, tokenB, FEE_TIER_HIGH) returns (address _highFeePool) {
            highFeePool = _highFeePool;
            console.log("  High fee pool created:", highFeePool);
            emit PoolCreated(highFeePool, FEE_TIER_HIGH, "High Fee Pool (1%)");
        } catch {
            revert UniswapSetup__PoolCreationFailed();
        }

        if (lowFeePool == address(0) || highFeePool == address(0)) {
            revert UniswapSetup__PoolCreationFailed();
        }
    }

    /**
     * @notice Initialize both pools with the calculated price
     * @dev Sets the initial price for both pools using sqrtPriceX96
     * @param lowFeePool Address of the low fee pool
     * @param highFeePool Address of the high fee pool
     * @param sqrtPriceX96 Initial price in sqrtPriceX96 format
     */
    function _initializePools(address lowFeePool, address highFeePool, uint160 sqrtPriceX96) private {
        console.log("Initializing pools with price...");

        // Initialize low fee pool
        try IUniswapV3Pool(lowFeePool).initialize(sqrtPriceX96) {
            console.log("  Low fee pool initialized");
            emit PoolInitialized(lowFeePool, sqrtPriceX96);
        } catch {
            revert UniswapSetup__PoolInitializationFailed();
        }

        // Initialize high fee pool
        try IUniswapV3Pool(highFeePool).initialize(sqrtPriceX96) {
            console.log("  High fee pool initialized");
            emit PoolInitialized(highFeePool, sqrtPriceX96);
        } catch {
            revert UniswapSetup__PoolInitializationFailed();
        }
    }

    /**
     * @notice Add liquidity to a specific pool using the UniswapLiquiditySetup contract with fallback fee tiers
     * @dev Calls the contract's addLiquidityWithFallback function to move funds from contract to pool
     * @param pool Pool address to add liquidity to
     * @param fee Fee tier for the pool (used for logging, actual fee determined by fallback logic)
     * @param memerAmount Amount of MEMER tokens
     * @param wethAmount Amount of WETH/ETH
     */
    function _addLiquidityToPool(address pool, uint24 fee, uint256 memerAmount, uint256 wethAmount) private {
        console.log("=== ADDING LIQUIDITY TO POOL ===");
        console.log("Pool:", pool);
        console.log("Fee tier:", fee);
        console.log("MEMER amount:", memerAmount / 1e18, "tokens");
        console.log("WETH amount:", wethAmount / 1e18, "ETH");

        address uniswapSetupContract = vm.envAddress("UNISWAP_SETUP_ADDRESS");
        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(uniswapSetupContract));

        // Calculate minimum amounts (0.5% slippage)
        uint256 memerMin = (memerAmount * 995) / 1000;
        uint256 wethMin = (wethAmount * 995) / 1000;

        console.log("Calling UniswapLiquiditySetup.addLiquidityWithFallback...");
        console.log("  MEMER min:", memerMin / 1e18, "tokens");
        console.log("  WETH min:", wethMin / 1e18, "ETH");

        try uniswapSetup.addLiquidityWithFallback(
            memerAmount,
            wethAmount,
            memerMin,
            wethMin,
            block.timestamp + 300 // 5 minute deadline
        ) returns (
            uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1, uint24 feeUsed
        ) {
            console.log("Liquidity added successfully:");
            console.log("  Token ID:", tokenId);
            console.log("  Liquidity:", liquidity);
            console.log("  Amount0 used:", amount0 / 1e18);
            console.log("  Amount1 used:", amount1 / 1e18);
            console.log("  Fee tier used:", feeUsed);

            emit LiquidityAdded(pool, tokenId, amount0, amount1, liquidity);
        } catch Error(string memory reason) {
            console.log("Failed to add liquidity:", reason);
            revert UniswapSetup__AddLiquidityFailed();
        } catch {
            console.log("Failed to add liquidity: unknown error");
            revert UniswapSetup__AddLiquidityFailed();
        }

        console.log("Liquidity addition completed");
        emit CheckpointReached("Liquidity Added to Pool");
    }

    /**
     * @notice Validate that liquidity addition was successful
     * @dev Checks contract balances and NFT tokens to confirm funds moved to pools
     */
    function _validateLiquiditySuccess() private {
        console.log("=== VALIDATING LIQUIDITY ADDITION SUCCESS ===");

        address uniswapSetupContract = vm.envAddress("UNISWAP_SETUP_ADDRESS");

        // Check contract balances are now zero (funds moved to pool)
        (uint256 memerBalance, uint256 ethBalance) =
            UniswapLiquiditySetup(payable(uniswapSetupContract)).getTokenBalances();

        console.log("Post-liquidity contract balances:");
        console.log("  MEMER:", memerBalance / 1e18, "tokens");
        console.log("  ETH:", ethBalance / 1e18, "ETH");

        // Check NFT token IDs were created
        uint256[] memory tokenIds = UniswapLiquiditySetup(payable(uniswapSetupContract)).getOwnedTokenIds();
        console.log("  LP NFT tokens created:", tokenIds.length);

        for (uint256 i = 0; i < tokenIds.length; i++) {
            console.log("    Token ID:", tokenIds[i]);
        }

        // Validate success criteria
        bool fundsCleared = (memerBalance == 0 && ethBalance == 0);
        bool nftsCreated = (tokenIds.length > 0);

        if (fundsCleared && nftsCreated) {
            console.log("SUCCESS: Liquidity addition validated");
            console.log("  [OK] Contract funds cleared");
            console.log("  [OK] LP NFT tokens created");
        } else {
            console.log("WARNING: Liquidity validation concerns:");
            if (!fundsCleared) console.log("  [WARN] Contract still has funds");
            if (!nftsCreated) console.log("  [WARN] No LP NFT tokens found");
        }

        emit CheckpointReached("Liquidity Addition Validated");
    }

    /**
     * @notice Transfer ownership of UniswapLiquiditySetup contract to timelock controller
     * @dev Ensures proper decentralized governance of the setup contract
     * @param uniswapSetupContract Address of the UniswapLiquiditySetup contract
     * @param timelockController Address of the timelock controller
     */
    function _transferOwnershipToTimelock(address uniswapSetupContract, address timelockController) private {
        console.log("=== TRANSFERRING OWNERSHIP TO TIMELOCK ===");
        console.log("UniswapLiquiditySetup address:", uniswapSetupContract);
        console.log("Timelock controller address:", timelockController);
        console.log("Current caller:", msg.sender);

        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(uniswapSetupContract));

        // Verify current caller is the owner
        address currentOwner = uniswapSetup.owner();
        console.log("Current owner:", currentOwner);

        if (currentOwner != msg.sender) {
            revert("Caller is not the owner");
        }

        // Transfer ownership to timelock controller
        uniswapSetup.transferOwnership(timelockController);
        console.log("Ownership transfer initiated");

        // Verify the transfer
        address newOwner = uniswapSetup.owner();
        console.log("New owner:", newOwner);

        if (newOwner != timelockController) {
            revert("Failed to transfer ownership to timelock");
        }

        console.log("UniswapLiquiditySetup ownership successfully transferred to timelock controller");
        emit OwnershipTransferred("UniswapLiquiditySetup", currentOwner, timelockController);
        emit CheckpointReached("Ownership Transferred to Timelock");
    }

    /**
     * @notice Verify the final state of the deployment
     * @dev Validates pools were created and contract ownership was transferred
     * @param lowFeePool Address of the low fee pool
     * @param highFeePool Address of the high fee pool
     * @param uniswapSetupContract Address of the setup contract
     */
    function _verifyFinalState(address lowFeePool, address highFeePool, address uniswapSetupContract) private {
        console.log("=== VERIFYING FINAL STATE ===");

        // Verify pools have code
        if (lowFeePool.code.length == 0) revert UniswapSetup__ContractNotDeployed("Low fee pool has no code");
        if (highFeePool.code.length == 0) revert UniswapSetup__ContractNotDeployed("High fee pool has no code");

        // Verify ownership transfer
        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(uniswapSetupContract));
        address owner = uniswapSetup.owner();
        address expectedTimelock = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");

        if (owner != expectedTimelock) {
            revert("Ownership transfer verification failed");
        }

        console.log("  Final state verification passed");
        console.log("  Low fee pool deployed:", lowFeePool);
        console.log("  High fee pool deployed:", highFeePool);
        console.log("  Ownership transferred to timelock:", owner);

        emit CheckpointReached("Final State Verified");
    }

    /**
     * @notice Log comprehensive final results of the deployment
     * @dev Provides detailed summary of all deployment outcomes using helper for professional formatting
     */
    function _logFinalResults() private view {
        DEXConfigHelper.logFinalResults(
            "Uniswap",
            s_result.lowFeePool,
            s_result.highFeePool,
            s_result.memerUsed,
            s_result.wethUsed,
            string(abi.encodePacked("Initial sqrtPriceX96: ", vm.toString(s_result.sqrtPriceX96)))
        );
    }

    /**
     * @notice Get deployer address from private key or hardware wallet
     * @dev Follows the exact pattern from IntegratedMemerDeploy.s.sol for consistent behavior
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

    /**
     * @notice Legacy function for backward compatibility
     * @dev Maintains compatibility with existing shell scripts
     * @dev Parameters are ignored as we read from deployment JSON instead
     * @return lowFeePool Address of the low fee pool
     * @return highFeePool Address of the high fee pool
     * @return sqrtPriceX96 Initial price
     */
    function setupUniswapComplete(
        address, /* memerToken */
        address, /* wethToken */
        address, /* uniswapSetupContract */
        address, /* timelockController */
        address /* factory */
    )
        external
        returns (address lowFeePool, address highFeePool, uint160 sqrtPriceX96)
    {
        // This function is kept for backward compatibility
        // Note: Parameters are ignored as we read from deployment JSON instead
        console.log("Legacy setupUniswapComplete called - delegating to run()");

        // Call the internal run logic
        DeploymentResult memory result = this.run();
        return (result.lowFeePool, result.highFeePool, result.sqrtPriceX96);
    }
}
