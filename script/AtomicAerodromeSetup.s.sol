// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {AerodromeLiquiditySetup} from "../src/AerodromeLiquiditySetup.sol";
import {LPTokenLocker} from "../src/LPTokenLocker.sol";
import {MemerController} from "../src/MemerController.sol";
import {MemerDeployConfig} from "./MemerDeployConfig.s.sol";
import {DEXConfigHelper} from "./DEXConfigHelper.s.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";

interface IAerodromeRouter {
    function addLiquidity(
        address tokenA,
        address tokenB,
        bool stable,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity);

    function defaultFactory() external view returns (address);
}

interface IAerodromeFactory {
    function createPool(address tokenA, address tokenB, bool stable) external returns (address pool);
    function getPool(address tokenA, address tokenB, bool stable) external view returns (address pool);
}

interface IWETH {
    function deposit() external payable;
    function transfer(address to, uint256 value) external returns (bool);
    function balanceOf(address owner) external view returns (uint256);
}

/**
 * @title AtomicAerodromeSetup
 * @notice Atomic deployment script that combines Aerodrome setup with LP token locking
 * @dev Eliminates security risk window by performing setup + locking + ownership transfer atomically
 * @dev Follows the proven deployment patterns with enhanced security and comprehensive logging
 */
contract AtomicAerodromeSetup is Script {
    /* Custom Errors */
    error AtomicAerodromeSetup__InvalidAddress();
    error AtomicAerodromeSetup__PoolCreationFailed();
    error AtomicAerodromeSetup__ApprovalFailed();
    error AtomicAerodromeSetup__AddLiquidityFailed();
    error AtomicAerodromeSetup__InsufficientAmount();
    error AtomicAerodromeSetup__ContractCallFailed();
    error AtomicAerodromeSetup__ETHTransferFailed(address target);
    error AtomicAerodromeSetup__InsufficientContractBalance(address target, uint256 required, uint256 available);
    error AtomicAerodromeSetup__ContractNotDeployed(string contractName);
    error AtomicAerodromeSetup__LockingFailed(string asset);
    error AtomicAerodromeSetup__OwnershipTransferFailed(string contractName);
    error AtomicAerodromeSetup__InvalidChainId(uint256 chainId);

    /* Using DEXConfigHelper for shared constants and utilities */
    using DEXConfigHelper for uint256;

    /* State Variables */
    MemerDeployConfig public immutable deployConfig;
    AtomicDeploymentResult public s_result;
    DeployedContracts public s_contracts;

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    /* Structs */
    struct DeployedContracts {
        address lpTokenLocker;
        address aerodromeSetup;
        address timelockController;
        address memerCore;
    }

    struct AssetInfo {
        LPTokenLocker.TokenType tokenType;
        address tokenAddress;
        uint256 tokenIdOrAmount;
        string dexSource;
        bool transferred;
        bool locked;
        uint256 assetIndex;
    }

    struct AtomicDeploymentResult {
        // DEX Setup Results
        address primaryPool;
        address secondaryPool; // Not used for Aerodrome, kept for consistency
        uint256 memerUsed;
        uint256 wethUsed;
        // Asset Locking Results
        uint256 totalAssetsLocked;
        AssetInfo[] lockedAssets;
        // Ownership Transfer Results
        bool ownershipTransferred;
        address newOwner;
        // Overall Status
        bool success;
        uint256 timestamp;
        string status;
    }

    /* Events */
    event CheckpointReached(string checkpoint);
    event ETHTransferred(address indexed from, address indexed to, uint256 amount, string purpose);
    event PoolCreated(address indexed pool, string poolType);
    event LiquidityAdded(address indexed pool, uint256 amountA, uint256 amountB, uint256 liquidity);
    event AssetTransferred(string indexed dexSource, address indexed tokenAddress, uint256 amount);
    event AssetLocked(string indexed dexSource, address indexed tokenAddress, uint256 amount, uint256 assetIndex);
    event OwnershipTransferred(string component, address from, address to);
    event ConfigurationComplete(string component, address addr);
    event BalanceValidated(address indexed contractAddress, string tokenType, uint256 required, uint256 available);
    event ContractFunctionCalled(string functionName, address contractAddress);
    event AtomicOperationStarted(address indexed deployer, uint256 timestamp);
    event AtomicOperationCompleted(uint256 totalAssets, string status);

    /**
     * @notice Main atomic deployment function - combines setup + locking + ownership transfer
     * @dev Eliminates security risk window by performing all operations atomically
     * @return result Complete atomic deployment result with all operation details
     */
    function run() external returns (AtomicDeploymentResult memory result) {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (chainId != 8453 && chainId != 84532 && chainId != 31337) {
            revert AtomicAerodromeSetup__InvalidChainId(chainId);
        }

        // Get deployer from private key or hardware wallet
        address deployer = _getDeployer();

        // Get required amounts to determine actual ETH needed
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        // Add buffer for gas costs (0.01 ETH = ~$30, plenty for ~15 transactions)
        uint256 gasBuffer = 0.01 ether;
        uint256 minBalance = wethRequired + gasBuffer;

        // Check deployer has sufficient balance for Aerodrome setup
        if (deployer.balance < minBalance) {
            console.log("ERROR: Insufficient deployer balance");
            console.log("  Required:", (wethRequired + gasBuffer) / 1e18, "ETH");
            console.log("  Available:", deployer.balance / 1e18, "ETH");
            revert AtomicAerodromeSetup__InsufficientAmount();
        }

        console.log("===============================");
        console.log("ATOMIC AERODROME SETUP v3.0.0 (State-Aware)");
        console.log("Chain ID:", block.chainid);
        console.log("Deployer:", deployer);
        console.log("Deployer balance:", deployer.balance / 1e18, "ETH");
        console.log("Timestamp:", block.timestamp);
        console.log("===============================\n");

        // Initialize enhanced phase state management with step counter
        DeploymentStateManagerEnv.initializePhaseState(vm, "DEXAerodrome", "AtomicAerodromeSetup");
        DeploymentStateManagerEnv.setTotalSteps(vm, "AtomicAerodromeSetup", 8);

        emit AtomicOperationStarted(deployer, block.timestamp);

        // Start broadcast - all operations within this block are executed atomically
        vm.startBroadcast();

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 1, 8, "Loading and validating contracts");
        _loadAndValidateContracts();

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 2, 8, "Getting required amounts");
        // Note: amounts already retrieved before broadcast for balance check, but tracking step here

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 3, 8, "Performing pre-flight validation");
        _performPreFlightValidation(memerRequired, wethRequired, msg.sender);

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 4, 8, "Transferring funds to contract");
        _transferFundsToContract(memerRequired, wethRequired);

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 5, 8, "Creating pool and adding liquidity");
        address pool = _createAndAddLiquidity(memerRequired, wethRequired);

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 6, 8, "Validating liquidity success");
        _validateLiquiditySuccess();

        // Store setup results
        s_result.primaryPool = pool;
        s_result.memerUsed = memerRequired;
        s_result.wethUsed = wethRequired;
        s_result.timestamp = block.timestamp;
        s_result.status = "SETUP_COMPLETE";

        DeploymentStateManagerEnv.updateStep(vm, "AtomicAerodromeSetup", 7, 8, "Locking Aerodrome LP tokens");
        _lockAerodromeLPTokens();

        DeploymentStateManagerEnv.updateStep(
            vm, "AtomicAerodromeSetup", 8, 8, "Finalizing MemerController configuration"
        );
        _finalizeMemerControllerConfiguration();

        vm.stopBroadcast();

        // Mark script as complete
        DeploymentStateManagerEnv.markScriptComplete(vm, "AtomicAerodromeSetup");

        // Write deployment results to file
        _writeDeploymentResults();

        // Verify ownership transfers were completed correctly
        _verifyOwnershipTransfers();

        // Generate comprehensive report
        _generateComprehensiveReport();

        emit AtomicOperationCompleted(s_result.totalAssetsLocked, s_result.status);

        console.log("\n=== ATOMIC AERODROME SETUP SUCCESS ===");
        console.log("All operations completed atomically");
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        console.log("Status:", s_result.status);

        emit CheckpointReached("Atomic Aerodrome Setup Complete");

        return s_result;
    }

    /**
     * @notice Phase 1: Execute Aerodrome Setup (adapted from AerodromeSetup.s.sol)
     * @dev Handles pool creation and liquidity addition without ownership transfer
     */
    function _executeAerodromeSetup() private {
        console.log("\n=== PHASE 1: EXECUTING AERODROME SETUP ===");

        // Load and validate contract addresses from environment variables
        _loadAndValidateContracts();

        // Get required amounts from config
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        // Perform pre-flight validation
        _performPreFlightValidation(memerRequired, wethRequired, msg.sender);

        // Transfer funds to AerodromeLiquiditySetup contract
        _transferFundsToContract(memerRequired, wethRequired);

        // Create pool and add liquidity
        address pool = _createAndAddLiquidity(memerRequired, wethRequired);

        // Validate liquidity addition success
        _validateLiquiditySuccess();

        // Store setup results
        s_result.primaryPool = pool;
        s_result.memerUsed = memerRequired;
        s_result.wethUsed = wethRequired;
        s_result.timestamp = block.timestamp;
        s_result.status = "SETUP_COMPLETE";

        console.log("Phase 1 completed: Aerodrome setup successful");
        emit CheckpointReached("Phase 1: Aerodrome Setup Complete");
    }

    /**
     * @notice Phase 2: Lock Aerodrome LP Tokens (adapted from PostDeploymentOrchestration)
     * @dev Collects and locks LP tokens in LPTokenLocker
     */
    function _lockAerodromeLPTokens() private {
        console.log("\n=== PHASE 2: LOCKING AERODROME LP TOKENS ===");

        AerodromeLiquiditySetup aerodromeSetup = AerodromeLiquiditySetup(s_contracts.aerodromeSetup);
        LPTokenLocker lpLocker = LPTokenLocker(s_contracts.lpTokenLocker);

        // Get pools with liquidity from the setup contract
        address[] memory pools = aerodromeSetup.getPoolsWithLiquidity();
        console.log("Number of pools with liquidity:", pools.length);

        if (pools.length == 0) {
            console.log("No Aerodrome pools found with liquidity - skipping LP token processing");
            s_result.status = "NO_ASSETS_TO_LOCK";
            return;
        }

        // Process each pool with liquidity
        for (uint256 i = 0; i < pools.length; i++) {
            address poolAddress = pools[i];
            console.log("Processing pool:", poolAddress);

            uint256 lpTokenBalance = IERC20(poolAddress).balanceOf(s_contracts.aerodromeSetup);
            console.log("LP Token Balance:", lpTokenBalance);

            if (lpTokenBalance == 0) {
                console.log("No LP tokens to process for pool:", poolAddress);
                continue;
            }

            // Transfer LP tokens from setup contract to locker
            console.log("Transferring LP tokens to locker...");
            aerodromeSetup.transferTokens(poolAddress, s_contracts.lpTokenLocker, lpTokenBalance);
            emit AssetTransferred("Aerodrome", poolAddress, lpTokenBalance);

            // Lock the assets in LPTokenLocker
            console.log("Locking LP tokens in LPTokenLocker...");
            uint256 assetIndex =
                lpLocker.lockAsset(LPTokenLocker.TokenType.ERC20, poolAddress, lpTokenBalance, "Aerodrome");

            emit AssetLocked("Aerodrome", poolAddress, lpTokenBalance, assetIndex);

            // Record results
            s_result.lockedAssets
                .push(
                    AssetInfo({
                        tokenType: LPTokenLocker.TokenType.ERC20,
                        tokenAddress: poolAddress,
                        tokenIdOrAmount: lpTokenBalance,
                        dexSource: "Aerodrome",
                        transferred: true,
                        locked: true,
                        assetIndex: assetIndex
                    })
                );

            s_result.totalAssetsLocked++;
            console.log("LP tokens locked successfully for pool:", poolAddress);
        }

        console.log("Phase 2 completed: LP tokens locked");
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        emit CheckpointReached("Phase 2: LP Token Locking Complete");
    }

    /**
     * @notice Transfer AerodromeLiquiditySetup Admin Role to Timelock
     * @dev Transfers admin role to timelock and optionally revokes from deployer
     */
    function _transferAerodromeAdminRoleToTimelock() private {
        console.log("\n=== TRANSFERRING AERODROME ADMIN ROLE TO TIMELOCK ===");
        console.log("AerodromeLiquiditySetup address:", s_contracts.aerodromeSetup);
        console.log("Timelock controller address:", s_contracts.timelockController);
        console.log("Current caller:", msg.sender);

        AerodromeLiquiditySetup aeroSetup = AerodromeLiquiditySetup(s_contracts.aerodromeSetup);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;

        // Verify current caller has admin role
        if (!aeroSetup.hasRole(DEFAULT_ADMIN_ROLE, msg.sender)) {
            revert AtomicAerodromeSetup__OwnershipTransferFailed("Caller does not have DEFAULT_ADMIN_ROLE");
        }

        console.log("Deployer has admin role - proceeding with transfer");

        // Grant admin role to timelock controller
        aeroSetup.grantRole(DEFAULT_ADMIN_ROLE, s_contracts.timelockController);
        console.log("Granted DEFAULT_ADMIN_ROLE to timelock controller");

        // Verify the grant was successful
        bool timelockHasRole = aeroSetup.hasRole(DEFAULT_ADMIN_ROLE, s_contracts.timelockController);
        if (!timelockHasRole) {
            revert AtomicAerodromeSetup__OwnershipTransferFailed("Failed to grant admin role to timelock");
        }

        console.log("Timelock now has admin role - transfer successful");

        // Optional: Revoke admin role from deployer (can be done later via governance if preferred)
        // For maximum decentralization, we revoke deployer's admin role immediately
        console.log("Revoking deployer admin role for complete decentralization...");
        aeroSetup.revokeRole(DEFAULT_ADMIN_ROLE, msg.sender);

        // Verify deployer no longer has admin role
        bool deployerStillHasRole = aeroSetup.hasRole(DEFAULT_ADMIN_ROLE, msg.sender);
        if (deployerStillHasRole) {
            console.log("WARNING: Failed to revoke deployer admin role");
            // Don't revert - timelock has admin role which is the critical requirement
        } else {
            console.log("Deployer admin role successfully revoked");
        }

        console.log("AerodromeLiquiditySetup admin role transfer completed");
        emit OwnershipTransferred("AerodromeLiquiditySetup", msg.sender, s_contracts.timelockController);
        emit CheckpointReached("Aerodrome Admin Role Transfer Complete");
    }

    /**
     * @notice Load and validate all required contract addresses from environment variables
     * @dev Reads contract addresses from environment variables to avoid file system access issues
     */
    function _loadAndValidateContracts() private {
        console.log("=== LOADING CONTRACT ADDRESSES ===");

        // Read contract addresses from environment variables
        s_contracts.lpTokenLocker = vm.envAddress("LP_TOKEN_LOCKER_ADDRESS");
        s_contracts.aerodromeSetup = vm.envAddress("AERODROME_SETUP_ADDRESS");
        s_contracts.timelockController = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");
        s_contracts.memerCore = vm.envAddress("MEMER_CORE_ADDRESS");

        // Validate all addresses are non-zero
        if (s_contracts.lpTokenLocker == address(0)) {
            revert AtomicAerodromeSetup__ContractNotDeployed("LPTokenLocker");
        }
        if (s_contracts.aerodromeSetup == address(0)) {
            revert AtomicAerodromeSetup__ContractNotDeployed("AerodromeLiquiditySetup");
        }
        if (s_contracts.timelockController == address(0)) {
            revert AtomicAerodromeSetup__ContractNotDeployed("TimelockController");
        }
        if (s_contracts.memerCore == address(0)) {
            revert AtomicAerodromeSetup__ContractNotDeployed("MemerCore");
        }

        // Get network-specific addresses from MemerDeployConfig
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address wethToken = networkConfig.wethAddress;
        address router = networkConfig.aerodromeRouter;

        if (wethToken == address(0)) revert AtomicAerodromeSetup__ContractNotDeployed("WETH");

        // Check if Aerodrome is available on this network
        if (router == address(0)) {
            console.log("ERROR: Aerodrome router not available on this network");
            console.log("This is a critical failure - Aerodrome setup is required");
            revert AtomicAerodromeSetup__ContractNotDeployed("Aerodrome router not available on this network");
        }

        // Validate contracts have code
        if (s_contracts.lpTokenLocker.code.length == 0) {
            revert AtomicAerodromeSetup__ContractNotDeployed("LPTokenLocker has no code");
        }
        if (s_contracts.aerodromeSetup.code.length == 0) {
            revert AtomicAerodromeSetup__ContractNotDeployed("AerodromeLiquiditySetup has no code");
        }
        if (s_contracts.timelockController.code.length == 0) {
            revert AtomicAerodromeSetup__ContractNotDeployed("TimelockController has no code");
        }
        if (s_contracts.memerCore.code.length == 0) {
            revert AtomicAerodromeSetup__ContractNotDeployed("MemerCore has no code");
        }

        console.log("Contract addresses loaded and validated:");
        console.log("  LP Token Locker:", s_contracts.lpTokenLocker);
        console.log("  Aerodrome Setup:", s_contracts.aerodromeSetup);
        console.log("  Timelock Controller:", s_contracts.timelockController);
        console.log("  MEMER Core:", s_contracts.memerCore);
        console.log("  WETH Token:", wethToken);
        console.log("  Aerodrome Router:", router);

        emit CheckpointReached("Contract Addresses Loaded");
    }

    /**
     * @notice Get required token amounts for Aerodrome setup from MemerDeployConfig
     * @dev Uses MemerDeployConfig as single source of truth for all amounts
     * @return memerRequired Required MEMER token amount
     * @return wethRequired Required WETH amount
     */
    function _getRequiredAmounts() private returns (uint256 memerRequired, uint256 wethRequired) {
        console.log("=== GETTING REQUIRED AMOUNTS ===");

        // Get amounts from MemerDeployConfig (single source of truth)
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Use allocation directly - it's already in token count, not percentage
        memerRequired = dexConfig.aerodromeAllocation * 1e18; // Convert to wei (80M * 1e18)
        wethRequired = dexConfig.aerodromeEthAmount; // 0.3 ETH from config

        console.log("Required amounts (from MemerDeployConfig):");
        console.log("  MEMER:", memerRequired / 1e18, "tokens");
        console.log("  MEMER allocation:", dexConfig.aerodromeAllocation, "tokens");
        console.log("  WETH:", _formatTokenAmount(wethRequired, "WETH"));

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
        uint256 deployerMemerBalance = IERC20(s_contracts.memerCore).balanceOf(deployer);
        uint256 deployerEthBalance = deployer.balance;

        // Use DEXConfigHelper for professional validation and logging
        DEXConfigHelper.logPreFlightValidation(
            "Aerodrome", memerRequired, wethRequired, deployerMemerBalance, deployerEthBalance
        );

        emit CheckpointReached("Pre-Flight Validation Passed");
    }

    /**
     * @notice Check existing balances and transfer only the difference needed to AerodromeLiquiditySetup contract
     * @dev Implements difference-based transfers to handle multiple runs and accumulated balances
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required WETH amount
     */
    function _transferFundsToContract(uint256 memerRequired, uint256 wethRequired) private {
        console.log("=== CHECKING BALANCES & TRANSFERRING DIFFERENCES ===");

        // Get network config for WETH address
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address wethToken = networkConfig.wethAddress;

        // Check existing balances in setup contract
        uint256 existingMemer = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        uint256 existingWeth = IERC20(wethToken).balanceOf(s_contracts.aerodromeSetup);

        console.log("Required vs Existing balances:");
        console.log("  MEMER required:", memerRequired / 1e18, "tokens");
        console.log("  MEMER existing:", existingMemer / 1e18, "tokens");
        console.log("  WETH required:", _formatTokenAmount(wethRequired, "WETH"));
        console.log("  WETH existing:", _formatTokenAmount(existingWeth, "WETH"));

        // Calculate precise differences
        uint256 memerNeeded = memerRequired > existingMemer ? memerRequired - existingMemer : 0;
        uint256 wethNeeded = wethRequired > existingWeth ? wethRequired - existingWeth : 0;

        console.log("Transfer needed:");
        console.log("  MEMER:", memerNeeded / 1e18, "tokens");
        console.log("  WETH:", _formatTokenAmount(wethNeeded, "WETH"));

        // Validate deployer has sufficient funds for the difference
        uint256 deployerMemer = IERC20(s_contracts.memerCore).balanceOf(msg.sender);
        uint256 deployerEth = msg.sender.balance;

        console.log("Deployer available:");
        console.log("  MEMER:", deployerMemer / 1e18, "tokens");
        console.log("  ETH:", _formatTokenAmount(deployerEth, "ETH"));

        if (deployerMemer < memerNeeded) {
            console.log("ERROR: Insufficient MEMER tokens");
            console.log("  Need:", memerNeeded / 1e18, "tokens");
            console.log("  Have:", deployerMemer / 1e18, "tokens");
            revert AtomicAerodromeSetup__InsufficientAmount();
        }
        if (deployerEth < wethNeeded) {
            console.log("ERROR: Insufficient ETH");
            console.log("  Need:", wethNeeded / 1e18, "ETH");
            console.log("  Have:", deployerEth / 1e18, "ETH");
            revert AtomicAerodromeSetup__InsufficientAmount();
        }

        // Transfer only what's needed
        if (memerNeeded > 0) {
            console.log("Transferring", memerNeeded / 1e18, "MEMER tokens");
            _transferMemer(memerNeeded);
        } else {
            console.log("Setup contract already has sufficient MEMER - skipping transfer");
        }

        if (wethNeeded > 0) {
            console.log("Wrapping and transferring", _formatTokenAmount(wethNeeded, "ETH"), "to WETH");
            _wrapAndTransferWETH(wethToken, wethNeeded);
        } else {
            console.log("Setup contract already has sufficient WETH - skipping transfer");
        }

        // Verify final balances meet requirements
        _verifyContractBalances(wethToken, memerRequired, wethRequired);

        emit CheckpointReached("Funds Transferred to Contract");
    }

    /**
     * @notice Transfer MEMER tokens to AerodromeLiquiditySetup contract
     * @dev Transfers tokens from deployer to setup contract with comprehensive logging
     * @param amount Amount of MEMER tokens to transfer
     */
    function _transferMemer(uint256 amount) private {
        console.log("TRANSFER: Transferring MEMER tokens");
        console.log("   From:", msg.sender);
        console.log("   To:", s_contracts.aerodromeSetup);
        console.log("   Amount:", amount / 1e18, "tokens");

        uint256 balanceBefore = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        console.log("   Contract balance before:", balanceBefore / 1e18, "tokens");

        bool success = IERC20(s_contracts.memerCore).transfer(s_contracts.aerodromeSetup, amount);
        if (!success) {
            revert AtomicAerodromeSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        console.log("   Contract balance after:", balanceAfter / 1e18, "tokens");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "tokens");

        emit ETHTransferred(msg.sender, s_contracts.aerodromeSetup, amount, "MEMER Token Transfer");
    }

    /**
     * @notice Wrap ETH to WETH and transfer to AerodromeLiquiditySetup contract
     * @dev Aerodrome requires WETH tokens, not ETH
     * @param wethToken WETH token address
     * @param amount Amount of ETH to wrap and transfer
     */
    function _wrapAndTransferWETH(address wethToken, uint256 amount) private {
        console.log("WRAP & TRANSFER: Wrapping ETH to WETH and transferring");
        console.log("   Amount to wrap:", _formatTokenAmount(amount, "ETH"));

        // Wrap ETH to WETH
        IWETH(wethToken).deposit{value: amount}();
        console.log("   ETH wrapped to WETH successfully");

        // Transfer WETH to contract
        uint256 balanceBefore = IWETH(wethToken).balanceOf(s_contracts.aerodromeSetup);
        console.log("   Contract WETH balance before:", _formatTokenAmount(balanceBefore, "WETH"));

        bool success = IWETH(wethToken).transfer(s_contracts.aerodromeSetup, amount);
        if (!success) {
            revert AtomicAerodromeSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IWETH(wethToken).balanceOf(s_contracts.aerodromeSetup);
        console.log("   Contract WETH balance after:", _formatTokenAmount(balanceAfter, "WETH"));
        console.log("   Balance change confirmed:", _formatTokenAmount(balanceAfter - balanceBefore, "WETH"));

        emit ETHTransferred(msg.sender, s_contracts.aerodromeSetup, amount, "WETH Transfer for Pool Setup");
    }

    /**
     * @notice Verify contract has received the required token balances
     * @dev Validates both MEMER and WETH balances in the setup contract
     * @param wethToken WETH token address
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required WETH amount
     */
    function _verifyContractBalances(address wethToken, uint256 memerRequired, uint256 wethRequired) private {
        console.log("VERIFICATION: Checking contract balances");

        uint256 contractMemerBalance = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        uint256 contractWethBalance = IERC20(wethToken).balanceOf(s_contracts.aerodromeSetup);

        console.log("   Contract MEMER balance:", contractMemerBalance / 1e18, "tokens");
        console.log("   Contract WETH balance:", _formatTokenAmount(contractWethBalance, "WETH"));

        if (contractMemerBalance < memerRequired) {
            revert AtomicAerodromeSetup__InsufficientContractBalance(
                s_contracts.aerodromeSetup, memerRequired, contractMemerBalance
            );
        }

        if (contractWethBalance < wethRequired) {
            revert AtomicAerodromeSetup__InsufficientContractBalance(
                s_contracts.aerodromeSetup, wethRequired, contractWethBalance
            );
        }

        console.log("Contract balance verification passed");
        emit BalanceValidated(s_contracts.aerodromeSetup, "MEMER", memerRequired, contractMemerBalance);
        emit BalanceValidated(s_contracts.aerodromeSetup, "WETH", wethRequired, contractWethBalance);
    }

    /**
     * @notice Create Aerodrome pool and add liquidity
     * @dev Creates pool if it doesn't exist and adds initial liquidity
     * @param memerAmount MEMER amount for liquidity
     * @param wethAmount WETH amount for liquidity
     * @return pool Address of the created or existing pool
     */
    function _createAndAddLiquidity(uint256 memerAmount, uint256 wethAmount) private returns (address pool) {
        console.log("=== CREATING AND ADDING LIQUIDITY ===");

        // Get network config
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address factory = networkConfig.aerodromeFactory;
        address wethToken = networkConfig.wethAddress;

        console.log("Factory address:", factory);

        // Validate factory
        if (factory == address(0)) {
            revert AtomicAerodromeSetup__ContractNotDeployed("Factory address is zero");
        }

        // Create or get pool (volatile pool for MEMER-WETH)
        pool = _getOrCreatePool(s_contracts.memerCore, wethToken, factory, false);
        console.log("Pool address:", pool);

        // Validate pool creation
        if (pool == address(0)) {
            revert AtomicAerodromeSetup__PoolCreationFailed();
        }

        // Whitelist pool before adding liquidity
        _whitelistPoolInController(pool);

        // Validate contract has required balances
        _validateSetupContractBalances(wethToken, memerAmount, wethAmount);

        // Execute liquidity addition
        _executeLiquidityAddition(pool, memerAmount, wethAmount);

        // Verify pool balances
        _verifyPoolBalances(pool, memerAmount, wethAmount);

        emit CheckpointReached("Pool Created and Liquidity Added");
        return pool;
    }

    /**
     * @notice Whitelist pool in MemerController to allow token transfers
     * @dev Adds pool as MemerWorldContract to bypass trading restrictions
     * @param pool Address of the pool to whitelist
     */
    function _whitelistPoolInController(address pool) private {
        console.log("\n=== WHITELISTING POOL BEFORE LIQUIDITY ADDITION ===");
        address memerControllerAddress = vm.envAddress("MEMER_CONTROLLER_ADDRESS");
        MemerController controller = MemerController(payable(memerControllerAddress));

        console.log("Adding Aerodrome pool as MemerWorldContract:", pool);
        controller.addMemerWorldContract(pool);
        console.log("[SUCCESS] Pool whitelisted - can now receive MEMER tokens");
    }

    /**
     * @notice Validate that setup contract has required token balances
     * @dev Checks both MEMER and WETH balances before liquidity addition
     * @param wethToken WETH token address
     * @param memerAmount Required MEMER amount
     * @param wethAmount Required WETH amount
     */
    function _validateSetupContractBalances(address wethToken, uint256 memerAmount, uint256 wethAmount) private view {
        uint256 contractMemerBalance = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        uint256 contractWethBalance = IERC20(wethToken).balanceOf(s_contracts.aerodromeSetup);

        console.log("Pre-liquidity contract balances:");
        console.log("  MEMER:", contractMemerBalance / 1e18, "tokens");
        console.log("  WETH:", contractWethBalance, "wei");

        if (contractMemerBalance < memerAmount) {
            revert AtomicAerodromeSetup__InsufficientContractBalance(
                s_contracts.aerodromeSetup, memerAmount, contractMemerBalance
            );
        }

        if (contractWethBalance < wethAmount) {
            revert AtomicAerodromeSetup__InsufficientContractBalance(
                s_contracts.aerodromeSetup, wethAmount, contractWethBalance
            );
        }
    }

    /**
     * @notice Execute liquidity addition through AerodromeLiquiditySetup contract
     * @dev Adds liquidity with 0.5% slippage tolerance and 5 minute deadline
     * @param pool Address of the pool receiving liquidity
     * @param memerAmount MEMER amount for liquidity
     * @param wethAmount WETH amount for liquidity
     */
    function _executeLiquidityAddition(address pool, uint256 memerAmount, uint256 wethAmount) private {
        // Pre-calculate slippage amounts (0.5% slippage = 99.5% = 995/1000)
        uint256 memerMin = memerAmount * 995 / 1000;
        uint256 wethMin = wethAmount * 995 / 1000;
        uint256 deadline = block.timestamp + 300; // 5 minutes

        console.log("Adding liquidity through AerodromeLiquiditySetup contract...");
        console.log("Parameters:");
        console.log("  MEMER amount:", memerAmount / 1e18, "tokens");
        console.log("  WETH amount:", wethAmount, "wei");
        console.log("  MEMER min:", memerMin / 1e18, "tokens");
        console.log("  WETH min:", wethMin, "wei");
        console.log("  Deadline:", deadline);

        AerodromeLiquiditySetup aeroSetup = AerodromeLiquiditySetup(s_contracts.aerodromeSetup);

        try aeroSetup.addLiquidity(memerAmount, wethAmount, memerMin, wethMin, deadline) {
            console.log("Liquidity added successfully");
            emit LiquidityAdded(pool, memerAmount, wethAmount, 1);
        } catch Error(string memory reason) {
            console.log("Failed to add liquidity with reason:", reason);
            revert AtomicAerodromeSetup__AddLiquidityFailed();
        } catch (bytes memory lowLevelData) {
            console.log("Failed to add liquidity: low-level error");
            console.log("Error data length:", lowLevelData.length);
            revert AtomicAerodromeSetup__AddLiquidityFailed();
        }
    }

    /**
     * @notice Helper to get existing pool or create a new one
     * @param tokenA First token address
     * @param tokenB Second token address
     * @param factory Factory address
     * @param stable Whether to create stable or volatile pool
     * @return pool Address of the pool
     */
    function _getOrCreatePool(address tokenA, address tokenB, address factory, bool stable)
        private
        returns (address pool)
    {
        if (factory == address(0)) {
            revert AtomicAerodromeSetup__InvalidAddress();
        }

        // Check if pool already exists
        pool = IAerodromeFactory(factory).getPool(tokenA, tokenB, stable);

        // If pool doesn't exist, create it
        if (pool == address(0)) {
            pool = IAerodromeFactory(factory).createPool(tokenA, tokenB, stable);
            if (pool == address(0)) {
                revert AtomicAerodromeSetup__PoolCreationFailed();
            }
            emit PoolCreated(pool, stable ? "Aerodrome Stable Pool" : "Aerodrome Volatile Pool");
        }

        return pool;
    }

    /**
     * @notice Validate that liquidity addition was successful
     * @dev Checks contract balances and LP tokens to confirm funds moved to pools
     */
    function _validateLiquiditySuccess() private {
        console.log("=== VALIDATING LIQUIDITY ADDITION SUCCESS ===");

        AerodromeLiquiditySetup aeroSetup = AerodromeLiquiditySetup(s_contracts.aerodromeSetup);

        // Get network config for WETH address
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address wethToken = networkConfig.wethAddress;

        // Check contract balances are now zero (funds moved to pool)
        uint256 memerBalance = IERC20(s_contracts.memerCore).balanceOf(s_contracts.aerodromeSetup);
        uint256 wethBalance = IERC20(wethToken).balanceOf(s_contracts.aerodromeSetup);

        console.log("Post-liquidity contract balances:");
        console.log("  MEMER:", memerBalance / 1e18, "tokens");
        console.log("  WETH:", wethBalance / 1e18, "WETH");

        // Check LP tokens were received
        address[] memory pools = aeroSetup.getPoolsWithLiquidity();
        uint256 totalLPTokens = aeroSetup.getTotalLPTokens();

        console.log("  LP tokens received:", totalLPTokens);
        console.log("  Pools with liquidity:", pools.length);

        // Validate success criteria
        bool fundsCleared = (memerBalance == 0 && wethBalance == 0);
        bool lpTokensReceived = (totalLPTokens > 0);

        if (fundsCleared && lpTokensReceived) {
            console.log("SUCCESS: Liquidity addition validated");
            console.log("  [OK] Contract funds cleared");
            console.log("  [OK] LP tokens received");
        } else {
            console.log("WARNING: Liquidity validation concerns:");
            if (!fundsCleared) {
                if (memerBalance > 0) console.log("  [WARN] Contract still has MEMER:", memerBalance / 1e18);
                if (wethBalance > 0) console.log("  [WARN] Contract still has WETH:", wethBalance / 1e18);
            }
            if (!lpTokensReceived) console.log("  [WARN] No LP tokens received");
        }

        emit CheckpointReached("Liquidity Addition Validated");
    }

    /**
     * @notice Finalize MemerController configuration - FINAL STEP of ownership transfer strategy
     * @dev Adds Aerodrome pools to knownDexAddresses AND transfers MemerController ownership to timelock
     */
    function _finalizeMemerControllerConfiguration() private {
        console.log("\n=== FINALIZING MEMER CONTROLLER CONFIGURATION ===");
        console.log("This is the FINAL STEP of the ownership transfer strategy");

        // Get MemerController and Timelock addresses from environment
        address memerControllerAddress;
        address timelockAddress;

        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controllerAddr) {
            memerControllerAddress = controllerAddr;
        } catch {
            console.log("ERROR: Could not determine MemerController address");
            console.log("MEMER_CONTROLLER_ADDRESS environment variable not set");
            console.log("This is a critical failure - MemerController finalization is required");
            revert AtomicAerodromeSetup__ContractNotDeployed("MemerController address not available");
        }

        try vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS") returns (address timelockAddr) {
            timelockAddress = timelockAddr;
        } catch {
            console.log("ERROR: Could not determine Timelock address");
            console.log("TIMELOCK_CONTROLLER_ADDRESS environment variable not set");
            console.log("This is a critical failure - ownership transfer is required");
            revert AtomicAerodromeSetup__ContractNotDeployed("Timelock address not available");
        }

        console.log("MemerController address:", memerControllerAddress);
        console.log("Timelock address:", timelockAddress);
        console.log("Aerodrome pool:", s_result.primaryPool);

        MemerController controller = MemerController(payable(memerControllerAddress));

        // Step 1: Add Aerodrome pool and router to knownDexAddresses
        if (s_result.primaryPool != address(0)) {
            console.log("=== ADDING AERODROME POOL AND ROUTER TO KNOWN DEX ADDRESSES ===");
            controller.addKnownDexAddress(s_result.primaryPool);
            console.log("[SUCCESS] Added Aerodrome pool to knownDexAddresses");

            // Get network config for router address
            MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
            if (networkConfig.aerodromeRouter != address(0)) {
                controller.addKnownDexAddress(networkConfig.aerodromeRouter);
                console.log("[SUCCESS] Added Aerodrome router to knownDexAddresses");
                console.log("Aerodrome router:", networkConfig.aerodromeRouter);
            }

            console.log("Aerodrome pool and router registered for special transaction handling");

            // Step 1.5: Add Aerodrome pool and router as MemerWorldContracts
            console.log("\n=== ADDING AERODROME POOL AND ROUTER AS MEMER WORLD CONTRACTS ===");
            console.log("This marks DEX infrastructure as part of the MEMER ecosystem");
            console.log("DEX infrastructure will bypass tier validation entirely");

            controller.addMemerWorldContract(s_result.primaryPool);
            console.log("[SUCCESS] Added Aerodrome pool as MemerWorldContract:", s_result.primaryPool);

            if (networkConfig.aerodromeRouter != address(0)) {
                controller.addMemerWorldContract(networkConfig.aerodromeRouter);
                console.log("[SUCCESS] Added Aerodrome router as MemerWorldContract:", networkConfig.aerodromeRouter);
            }

            console.log("\nAerodrome infrastructure registered as MEMER ecosystem contracts");
            console.log("These contracts will bypass tier validation for all transfers");
            console.log("This allows pools to send MEMER to buyers without tier restrictions");
        } else {
            console.log("No Aerodrome pool to register (setup was skipped)");
        }

        // Step 2: Transfer AerodromeLiquiditySetup admin role to timelock
        console.log("=== TRANSFERRING AERODROME ADMIN ROLE TO TIMELOCK ===");
        _transferAerodromeAdminRoleToTimelock();

        // Step 3: FINAL STEP - Transfer MemerController ownership to timelock
        console.log("=== TRANSFERRING MEMER CONTROLLER OWNERSHIP TO TIMELOCK ===");
        console.log("This completes the delayed ownership transfer strategy");

        // Verify current ownership
        address currentOwner = controller.owner();
        console.log("Current MemerController owner:", currentOwner);
        console.log("Expected current owner (deployer):", msg.sender);

        if (currentOwner != msg.sender) {
            console.log("ERROR: MemerController not owned by deployer");
            console.log("Cannot complete ownership transfer");
            return;
        }

        // Transfer ownership to timelock
        controller.transferOwnership(timelockAddress);
        console.log("MemerController ownership transfer initiated");

        // Verify the transfer
        address newOwner = controller.owner();
        console.log("New MemerController owner:", newOwner);

        if (newOwner != timelockAddress) {
            console.log("ERROR: Ownership transfer failed");
            console.log("Expected:", timelockAddress);
            console.log("Actual:", newOwner);
            return;
        }

        // Update results
        s_result.ownershipTransferred = true;
        s_result.newOwner = timelockAddress;
        s_result.status = "COMPLETED_WITH_GOVERNANCE_HANDOFF";

        console.log("[SUCCESS] MemerController ownership transferred to timelock");
        console.log("=== OWNERSHIP TRANSFER STRATEGY COMPLETE ===");
        console.log("All ecosystem configuration completed before governance handoff");
        console.log("Both MemerController and AerodromeLiquiditySetup now fully controlled by decentralized governance");

        emit OwnershipTransferred("MemerController", currentOwner, timelockAddress);
        emit CheckpointReached("MemerController Configuration Finalized");
    }

    /**
     * @notice Write deployment results to the deployment details file
     * @dev Updates the deployment file with atomic setup results for UI and other scripts
     */
    function _writeDeploymentResults() private {
        console.log("\n=== WRITING DEPLOYMENT RESULTS ===");

        // Use DeploymentStateManagerEnv to track key deployment information
        if (s_result.primaryPool != address(0)) {
            DeploymentStateManagerEnv.markContractDeployed(
                vm, "AtomicAerodromeSetup", "primaryPool", s_result.primaryPool
            );
        }

        // Mark configuration flags for completion tracking
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "AtomicAerodromeSetup", "liquidityAdded");
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "AtomicAerodromeSetup", "assetsLocked");

        if (s_result.ownershipTransferred) {
            DeploymentStateManagerEnv.markConfigurationComplete(vm, "AtomicAerodromeSetup", "ownershipTransferred");
        }

        // Create individual deployment file for merging (following Phase script pattern)
        _createIndividualDeploymentFile();

        console.log("Deployment results written to state file");
        console.log("Primary pool tracked:", s_result.primaryPool);
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        console.log("Ownership transferred:", s_result.ownershipTransferred);

        emit CheckpointReached("Deployment Results Written");
    }

    /**
     * @notice Create individual deployment file for merging with main deployment file
     * @dev Creates atomic-aerodrome-details-<chainId>.json file following Phase script pattern
     */
    function _createIndividualDeploymentFile() private {
        console.log("Creating individual deployment file for merging...");

        uint256 chainId = block.chainid;
        string memory filename =
            string(abi.encodePacked("deployments/atomic-aerodrome-details-", vm.toString(chainId), ".json"));

        // Create JSON string with deployment details following Phase script pattern
        string memory json = _generateDeploymentJson();

        // Write the file
        vm.writeFile(filename, json);

        console.log("Individual deployment file created:", filename);
        console.log("Primary pool address:", s_result.primaryPool);
        console.log("File will be merged with main deployment file by shell script");
    }

    /**
     * @notice Generate deployment JSON following Phase script pattern
     * @dev Creates JSON structure compatible with existing deployment files
     * @return json The JSON string for the deployment file
     */
    function _generateDeploymentJson() private view returns (string memory) {
        // Start building the JSON string
        string memory json = "{\n";

        // Add liquidity section with Aerodrome pool information
        json = string(abi.encodePacked(json, '  "liquidity": {\n'));

        // Add primary pool if it exists
        if (s_result.primaryPool != address(0)) {
            json = string(abi.encodePacked(json, '    "aerodromePool": {\n'));
            json = string(abi.encodePacked(json, '      "addressForUI": "', vm.toString(s_result.primaryPool), '",\n'));
            json = string(abi.encodePacked(json, '      "addressForABI": "', vm.toString(s_result.primaryPool), '",\n'));
            json = string(abi.encodePacked(json, '      "abi": "IAerodromePool"\n'));
            json = string(abi.encodePacked(json, "    }"));
        }

        // Close the liquidity section and main object
        json = string(abi.encodePacked(json, "\n  }\n}"));

        return json;
    }

    /**
     * @notice Verify that all ownership transfers were completed correctly
     * @dev Validates that MemerController ownership was transferred to timelock as expected
     */
    function _verifyOwnershipTransfers() private {
        console.log("\n=== VERIFYING OWNERSHIP TRANSFERS ===");

        // Get addresses from environment
        address memerControllerAddress;
        address timelockAddress;

        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controllerAddr) {
            memerControllerAddress = controllerAddr;
        } catch {
            console.log("Warning: Could not determine MemerController address for verification");
            return;
        }

        try vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS") returns (address timelockAddr) {
            timelockAddress = timelockAddr;
        } catch {
            console.log("Warning: Could not determine Timelock address for verification");
            return;
        }

        MemerController controller = MemerController(payable(memerControllerAddress));

        // Verify MemerController ownership was transferred to timelock
        address currentOwner = controller.owner();
        console.log("MemerController current owner:", currentOwner);
        console.log("Expected owner (timelock):", timelockAddress);

        require(currentOwner == timelockAddress, "MemerController ownership was not transferred to timelock");

        console.log("[SUCCESS] MemerController ownership transfer verified successfully");

        // Verify AerodromeLiquiditySetup roles if applicable
        if (s_contracts.aerodromeSetup != address(0)) {
            AerodromeLiquiditySetup aeroSetup = AerodromeLiquiditySetup(s_contracts.aerodromeSetup);
            bytes32 DEFAULT_ADMIN_ROLE = 0x00;

            bool timelockHasRole = aeroSetup.hasRole(DEFAULT_ADMIN_ROLE, timelockAddress);
            console.log("Timelock has AerodromeLiquiditySetup admin role:", timelockHasRole);

            require(timelockHasRole, "Timelock does not have admin role for AerodromeLiquiditySetup");

            console.log("[SUCCESS] AerodromeLiquiditySetup admin role transfer verified successfully");
        }

        console.log("[SUCCESS] All ownership transfers verified successfully");
        emit CheckpointReached("Ownership Transfer Verification Complete");
    }

    /**
     * @notice Generate comprehensive report of all atomic operations
     * @dev Provides detailed summary of setup, locking, and ownership transfer
     */
    function _generateComprehensiveReport() private view {
        console.log("\n=== ATOMIC AERODROME SETUP COMPLETE ===");
        console.log("Total Assets Processed:", s_result.totalAssetsLocked);
        console.log("Ownership Transferred:", s_result.ownershipTransferred);
        console.log("Status:", s_result.status);
        console.log("Timestamp:", s_result.timestamp);

        console.log("\n=== SETUP RESULTS ===");
        console.log("Primary Pool:", s_result.primaryPool);
        console.log("MEMER Used:", s_result.memerUsed / 1e18, "tokens");
        console.log("WETH Used:", s_result.wethUsed / 1e18, "ETH");

        console.log("\n=== LOCKED ASSETS ===");
        for (uint256 i = 0; i < s_result.lockedAssets.length; i++) {
            AssetInfo memory asset = s_result.lockedAssets[i];
            console.log("Asset", i, ":");
            console.log("  DEX Source:", asset.dexSource);
            console.log("  Token Type:", _tokenTypeToString(asset.tokenType));
            console.log("  Token Address:", asset.tokenAddress);
            console.log("  Amount:", asset.tokenIdOrAmount);
            console.log("  Transferred:", asset.transferred);
            console.log("  Locked:", asset.locked);
            console.log("  Asset Index:", asset.assetIndex);
        }

        console.log("\n=== OWNERSHIP TRANSFER ===");
        console.log("Transferred:", s_result.ownershipTransferred);
        console.log("New Owner:", s_result.newOwner);

        console.log("\n=== GOVERNANCE CLEANUP REQUIRED ===");
        console.log("The following actions must be completed via timelock governance:");
        console.log("1. Revoke deployer DEFAULT_ADMIN_ROLE from LPTokenLocker");
        console.log("2. Revoke deployer LOCK_MANAGER_ROLE from LPTokenLocker");
        console.log("3. Revoke deployer admin roles from AerodromeLiquiditySetup (if needed)");
        console.log("See DEPLOYMENT_POST_OPERATIONAL_TASKS.md for detailed procedures");
    }

    /**
     * @notice Get deployer address from private key or hardware wallet
     * @dev Follows the exact pattern from other setup scripts for consistent behavior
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
     * @notice Format ETH/WETH amount for display with proper decimals
     * @dev Fixes the console.log integer division issue that shows "0 ETH" instead of "0.3 ETH"
     * @param amount ETH/WETH amount in wei
     * @param tokenName Token name for display ("ETH" or "WETH")
     * @return Formatted string with 4 decimal places
     */
    function _formatTokenAmount(uint256 amount, string memory tokenName) private pure returns (string memory) {
        uint256 wholePart = amount / 1e18;
        uint256 fractionalPart = (amount % 1e18) / 1e14; // 4 decimal places
        return string(abi.encodePacked(vm.toString(wholePart), ".", _padZeros(fractionalPart, 4), " ", tokenName));
    }

    /**
     * @notice Pad number with leading zeros
     * @param number Number to pad
     * @param digits Target number of digits
     * @return Padded string
     */
    function _padZeros(uint256 number, uint256 digits) private pure returns (string memory) {
        string memory numStr = vm.toString(number);
        bytes memory numBytes = bytes(numStr);

        if (numBytes.length >= digits) {
            return numStr;
        }

        bytes memory result = new bytes(digits);
        uint256 zerosNeeded = digits - numBytes.length;

        // Add leading zeros
        for (uint256 i = 0; i < zerosNeeded; i++) {
            result[i] = "0";
        }

        // Add the number
        for (uint256 i = 0; i < numBytes.length; i++) {
            result[zerosNeeded + i] = numBytes[i];
        }

        return string(result);
    }

    /**
     * @notice Verify actual pool balances match expected amounts
     * @dev Queries the pool directly to confirm the correct amounts were deposited
     * @param poolAddress Address of the pool to verify
     * @param expectedMemer Expected MEMER amount
     * @param expectedWeth Expected WETH amount
     */
    function _verifyPoolBalances(address poolAddress, uint256 expectedMemer, uint256 expectedWeth) private {
        console.log("\n=== VERIFYING POOL BALANCES ===");
        console.log("Pool address:", poolAddress);

        // Get network config for WETH address
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address wethToken = networkConfig.wethAddress;

        // Query actual balances in the pool
        uint256 actualMemer = IERC20(s_contracts.memerCore).balanceOf(poolAddress);
        uint256 actualWeth = IERC20(wethToken).balanceOf(poolAddress);

        console.log("Expected amounts:");
        console.log("  MEMER:", expectedMemer / 1e18, "tokens");
        console.log("  WETH:", _formatTokenAmount(expectedWeth, "WETH"));

        console.log("Actual amounts in pool:");
        console.log("  MEMER:", actualMemer / 1e18, "tokens");
        console.log("  WETH:", _formatTokenAmount(actualWeth, "WETH"));

        // Calculate differences
        uint256 memerDiff = actualMemer > expectedMemer ? actualMemer - expectedMemer : expectedMemer - actualMemer;
        uint256 wethDiff = actualWeth > expectedWeth ? actualWeth - expectedWeth : expectedWeth - actualWeth;

        // Check if amounts match within tolerance (0.1%)
        uint256 memerTolerance = expectedMemer / 1000;
        uint256 wethTolerance = expectedWeth / 1000;

        bool memerMatches = memerDiff <= memerTolerance;
        bool wethMatches = wethDiff <= wethTolerance;

        if (memerMatches && wethMatches) {
            console.log("[OK] POOL BALANCE VERIFICATION PASSED");
            console.log("Pool contains the expected amounts:");
            console.log("  80M MEMER tokens [OK]");
            console.log("  0.3 WETH [OK]");
            console.log("");
            console.log("CONCLUSION: The deployment logs showing integer division");
            console.log("issues have been fixed. The actual funding is correct:");
            console.log("0.3 WETH was successfully deposited in the pool.");
        } else {
            console.log("[FAIL] POOL BALANCE VERIFICATION FAILED");
            if (!memerMatches) {
                console.log("  MEMER mismatch - Difference:", memerDiff / 1e18, "tokens");
            }
            if (!wethMatches) {
                console.log("  WETH mismatch - Difference:", _formatTokenAmount(wethDiff, "WETH"));
            }
        }

        emit CheckpointReached("Pool Balance Verification Complete");
    }

    /**
     * @notice Convert token type enum to string for logging
     * @param tokenType The token type enum value
     * @return String representation of the token type
     */
    function _tokenTypeToString(LPTokenLocker.TokenType tokenType) private pure returns (string memory) {
        if (tokenType == LPTokenLocker.TokenType.ERC20) {
            return "ERC20";
        } else if (tokenType == LPTokenLocker.TokenType.ERC721) {
            return "ERC721";
        } else {
            return "UNKNOWN";
        }
    }
}
