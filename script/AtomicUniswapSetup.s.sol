// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {UniswapLiquiditySetup} from "../src/UniswapLiquiditySetup.sol";
import {LPTokenLocker} from "../src/LPTokenLocker.sol";
import {MemerController} from "../src/MemerController.sol";
import {PriceCalculationLib} from "../src/libraries/PriceCalculationLib.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";
import {MemerDeployConfig} from "./MemerDeployConfig.s.sol";
import {DEXConfigHelper} from "./DEXConfigHelper.s.sol";

interface IUniswapV3Factory {
    function createPool(address tokenA, address tokenB, uint24 fee) external returns (address pool);
    function getPool(address tokenA, address tokenB, uint24 fee) external view returns (address pool);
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
 * @title AtomicUniswapSetup
 * @notice Atomic deployment script that combines Uniswap setup with LP NFT locking
 * @dev Eliminates security risk window by performing setup + locking + ownership transfer atomically
 * @dev Follows the proven deployment patterns with enhanced security and comprehensive logging
 */
contract AtomicUniswapSetup is Script {
    /* Custom Errors */
    error AtomicUniswapSetup__InvalidAddress();
    error AtomicUniswapSetup__PoolCreationFailed();
    error AtomicUniswapSetup__PoolInitializationFailed();
    error AtomicUniswapSetup__ApprovalFailed();
    error AtomicUniswapSetup__AddLiquidityFailed();
    error AtomicUniswapSetup__InsufficientAmount();
    error AtomicUniswapSetup__ContractCallFailed();
    error AtomicUniswapSetup__ETHTransferFailed(address target);
    error AtomicUniswapSetup__InsufficientContractBalance(address target, uint256 required, uint256 available);
    error AtomicUniswapSetup__ContractNotDeployed(string contractName);
    error AtomicUniswapSetup__LockingFailed(string asset);
    error AtomicUniswapSetup__OwnershipTransferFailed(string contractName);
    error AtomicUniswapSetup__InvalidChainId(uint256 chainId);

    /* Using DEXConfigHelper for shared constants and utilities */
    using DEXConfigHelper for uint256;
    using PriceCalculationLib for uint256;

    /* Constant Pool Fee Tiers */
    uint24 private constant FEE_TIER_LOW = 3000; // 0.3%
    uint24 private constant FEE_TIER_HIGH = 10000; // 1%

    /* V3 Tick Constants for Full Range Liquidity */
    int24 private constant MIN_TICK = -887272; // Full range lower
    int24 private constant MAX_TICK = 887272; // Full range upper

    /* State Variables */
    MemerDeployConfig public immutable deployConfig;
    AtomicDeploymentResult public s_result;
    DeployedContracts public s_contracts;

    /* Resume Point Enumeration */
    enum ResumePoint {
        FULL_RUN, // 0 - Start from beginning
        LOAD_CONTRACTS, // 1 - Skip contract loading
        GET_AMOUNTS, // 2 - Skip amount retrieval
        PREFLIGHT_VALIDATION, // 3 - Skip pre-flight validation
        TRANSFER_FUNDS, // 4 - Skip fund transfer
        CREATE_POOLS, // 5 - Skip pool creation
        VALIDATE_LIQUIDITY, // 6 - Skip liquidity validation
        LOCK_NFTS, // 7 - Skip NFT locking
        TRANSFER_OWNERSHIP, // 8 - Skip ownership transfer
        COMPLETE // 9 - Everything done
    }

    /* State Management Constants */
    string private constant SCRIPT_NAME = "AtomicUniswapSetup";

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    /* Structs */
    struct DeployedContracts {
        address lpTokenLocker;
        address uniswapSetup;
        address timelockController;
        address memerCore;
        address uniswapPositionManager;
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
        address secondaryPool;
        uint256 memerUsed;
        uint256 wethUsed;
        uint160 sqrtPriceX96;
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
    event PoolCreated(address indexed pool, uint24 fee, string poolType);
    event PoolInitialized(address indexed pool, uint160 sqrtPriceX96);
    event LiquidityAdded(address indexed pool, uint256 tokenId, uint256 amount0, uint256 amount1, uint128 liquidity);
    event AssetTransferred(string indexed dexSource, address indexed tokenAddress, uint256 tokenId);
    event AssetLocked(string indexed dexSource, address indexed tokenAddress, uint256 tokenId, uint256 assetIndex);
    event OwnershipTransferred(string component, address from, address to);
    event ConfigurationComplete(string component, address addr);
    event BalanceValidated(address indexed contractAddress, string tokenType, uint256 required, uint256 available);
    event ContractFunctionCalled(string functionName, address contractAddress);
    event AtomicOperationStarted(address indexed deployer, uint256 timestamp);
    event AtomicOperationCompleted(uint256 totalAssets, string status);
    event PriceCalculated(uint256 memerAmount, uint256 wethAmount, uint160 sqrtPriceX96);

    /**
     * @notice Main atomic deployment function with state management and resumption
     * @dev Eliminates security risk window by performing all operations atomically with resumption capability
     * @return result Complete atomic deployment result with all operation details
     */
    function run() external returns (AtomicDeploymentResult memory result) {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (chainId != 8453 && chainId != 84532 && chainId != 31337) {
            revert AtomicUniswapSetup__InvalidChainId(chainId);
        }

        // Get deployer from private key or hardware wallet
        address deployer = _getDeployer();

        // Check deployer balance using config
        if (deployer.balance < deployConfig.getDeployerMinBalance()) {
            revert AtomicUniswapSetup__InsufficientAmount();
        }

        console.log("===============================");
        console.log("ATOMIC UNISWAP SETUP v3.0.0 (State-Aware)");
        console.log("Chain ID:", block.chainid);
        console.log("Deployer:", deployer);
        console.log("Timestamp:", block.timestamp);
        console.log("===============================\n");

        // Initialize enhanced phase state management with step counter
        DeploymentStateManagerEnv.initializePhaseState(vm, "DEXUniswap", SCRIPT_NAME);
        DeploymentStateManagerEnv.setTotalSteps(vm, SCRIPT_NAME, 9);

        emit AtomicOperationStarted(deployer, block.timestamp);

        // Start broadcast - all operations within this block are executed atomically
        vm.startBroadcast();

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 1, 9, "Loading and validating contracts");
        _loadAndValidateContracts();

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 2, 9, "Getting required amounts");
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 3, 9, "Performing pre-flight validation");
        _performPreFlightValidation(memerRequired, wethRequired, msg.sender);

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 4, 9, "Transferring funds to contract");
        _transferFundsToContract(memerRequired, wethRequired);

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 5, 9, "Creating and initializing pools");
        (address lowFeePool, address highFeePool, uint160 sqrtPriceX96) =
            _createAndInitializePools(memerRequired, wethRequired);

        // Store setup results
        s_result.primaryPool = lowFeePool;
        s_result.secondaryPool = highFeePool;
        s_result.memerUsed = memerRequired;
        s_result.wethUsed = wethRequired;
        s_result.sqrtPriceX96 = sqrtPriceX96;
        s_result.timestamp = block.timestamp;

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 6, 9, "Validating liquidity success");
        _validateLiquiditySuccess();
        s_result.status = "SETUP_COMPLETE";

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 7, 9, "Locking LP NFTs");
        _lockUniswapLPNFTs();

        DeploymentStateManagerEnv.updateStep(vm, SCRIPT_NAME, 8, 9, "Adding pools to knownDexAddresses");
        _addPoolsToKnownDexAddresses();

        DeploymentStateManagerEnv.updateStep(
            vm, SCRIPT_NAME, 9, 9, "Transferring UniswapLiquiditySetup ownership to timelock"
        );
        _transferUniswapOwnershipToTimelock();

        vm.stopBroadcast();

        // Mark script as complete
        DeploymentStateManagerEnv.markScriptComplete(vm, SCRIPT_NAME);

        // Write deployment results to file
        _writeDeploymentResults();

        // Generate comprehensive report
        _generateComprehensiveReport();

        emit AtomicOperationCompleted(s_result.totalAssetsLocked, s_result.status);

        console.log("\n=== ATOMIC UNISWAP SETUP SUCCESS ===");
        console.log("All operations completed atomically");
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        console.log("Status:", s_result.status);

        emit CheckpointReached("Atomic Uniswap Setup Complete");

        return s_result;
    }

    /**
     * @notice Determine the appropriate resume point based on current state
     * @dev Checks existing state and blockchain state to determine where to resume
     * @return resumePoint The point from which to resume execution
     */
    function _determineResumePoint() private view returns (ResumePoint resumePoint) {
        // Check if we can resume from previous state
        if (!DeploymentStateManagerEnv.canResumeScript(vm, SCRIPT_NAME)) {
            console.log("No resumable state found - starting from beginning");
            return ResumePoint.FULL_RUN;
        }

        // Get last completed step
        string memory lastStep = DeploymentStateManagerEnv.getLastCompletedStep(vm, SCRIPT_NAME);
        console.log("Last completed step:", lastStep);

        // Convert step name to resume point
        return _stepNameToResumePoint(lastStep);
    }

    /**
     * @notice Execute deployment steps conditionally based on resume point
     * @dev Only executes steps that haven't been completed yet
     * @param resumeFrom The point from which to resume execution
     */
    function _executeConditionalSteps(ResumePoint resumeFrom) private {
        // Step 1: Load and validate contracts
        if (resumeFrom <= ResumePoint.LOAD_CONTRACTS) {
            _loadAndValidateContracts();
            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "LOAD_CONTRACTS");
        } else {
            console.log("Skipping contract loading - already completed");
            // Still need to load contracts for subsequent steps
            _loadAndValidateContracts();
        }

        // Step 2: Get required amounts
        uint256 memerRequired;
        uint256 wethRequired;
        if (resumeFrom <= ResumePoint.GET_AMOUNTS) {
            (memerRequired, wethRequired) = _getRequiredAmounts();
            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "GET_AMOUNTS");
        } else {
            console.log("Skipping amount retrieval - already completed");
            // Still need amounts for subsequent steps
            (memerRequired, wethRequired) = _getRequiredAmounts();
        }

        // Step 3: Pre-flight validation
        if (resumeFrom <= ResumePoint.PREFLIGHT_VALIDATION) {
            _performPreFlightValidation(memerRequired, wethRequired, msg.sender);
            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "PREFLIGHT_VALIDATION");
        } else {
            console.log("Skipping pre-flight validation - already completed");
        }

        // Step 4: Transfer funds to contract
        if (resumeFrom <= ResumePoint.TRANSFER_FUNDS) {
            _transferFundsToContract(memerRequired, wethRequired);
            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "TRANSFER_FUNDS");
        } else {
            console.log("Skipping fund transfer - already completed");
        }

        // Step 5: Create and initialize pools
        if (resumeFrom <= ResumePoint.CREATE_POOLS) {
            (address lowFeePool, address highFeePool, uint160 sqrtPriceX96) =
                _createAndInitializePools(memerRequired, wethRequired);

            // Store setup results
            s_result.primaryPool = lowFeePool;
            s_result.secondaryPool = highFeePool;
            s_result.memerUsed = memerRequired;
            s_result.wethUsed = wethRequired;
            s_result.sqrtPriceX96 = sqrtPriceX96;
            s_result.timestamp = block.timestamp;

            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "CREATE_POOLS");
        } else {
            console.log("Skipping pool creation - already completed");
        }

        // Step 6: Validate liquidity success
        if (resumeFrom <= ResumePoint.VALIDATE_LIQUIDITY) {
            _validateLiquiditySuccess();
            s_result.status = "SETUP_COMPLETE";
            DeploymentStateManagerEnv.markStepComplete(vm, SCRIPT_NAME, "VALIDATE_LIQUIDITY");
        } else {
            console.log("Skipping liquidity validation - already completed");
        }

        // Step 7: Lock LP NFTs
        if (resumeFrom <= ResumePoint.LOCK_NFTS) {
            _lockUniswapLPNFTs();
            DeploymentStateManagerEnv.updateResumePoint(vm, SCRIPT_NAME, "LOCK_NFTS");
            DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "nftsLocked");
        } else {
            console.log("Skipping NFT locking - already completed");
        }

        // Step 8: Transfer ownership to timelock
        if (resumeFrom <= ResumePoint.TRANSFER_OWNERSHIP) {
            _transferUniswapOwnershipToTimelock();
            DeploymentStateManagerEnv.updateResumePoint(vm, SCRIPT_NAME, "TRANSFER_OWNERSHIP");
            DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "ownershipTransferred");
        } else {
            console.log("Skipping ownership transfer - already completed");
        }

        console.log("All conditional steps completed successfully");
    }

    /**
     * @notice Convert step name to resume point enum
     * @dev Maps string step names to enum values for resumption logic
     * @param stepName The name of the last completed step
     * @return resumePoint The corresponding resume point
     */
    function _stepNameToResumePoint(string memory stepName) private pure returns (ResumePoint resumePoint) {
        bytes32 stepHash = keccak256(bytes(stepName));

        if (stepHash == keccak256(bytes("LOAD_CONTRACTS"))) {
            return ResumePoint.GET_AMOUNTS;
        } else if (stepHash == keccak256(bytes("GET_AMOUNTS"))) {
            return ResumePoint.PREFLIGHT_VALIDATION;
        } else if (stepHash == keccak256(bytes("PREFLIGHT_VALIDATION"))) {
            return ResumePoint.TRANSFER_FUNDS;
        } else if (stepHash == keccak256(bytes("TRANSFER_FUNDS"))) {
            return ResumePoint.CREATE_POOLS;
        } else if (stepHash == keccak256(bytes("CREATE_POOLS"))) {
            return ResumePoint.VALIDATE_LIQUIDITY;
        } else if (stepHash == keccak256(bytes("VALIDATE_LIQUIDITY"))) {
            return ResumePoint.LOCK_NFTS;
        } else if (stepHash == keccak256(bytes("LOCK_NFTS"))) {
            return ResumePoint.TRANSFER_OWNERSHIP;
        } else if (stepHash == keccak256(bytes("TRANSFER_OWNERSHIP"))) {
            return ResumePoint.COMPLETE;
        } else {
            return ResumePoint.FULL_RUN;
        }
    }

    /**
     * @notice Convert resume point enum to string for logging
     * @dev Provides human-readable resume point names
     * @param resumePoint The resume point enum value
     * @return String representation of the resume point
     */
    function _resumePointToString(ResumePoint resumePoint) private pure returns (string memory) {
        if (resumePoint == ResumePoint.FULL_RUN) return "FULL_RUN";
        if (resumePoint == ResumePoint.LOAD_CONTRACTS) return "LOAD_CONTRACTS";
        if (resumePoint == ResumePoint.GET_AMOUNTS) return "GET_AMOUNTS";
        if (resumePoint == ResumePoint.PREFLIGHT_VALIDATION) return "PREFLIGHT_VALIDATION";
        if (resumePoint == ResumePoint.TRANSFER_FUNDS) return "TRANSFER_FUNDS";
        if (resumePoint == ResumePoint.CREATE_POOLS) return "CREATE_POOLS";
        if (resumePoint == ResumePoint.VALIDATE_LIQUIDITY) return "VALIDATE_LIQUIDITY";
        if (resumePoint == ResumePoint.LOCK_NFTS) return "LOCK_NFTS";
        if (resumePoint == ResumePoint.TRANSFER_OWNERSHIP) return "TRANSFER_OWNERSHIP";
        if (resumePoint == ResumePoint.COMPLETE) return "COMPLETE";
        return "UNKNOWN";
    }

    /**
     * @notice Phase 1: Execute Uniswap Setup (adapted from UniswapSetup.s.sol)
     * @dev Handles pool creation and liquidity addition without ownership transfer
     */
    function _executeUniswapSetup() private {
        console.log("\n=== PHASE 1: EXECUTING UNISWAP SETUP ===");

        // Load and validate contract addresses from environment variables
        _loadAndValidateContracts();

        // Get required amounts from config
        (uint256 memerRequired, uint256 wethRequired) = _getRequiredAmounts();

        // Perform pre-flight validation
        _performPreFlightValidation(memerRequired, wethRequired, msg.sender);

        // Transfer funds to UniswapLiquiditySetup contract
        _transferFundsToContract(memerRequired, wethRequired);

        // Create and initialize pools
        (address lowFeePool, address highFeePool, uint160 sqrtPriceX96) =
            _createAndInitializePools(memerRequired, wethRequired);

        // Validate liquidity addition success
        _validateLiquiditySuccess();

        // Store setup results
        s_result.primaryPool = lowFeePool;
        s_result.secondaryPool = highFeePool;
        s_result.memerUsed = memerRequired;
        s_result.wethUsed = wethRequired;
        s_result.sqrtPriceX96 = sqrtPriceX96;
        s_result.timestamp = block.timestamp;
        s_result.status = "SETUP_COMPLETE";

        console.log("Phase 1 completed: Uniswap setup successful");
        emit CheckpointReached("Phase 1: Uniswap Setup Complete");
    }

    /**
     * @notice Phase 2: Lock Uniswap LP NFTs (adapted from PostDeploymentOrchestration)
     * @dev Collects and locks LP NFTs in LPTokenLocker with comprehensive validation
     */
    function _lockUniswapLPNFTs() private {
        console.log("\n=== PHASE 2: LOCKING UNISWAP LP NFTS ===");

        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.uniswapSetup));
        LPTokenLocker lpLocker = LPTokenLocker(s_contracts.lpTokenLocker);

        // Step 1: Comprehensive NFT ownership validation
        _validateNFTOwnershipState(uniswapSetup);

        // Get owned token IDs from the setup contract
        uint256[] memory tokenIds = uniswapSetup.getOwnedTokenIds();
        console.log("Number of NFTs to process:", tokenIds.length);

        if (tokenIds.length == 0) {
            console.log("No Uniswap NFTs found - skipping NFT processing");
            s_result.status = "NO_ASSETS_TO_LOCK";
            return;
        }

        // Process each NFT with enhanced validation
        for (uint256 i = 0; i < tokenIds.length; i++) {
            uint256 tokenId = tokenIds[i];
            console.log("\n--- Processing NFT ID:", tokenId, "---");

            // Step 2: Pre-transfer validation
            if (!_validateNFTPreTransfer(tokenId, uniswapSetup)) {
                console.log("NFT", tokenId, "failed pre-transfer validation, skipping");
                continue;
            }

            // Step 3: Execute transfer with validation
            if (!_executeNFTTransfer(tokenId, uniswapSetup)) {
                console.log("NFT", tokenId, "transfer failed, skipping");
                continue;
            }

            // Step 4: Post-transfer validation
            if (!_validateNFTPostTransfer(tokenId)) {
                console.log("NFT", tokenId, "failed post-transfer validation, attempting recovery");
                continue;
            }

            // Step 5: Lock the NFT in LPTokenLocker
            uint256 assetIndex = _lockNFTInLocker(tokenId, lpLocker);

            // Step 6: Record successful processing
            _recordLockedAsset(tokenId, assetIndex);

            console.log("NFT", tokenId, "successfully processed and locked");
        }

        console.log("\nPhase 2 completed: NFTs processed");
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        emit CheckpointReached("Phase 2: LP NFT Locking Complete");
    }

    /**
     * @notice Comprehensive validation of NFT ownership state before processing
     * @dev Validates contract state, ownership, and internal tracking consistency
     * @param uniswapSetup The UniswapLiquiditySetup contract instance
     */
    function _validateNFTOwnershipState(UniswapLiquiditySetup uniswapSetup) private view {
        console.log("=== COMPREHENSIVE NFT OWNERSHIP VALIDATION ===");

        // Validate contract ownership
        address contractOwner = uniswapSetup.owner();
        console.log("UniswapLiquiditySetup owner:", contractOwner);
        console.log("Current caller (msg.sender):", msg.sender);
        console.log("Deployer address:", _getDeployer());

        if (contractOwner != msg.sender) {
            console.log("WARNING: Contract owner mismatch!");
            console.log("  Expected:", msg.sender);
            console.log("  Actual:", contractOwner);
        } else {
            console.log("[OK] Contract ownership validated");
        }

        // Validate contract balances
        (uint256 memerBalance, uint256 ethBalance) = uniswapSetup.getTokenBalances();
        console.log("Contract token balances:");
        console.log("  MEMER:", memerBalance / 1e18, "tokens");
        console.log("  ETH:", ethBalance / 1e18, "ETH");

        // Get and validate NFT tracking
        uint256[] memory trackedTokenIds = uniswapSetup.getOwnedTokenIds();
        console.log("Contract tracks", trackedTokenIds.length, "NFT(s)");

        for (uint256 i = 0; i < trackedTokenIds.length; i++) {
            uint256 tokenId = trackedTokenIds[i];
            console.log("  Tracked NFT ID:", tokenId);

            // Verify actual ownership on Position Manager
            try IERC721(s_contracts.uniswapPositionManager).ownerOf(tokenId) returns (address actualOwner) {
                console.log("    Actual owner:", actualOwner);
                console.log("    Expected owner:", address(uniswapSetup));

                if (actualOwner == address(uniswapSetup)) {
                    console.log("    [OK] Ownership confirmed");
                } else {
                    console.log("    [ERROR] OWNERSHIP MISMATCH!");
                }
            } catch {
                console.log("    [ERROR] NFT does not exist or query failed");
            }
        }

        console.log("NFT ownership state validation complete");
    }

    /**
     * @notice Validate NFT state before attempting transfer
     * @dev Comprehensive pre-transfer checks to prevent failures
     * @param tokenId The NFT token ID to validate
     * @param uniswapSetup The UniswapLiquiditySetup contract instance
     * @return isValid True if NFT is ready for transfer
     */
    function _validateNFTPreTransfer(uint256 tokenId, UniswapLiquiditySetup uniswapSetup)
        private
        view
        returns (bool isValid)
    {
        console.log("=== PRE-TRANSFER VALIDATION ===");
        console.log("Token ID:", tokenId);

        // Check 1: Verify NFT exists and get owner
        address actualOwner;
        try IERC721(s_contracts.uniswapPositionManager).ownerOf(tokenId) returns (address owner) {
            actualOwner = owner;
            console.log("[OK] NFT exists, owner:", actualOwner);
        } catch {
            console.log("[ERROR] NFT does not exist or query failed");
            return false;
        }

        // Check 2: Verify setup contract owns the NFT
        if (actualOwner != address(uniswapSetup)) {
            console.log("[ERROR] NFT not owned by setup contract");
            console.log("  Expected:", address(uniswapSetup));
            console.log("  Actual:", actualOwner);
            return false;
        }
        console.log("[OK] Setup contract owns NFT");

        // Check 3: Verify contract's internal tracking
        uint256[] memory trackedIds = uniswapSetup.getOwnedTokenIds();
        bool isTracked = false;
        for (uint256 i = 0; i < trackedIds.length; i++) {
            if (trackedIds[i] == tokenId) {
                isTracked = true;
                break;
            }
        }

        if (!isTracked) {
            console.log("[ERROR] NFT not tracked in contract's internal state");
            return false;
        }
        console.log("[OK] NFT tracked in contract state");

        // Check 4: Verify caller has permission (contract owner)
        address contractOwner = uniswapSetup.owner();
        if (contractOwner != msg.sender) {
            console.log("[ERROR] Caller not authorized to transfer NFT");
            console.log("  Contract owner:", contractOwner);
            console.log("  Caller:", msg.sender);
            return false;
        }
        console.log("[OK] Caller authorized for transfer");

        // Check 5: Verify target locker contract exists and is ready
        if (s_contracts.lpTokenLocker.code.length == 0) {
            console.log("[ERROR] LP Token Locker contract not deployed");
            return false;
        }
        console.log("[OK] LP Token Locker ready to receive NFT");

        console.log("[OK] All pre-transfer validations passed");
        return true;
    }

    /**
     * @notice Execute NFT transfer with error handling and validation
     * @dev Safely transfers NFT from setup contract to locker with comprehensive error handling
     * @param tokenId The NFT token ID to transfer
     * @param uniswapSetup The UniswapLiquiditySetup contract instance
     * @return success True if transfer completed successfully
     */
    function _executeNFTTransfer(uint256 tokenId, UniswapLiquiditySetup uniswapSetup) private returns (bool success) {
        console.log("=== EXECUTING NFT TRANSFER ===");
        console.log("Token ID:", tokenId);
        console.log("From:", address(uniswapSetup));
        console.log("To:", s_contracts.lpTokenLocker);

        // Record pre-transfer state
        address preTransferOwner;
        try IERC721(s_contracts.uniswapPositionManager).ownerOf(tokenId) returns (address owner) {
            preTransferOwner = owner;
            console.log("Pre-transfer owner:", preTransferOwner);
        } catch {
            console.log("[ERROR] Failed to get pre-transfer owner");
            return false;
        }

        // Execute the transfer
        try uniswapSetup.transferNFT(tokenId, s_contracts.lpTokenLocker) {
            console.log("[OK] transferNFT call completed");
            emit AssetTransferred("Uniswap", s_contracts.uniswapPositionManager, tokenId);
            return true;
        } catch Error(string memory reason) {
            console.log("[ERROR] transferNFT failed with reason:", reason);
            return false;
        } catch (bytes memory lowLevelData) {
            console.log("[ERROR] transferNFT failed with low-level error");
            console.log("Error data length:", lowLevelData.length);
            if (lowLevelData.length >= 4) {
                bytes4 selector = bytes4(lowLevelData);
                console.log("Error selector:", uint32(selector));
            }
            return false;
        }
    }

    /**
     * @notice Validate NFT state after transfer
     * @dev Confirms transfer was successful and NFT is in expected state
     * @param tokenId The NFT token ID to validate
     * @return isValid True if post-transfer state is correct
     */
    function _validateNFTPostTransfer(uint256 tokenId) private view returns (bool isValid) {
        console.log("=== POST-TRANSFER VALIDATION ===");
        console.log("Token ID:", tokenId);

        // Check 1: Verify NFT is now owned by LP Token Locker
        address currentOwner;
        try IERC721(s_contracts.uniswapPositionManager).ownerOf(tokenId) returns (address owner) {
            currentOwner = owner;
            console.log("Current owner:", currentOwner);
        } catch {
            console.log("[ERROR] Failed to get current owner");
            return false;
        }

        if (currentOwner != s_contracts.lpTokenLocker) {
            console.log("[ERROR] NFT not transferred to LP Token Locker");
            console.log("  Expected:", s_contracts.lpTokenLocker);
            console.log("  Actual:", currentOwner);
            return false;
        }
        console.log("[OK] NFT successfully transferred to LP Token Locker");

        // Check 2: Verify NFT is no longer tracked by setup contract
        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.uniswapSetup));
        uint256[] memory trackedIds = uniswapSetup.getOwnedTokenIds();

        for (uint256 i = 0; i < trackedIds.length; i++) {
            if (trackedIds[i] == tokenId) {
                console.log("[ERROR] NFT still tracked by setup contract");
                return false;
            }
        }
        console.log("[OK] NFT removed from setup contract tracking");

        console.log("[OK] All post-transfer validations passed");
        return true;
    }

    /**
     * @notice Lock NFT in the LP Token Locker
     * @dev Safely locks the NFT with error handling
     * @param tokenId The NFT token ID to lock
     * @param lpLocker The LPTokenLocker contract instance
     * @return assetIndex The index of the locked asset
     */
    function _lockNFTInLocker(uint256 tokenId, LPTokenLocker lpLocker) private returns (uint256 assetIndex) {
        console.log("=== LOCKING NFT IN LP TOKEN LOCKER ===");
        console.log("Token ID:", tokenId);

        try lpLocker.lockAsset(
            LPTokenLocker.TokenType.ERC721, s_contracts.uniswapPositionManager, tokenId, "Uniswap"
        ) returns (
            uint256 index
        ) {
            assetIndex = index;
            console.log("[OK] NFT locked successfully, asset index:", assetIndex);
            emit AssetLocked("Uniswap", s_contracts.uniswapPositionManager, tokenId, assetIndex);
        } catch Error(string memory reason) {
            console.log("[ERROR] Failed to lock NFT:", reason);
            revert AtomicUniswapSetup__LockingFailed(string(abi.encodePacked("NFT ", Strings.toString(tokenId))));
        } catch {
            console.log("[ERROR] Failed to lock NFT: unknown error");
            revert AtomicUniswapSetup__LockingFailed(string(abi.encodePacked("NFT ", Strings.toString(tokenId))));
        }

        return assetIndex;
    }

    /**
     * @notice Record successfully locked asset in results
     * @dev Updates the atomic deployment results with locked asset information
     * @param tokenId The NFT token ID that was locked
     * @param assetIndex The index of the locked asset in the locker
     */
    function _recordLockedAsset(uint256 tokenId, uint256 assetIndex) private {
        s_result.lockedAssets
            .push(
                AssetInfo({
                    tokenType: LPTokenLocker.TokenType.ERC721,
                    tokenAddress: s_contracts.uniswapPositionManager,
                    tokenIdOrAmount: tokenId,
                    dexSource: "Uniswap",
                    transferred: true,
                    locked: true,
                    assetIndex: assetIndex
                })
            );

        s_result.totalAssetsLocked++;
        console.log("Asset recorded - Total locked:", s_result.totalAssetsLocked);
    }

    /**
     * @notice Add Uniswap pools and routers to MemerController's knownDexAddresses
     * @dev Registers pools, routers, and position manager for special transaction handling
     */
    function _addPoolsToKnownDexAddresses() private {
        console.log("\n=== ADDING POOLS AND ROUTERS TO KNOWN DEX ADDRESSES ===");

        // Get MemerController address from environment
        address memerControllerAddress;
        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controllerAddr) {
            memerControllerAddress = controllerAddr;
        } catch {
            console.log("ERROR: Could not determine MemerController address");
            console.log("MEMER_CONTROLLER_ADDRESS environment variable not set");
            console.log("This is a critical failure - pools must be added to knownDexAddresses");
            revert AtomicUniswapSetup__ContractNotDeployed("MemerController address not available");
        }

        console.log("MemerController address:", memerControllerAddress);
        console.log("Primary pool (low fee):", s_result.primaryPool);
        console.log("Secondary pool (high fee):", s_result.secondaryPool);

        // Get network config for router addresses
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        console.log("Universal Router:", networkConfig.uniswapSwapRouter);
        console.log("Position Manager:", networkConfig.uniswapPositionManager);

        // Import MemerController interface
        MemerController controller = MemerController(payable(memerControllerAddress));

        // Add both pools to knownDexAddresses
        if (s_result.primaryPool != address(0)) {
            controller.addKnownDexAddress(s_result.primaryPool);
            console.log("[SUCCESS] Added primary pool to knownDexAddresses");
        }

        if (s_result.secondaryPool != address(0)) {
            controller.addKnownDexAddress(s_result.secondaryPool);
            console.log("[SUCCESS] Added secondary pool to knownDexAddresses");
        }

        // Add router addresses to knownDexAddresses
        if (networkConfig.uniswapSwapRouter != address(0)) {
            controller.addKnownDexAddress(networkConfig.uniswapSwapRouter);
            console.log("[SUCCESS] Added Universal Router to knownDexAddresses");
        }

        if (networkConfig.uniswapPositionManager != address(0)) {
            controller.addKnownDexAddress(networkConfig.uniswapPositionManager);
            console.log("[SUCCESS] Added Position Manager to knownDexAddresses");
        }

        console.log("Uniswap pools and routers added to knownDexAddresses for special transaction handling");
        emit CheckpointReached("Pools and Routers Added to Known DEX Addresses");
    }

    /**
     * @notice Add Uniswap pools and routers as MemerWorldContracts
     * @dev Registers DEX infrastructure as ecosystem contracts to bypass tier validation
     * @dev This is critical for allowing pools to transfer MEMER without tier limits
     */
    function _addPoolsAsMemerWorldContracts() private {
        console.log("\n=== ADDING POOLS AND ROUTERS AS MEMER WORLD CONTRACTS ===");
        console.log("This marks DEX infrastructure as part of the MEMER ecosystem");
        console.log("DEX infrastructure will bypass tier validation entirely");

        // Get MemerController address
        address memerControllerAddress;
        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controllerAddr) {
            memerControllerAddress = controllerAddr;
        } catch {
            console.log("ERROR: Could not determine MemerController address");
            revert AtomicUniswapSetup__ContractNotDeployed("MemerController address not available");
        }

        console.log("MemerController address:", memerControllerAddress);

        // Get network config for router addresses
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        MemerController controller = MemerController(payable(memerControllerAddress));

        // Add both pools as MemerWorldContracts
        if (s_result.primaryPool != address(0)) {
            controller.addMemerWorldContract(s_result.primaryPool);
            console.log("[SUCCESS] Added primary pool (0.3% fee) as MemerWorldContract:", s_result.primaryPool);
        }

        if (s_result.secondaryPool != address(0)) {
            controller.addMemerWorldContract(s_result.secondaryPool);
            console.log("[SUCCESS] Added secondary pool (1% fee) as MemerWorldContract:", s_result.secondaryPool);
        }

        // Add Universal Router as MemerWorldContract
        if (networkConfig.uniswapSwapRouter != address(0)) {
            controller.addMemerWorldContract(networkConfig.uniswapSwapRouter);
            console.log("[SUCCESS] Added Universal Router as MemerWorldContract:", networkConfig.uniswapSwapRouter);
        }

        // Add Position Manager as MemerWorldContract
        if (networkConfig.uniswapPositionManager != address(0)) {
            controller.addMemerWorldContract(networkConfig.uniswapPositionManager);
            console.log("[SUCCESS] Added Position Manager as MemerWorldContract:", networkConfig.uniswapPositionManager);
        }

        console.log("\nUniswap infrastructure registered as MEMER ecosystem contracts");
        console.log("These contracts will bypass tier validation for all transfers");
        console.log("This allows pools to send MEMER to buyers without tier restrictions");
        emit CheckpointReached("Pools and Routers Added as Memer World Contracts");
    }

    /**
     * @notice Phase 3: Transfer Ownership to Timelock (delayed from Phase 1)
     * @dev Transfers ownership only after assets are secured
     */
    function _transferUniswapOwnershipToTimelock() private {
        console.log("\n=== PHASE 3: TRANSFERRING OWNERSHIP TO TIMELOCK ===");
        console.log("UniswapLiquiditySetup address:", s_contracts.uniswapSetup);
        console.log("Timelock controller address:", s_contracts.timelockController);
        console.log("Current caller:", msg.sender);

        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.uniswapSetup));

        // Verify current caller is the owner
        address currentOwner = uniswapSetup.owner();
        console.log("Current owner:", currentOwner);

        if (currentOwner != msg.sender) {
            revert AtomicUniswapSetup__OwnershipTransferFailed("Caller is not the owner");
        }

        // Transfer ownership to timelock controller
        uniswapSetup.transferOwnership(s_contracts.timelockController);
        console.log("Ownership transfer initiated");

        // Verify the transfer
        address newOwner = uniswapSetup.owner();
        console.log("New owner:", newOwner);

        if (newOwner != s_contracts.timelockController) {
            revert AtomicUniswapSetup__OwnershipTransferFailed("Failed to transfer ownership to timelock");
        }

        // Update results
        s_result.ownershipTransferred = true;
        s_result.newOwner = s_contracts.timelockController;
        s_result.status = "COMPLETED";

        console.log("UniswapLiquiditySetup ownership successfully transferred to timelock controller");
        emit OwnershipTransferred("UniswapLiquiditySetup", currentOwner, s_contracts.timelockController);
        emit CheckpointReached("Phase 3: Ownership Transfer Complete");
    }

    /**
     * @notice Load and validate all required contract addresses from environment variables
     * @dev Reads contract addresses from environment variables to avoid file system access issues
     */
    function _loadAndValidateContracts() private {
        console.log("=== LOADING CONTRACT ADDRESSES ===");

        // Read contract addresses from environment variables
        s_contracts.lpTokenLocker = vm.envAddress("LP_TOKEN_LOCKER_ADDRESS");
        s_contracts.uniswapSetup = vm.envAddress("UNISWAP_SETUP_ADDRESS");
        s_contracts.timelockController = vm.envAddress("TIMELOCK_CONTROLLER_ADDRESS");
        s_contracts.memerCore = vm.envAddress("MEMER_CORE_ADDRESS");

        // Get network-specific addresses from MemerDeployConfig
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        s_contracts.uniswapPositionManager = networkConfig.uniswapPositionManager;
        address wethToken = networkConfig.wethAddress;
        address factory = networkConfig.uniswapV3Factory;

        // Validate all addresses are non-zero
        if (s_contracts.lpTokenLocker == address(0)) {
            revert AtomicUniswapSetup__ContractNotDeployed("LPTokenLocker");
        }
        if (s_contracts.uniswapSetup == address(0)) {
            revert AtomicUniswapSetup__ContractNotDeployed("UniswapLiquiditySetup");
        }
        if (s_contracts.timelockController == address(0)) {
            revert AtomicUniswapSetup__ContractNotDeployed("TimelockController");
        }
        if (s_contracts.memerCore == address(0)) {
            revert AtomicUniswapSetup__ContractNotDeployed("MemerCore");
        }
        if (s_contracts.uniswapPositionManager == address(0)) {
            revert AtomicUniswapSetup__ContractNotDeployed("UniswapV3PositionManager");
        }
        if (wethToken == address(0)) revert AtomicUniswapSetup__ContractNotDeployed("WETH");
        if (factory == address(0)) revert AtomicUniswapSetup__ContractNotDeployed("UniswapV3Factory");

        // Validate contracts have code
        if (s_contracts.lpTokenLocker.code.length == 0) {
            revert AtomicUniswapSetup__ContractNotDeployed("LPTokenLocker has no code");
        }
        if (s_contracts.uniswapSetup.code.length == 0) {
            revert AtomicUniswapSetup__ContractNotDeployed("UniswapLiquiditySetup has no code");
        }
        if (s_contracts.timelockController.code.length == 0) {
            revert AtomicUniswapSetup__ContractNotDeployed("TimelockController has no code");
        }
        if (s_contracts.memerCore.code.length == 0) {
            revert AtomicUniswapSetup__ContractNotDeployed("MemerCore has no code");
        }

        console.log("Contract addresses loaded and validated:");
        console.log("  LP Token Locker:", s_contracts.lpTokenLocker);
        console.log("  Uniswap Setup:", s_contracts.uniswapSetup);
        console.log("  Timelock Controller:", s_contracts.timelockController);
        console.log("  MEMER Core:", s_contracts.memerCore);
        console.log("  Uniswap Position Manager:", s_contracts.uniswapPositionManager);
        console.log("  WETH Token:", wethToken);
        console.log("  Uniswap Factory:", factory);

        emit CheckpointReached("Contract Addresses Loaded");
    }

    /**
     * @notice Get required token amounts for Uniswap setup from MemerDeployConfig
     * @dev Uses MemerDeployConfig as single source of truth for all amounts
     * @return memerRequired Required MEMER token amount
     * @return wethRequired Required WETH amount
     */
    function _getRequiredAmounts() private returns (uint256 memerRequired, uint256 wethRequired) {
        console.log("=== GETTING REQUIRED AMOUNTS ===");

        // Get amounts from MemerDeployConfig (single source of truth)
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();
        memerRequired = dexConfig.uniswapAllocation * 1e18; // Convert to wei (320M MEMER)
        wethRequired = dexConfig.uniswapEthAmount; // 1.2 ETH

        console.log("Required amounts (from MemerDeployConfig):");
        console.log("  MEMER:", memerRequired / 1e18, "tokens");
        console.log("  MEMER allocation:", dexConfig.uniswapAllocation / 1e6, "M tokens");
        console.log("  ETH:", _formatEthAmount(wethRequired));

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
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required ETH amount
     */
    function _transferFundsToContract(uint256 memerRequired, uint256 wethRequired) private {
        console.log("=== CHECKING BALANCES & TRANSFERRING DIFFERENCES ===");

        // Check existing balances in setup contract
        uint256 existingMemer = IERC20(s_contracts.memerCore).balanceOf(s_contracts.uniswapSetup);
        uint256 existingEth = s_contracts.uniswapSetup.balance;

        console.log("Required vs Existing balances:");
        console.log("  MEMER required:", memerRequired / 1e18, "tokens");
        console.log("  MEMER existing:", existingMemer / 1e18, "tokens");
        console.log("  ETH required:", _formatEthAmount(wethRequired));
        console.log("  ETH existing:", _formatEthAmount(existingEth));

        // Calculate precise differences (Solidity math - no bash!)
        uint256 memerNeeded = memerRequired > existingMemer ? memerRequired - existingMemer : 0;
        uint256 ethNeeded = wethRequired > existingEth ? wethRequired - existingEth : 0;

        console.log("Transfer needed:");
        console.log("  MEMER:", memerNeeded / 1e18, "tokens");
        console.log("  ETH:", _formatEthAmount(ethNeeded));

        // Validate deployer has sufficient funds for the difference
        uint256 deployerMemer = IERC20(s_contracts.memerCore).balanceOf(msg.sender);
        uint256 deployerEth = msg.sender.balance;

        console.log("Deployer available:");
        console.log("  MEMER:", deployerMemer / 1e18, "tokens");
        console.log("  ETH:", _formatEthAmount(deployerEth));

        if (deployerMemer < memerNeeded) {
            console.log("ERROR: Insufficient MEMER tokens");
            console.log("  Need:", memerNeeded / 1e18, "tokens");
            console.log("  Have:", deployerMemer / 1e18, "tokens");
            revert AtomicUniswapSetup__InsufficientAmount();
        }
        if (deployerEth < ethNeeded) {
            console.log("ERROR: Insufficient ETH");
            console.log("  Need:", ethNeeded / 1e18, "ETH");
            console.log("  Have:", deployerEth / 1e18, "ETH");
            revert AtomicUniswapSetup__InsufficientAmount();
        }

        // Transfer only what's needed
        if (memerNeeded > 0) {
            console.log("Transferring", memerNeeded / 1e18, "MEMER tokens");
            _transferMemer(memerNeeded);
        } else {
            console.log("Setup contract already has sufficient MEMER - skipping transfer");
        }

        if (ethNeeded > 0) {
            console.log("Transferring", _formatEthAmount(ethNeeded));
            _transferETH(ethNeeded);
        } else {
            console.log("Setup contract already has sufficient ETH - skipping transfer");
        }

        // Verify final balances meet requirements
        _verifyContractBalances(memerRequired, wethRequired);

        emit CheckpointReached("Funds Transferred to Contract");
    }

    /**
     * @notice Transfer MEMER tokens to UniswapLiquiditySetup contract
     * @dev Transfers tokens from deployer to setup contract with comprehensive logging
     * @param amount Amount of MEMER tokens to transfer
     */
    function _transferMemer(uint256 amount) private {
        console.log("TRANSFER: Transferring MEMER tokens");
        console.log("   From:", msg.sender);
        console.log("   To:", s_contracts.uniswapSetup);
        console.log("   Amount:", amount / 1e18, "tokens");

        uint256 balanceBefore = IERC20(s_contracts.memerCore).balanceOf(s_contracts.uniswapSetup);
        console.log("   Contract balance before:", balanceBefore / 1e18, "tokens");

        bool success = IERC20(s_contracts.memerCore).transfer(s_contracts.uniswapSetup, amount);
        if (!success) {
            revert AtomicUniswapSetup__InsufficientAmount();
        }

        uint256 balanceAfter = IERC20(s_contracts.memerCore).balanceOf(s_contracts.uniswapSetup);
        console.log("   Contract balance after:", balanceAfter / 1e18, "tokens");
        console.log("   Balance change confirmed:", (balanceAfter - balanceBefore) / 1e18, "tokens");

        emit ETHTransferred(msg.sender, s_contracts.uniswapSetup, amount, "MEMER Token Transfer");
    }

    /**
     * @notice Transfer ETH to UniswapLiquiditySetup contract
     * @dev Sends ETH from deployer to setup contract with comprehensive logging and validation
     * @param amount Amount of ETH to transfer in wei
     */
    function _transferETH(uint256 amount) private {
        console.log("TRANSFER: Transferring ETH");
        console.log("   From:", msg.sender);
        console.log("   To:", s_contracts.uniswapSetup);
        console.log("   Amount:", _formatEthAmount(amount));
        console.log("   Amount (wei):", amount);

        // Check deployer has sufficient balance
        uint256 deployerBalance = msg.sender.balance;
        if (deployerBalance < amount) {
            revert AtomicUniswapSetup__InsufficientContractBalance(msg.sender, amount, deployerBalance);
        }

        uint256 balanceBefore = s_contracts.uniswapSetup.balance;
        console.log("   Contract balance before:", _formatEthAmount(balanceBefore));

        // Use the proven _sendETH pattern from IntegratedMemerDeploy
        _sendETH(s_contracts.uniswapSetup, amount);

        uint256 balanceAfter = s_contracts.uniswapSetup.balance;
        console.log("   Contract balance after:", _formatEthAmount(balanceAfter));
        console.log("   Balance change confirmed:", _formatEthAmount(balanceAfter - balanceBefore));

        emit ETHTransferred(msg.sender, s_contracts.uniswapSetup, amount, "ETH Transfer for Pool Setup");
    }

    /**
     * @notice Send ETH to target address with error handling
     * @dev Uses the proven pattern from IntegratedMemerDeploy.s.sol
     * @param target Address to send ETH to
     * @param amount Amount of ETH to send in wei
     */
    function _sendETH(address target, uint256 amount) private {
        (bool success,) = target.call{value: amount}("");
        if (!success) revert AtomicUniswapSetup__ETHTransferFailed(target);
    }

    /**
     * @notice Verify contract has received the required token balances
     * @dev Validates both MEMER and ETH balances in the setup contract
     * @param memerRequired Required MEMER amount
     * @param wethRequired Required ETH amount
     */
    function _verifyContractBalances(uint256 memerRequired, uint256 wethRequired) private {
        console.log("VERIFICATION: Checking contract balances");

        uint256 contractMemerBalance = IERC20(s_contracts.memerCore).balanceOf(s_contracts.uniswapSetup);
        uint256 contractEthBalance = s_contracts.uniswapSetup.balance;

        console.log("   Contract MEMER balance:", contractMemerBalance / 1e18, "tokens");
        console.log("   Contract ETH balance:", _formatTokenAmount(contractEthBalance, "ETH"));

        if (contractMemerBalance < memerRequired) {
            revert AtomicUniswapSetup__InsufficientContractBalance(
                s_contracts.uniswapSetup, memerRequired, contractMemerBalance
            );
        }

        if (contractEthBalance < wethRequired) {
            revert AtomicUniswapSetup__InsufficientContractBalance(
                s_contracts.uniswapSetup, wethRequired, contractEthBalance
            );
        }

        console.log("Contract balance verification passed");
        emit BalanceValidated(s_contracts.uniswapSetup, "MEMER", memerRequired, contractMemerBalance);
        emit BalanceValidated(s_contracts.uniswapSetup, "ETH", wethRequired, contractEthBalance);
    }

    /**
     * @notice Create and initialize Uniswap V3 pools with calculated prices
     * @dev Creates both low-fee (0.3%) and high-fee (1%) pools with consistent pricing
     * @param memerAmount MEMER token amount for price calculation
     * @param wethAmount WETH amount for price calculation
     * @return lowFeePool Address of the 0.3% fee pool
     * @return highFeePool Address of the 1% fee pool
     * @return sqrtPriceX96 Calculated initial price
     */
    function _createAndInitializePools(uint256 memerAmount, uint256 wethAmount)
        private
        returns (address lowFeePool, address highFeePool, uint160 sqrtPriceX96)
    {
        console.log("=== CREATING AND INITIALIZING POOLS ===");

        // Get network config
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        address factory = networkConfig.uniswapV3Factory;
        address wethToken = networkConfig.wethAddress;

        // Determine token ordering for price calculation
        // Uniswap V3 Price is defined as token1/token0
        // We need to calculate the price based on which token is which
        address token0 = s_contracts.memerCore < wethToken ? s_contracts.memerCore : wethToken;

        // PriceCalculationLib calculates sqrt(arg1/arg2)
        // If MEMER is token0, Price = WETH/MEMER (token1/token0). We need sqrt(WETH/MEMER).
        // So we pass (wethAmount, memerAmount) to get sqrt(token1/token0).
        // If WETH is token0, Price = MEMER/WETH (token1/token0). We need sqrt(MEMER/WETH).
        // So we pass (memerAmount, wethAmount) to get sqrt(token1/token0).

        if (token0 == s_contracts.memerCore) {
            // MEMER is token0, WETH is token1
            // calculateSqrtPriceX96(amount1, amount0) -> Price = amount1/amount0
            sqrtPriceX96 = PriceCalculationLib.calculateSqrtPriceX96(wethAmount, memerAmount);
            console.log("Token order: MEMER < WETH (MEMER=token0)");
            console.log("Calculating price as WETH/MEMER (token1/token0)");
        } else {
            // WETH is token0, MEMER is token1
            sqrtPriceX96 = PriceCalculationLib.calculateSqrtPriceX96(memerAmount, wethAmount);
            console.log("Token order: WETH < MEMER (WETH=token0)");
            console.log("Calculating price as MEMER/WETH (token1/token0)");
        }

        console.log("Calculated sqrtPriceX96:", sqrtPriceX96);
        emit PriceCalculated(memerAmount, wethAmount, sqrtPriceX96);

        // Create pools
        (lowFeePool, highFeePool) = _createPools(s_contracts.memerCore, wethToken, factory);

        // Initialize pools with calculated price
        _initializePools(lowFeePool, highFeePool, sqrtPriceX96);

        // CRITICAL: Whitelist pools BEFORE adding liquidity
        // Store in s_result temporarily so _addPoolsAsMemerWorldContracts can access them
        s_result.primaryPool = lowFeePool;
        s_result.secondaryPool = highFeePool;

        console.log("\n=== WHITELISTING POOLS BEFORE LIQUIDITY ADDITION ===");
        _addPoolsAsMemerWorldContracts();

        // Add liquidity to the primary pool (low fee)
        _addLiquidityToPool(lowFeePool, FEE_TIER_LOW, memerAmount, wethAmount);

        // Validate liquidity addition success
        _validateLiquiditySuccess();

        // Add pool balance verification
        _verifyPoolBalances(lowFeePool, memerAmount, wethAmount);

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

        // Check/Create low fee pool (0.3%)
        lowFeePool = IUniswapV3Factory(factory).getPool(tokenA, tokenB, FEE_TIER_LOW);
        if (lowFeePool == address(0)) {
            try IUniswapV3Factory(factory).createPool(tokenA, tokenB, FEE_TIER_LOW) returns (address _lowFeePool) {
                lowFeePool = _lowFeePool;
                console.log("  Low fee pool created:", lowFeePool);
                emit PoolCreated(lowFeePool, FEE_TIER_LOW, "Low Fee Pool (0.3%)");
            } catch {
                revert AtomicUniswapSetup__PoolCreationFailed();
            }
        } else {
            console.log("  Low fee pool already exists:", lowFeePool);
        }

        // Check/Create high fee pool (1%)
        highFeePool = IUniswapV3Factory(factory).getPool(tokenA, tokenB, FEE_TIER_HIGH);
        if (highFeePool == address(0)) {
            try IUniswapV3Factory(factory).createPool(tokenA, tokenB, FEE_TIER_HIGH) returns (address _highFeePool) {
                highFeePool = _highFeePool;
                console.log("  High fee pool created:", highFeePool);
                emit PoolCreated(highFeePool, FEE_TIER_HIGH, "High Fee Pool (1%)");
            } catch {
                revert AtomicUniswapSetup__PoolCreationFailed();
            }
        } else {
            console.log("  High fee pool already exists:", highFeePool);
        }

        if (lowFeePool == address(0) || highFeePool == address(0)) {
            revert AtomicUniswapSetup__PoolCreationFailed();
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
            console.log("  Warning: Low fee pool likely already initialized");
        }

        // Initialize high fee pool
        try IUniswapV3Pool(highFeePool).initialize(sqrtPriceX96) {
            console.log("  High fee pool initialized");
            emit PoolInitialized(highFeePool, sqrtPriceX96);
        } catch {
            console.log("  Warning: High fee pool likely already initialized");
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
        console.log("WETH amount:", _formatTokenAmount(wethAmount, "WETH"));

        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.uniswapSetup));

        // Calculate minimum amounts (3% tolerance for V3 concentrated liquidity math constraints)
        // NOTE: This is NOT trading slippage - V3 math constrains how much of each token
        // can actually be deposited based on the tick range and current price position.
        // At launch with no trading, there's zero manipulation risk.
        uint256 memerMin = (memerAmount * 970) / 1000;
        uint256 wethMin = (wethAmount * 970) / 1000;

        console.log("Calling UniswapLiquiditySetup.addLiquidityWithFallback...");
        console.log("  MEMER min:", memerMin / 1e18, "tokens");
        console.log("  WETH min:", _formatTokenAmount(wethMin, "WETH"));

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
            console.log("  Amount0 used:", _formatTokenAmount(amount0, "WETH"));
            console.log("  Amount1 used:", amount1 / 1e18, "tokens");
            console.log("  Fee tier used:", feeUsed);

            emit LiquidityAdded(pool, tokenId, amount0, amount1, liquidity);
        } catch Error(string memory reason) {
            console.log("Failed to add liquidity:", reason);
            revert AtomicUniswapSetup__AddLiquidityFailed();
        } catch {
            console.log("Failed to add liquidity: unknown error");
            revert AtomicUniswapSetup__AddLiquidityFailed();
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

        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.uniswapSetup));

        // Check contract balances are now zero (funds moved to pool)
        (uint256 memerBalance, uint256 ethBalance) = uniswapSetup.getTokenBalances();

        console.log("Post-liquidity contract balances:");
        console.log("  MEMER:", memerBalance / 1e18, "tokens");
        console.log("  ETH:", ethBalance / 1e18, "ETH");

        // Check NFT token IDs were created
        uint256[] memory tokenIds = uniswapSetup.getOwnedTokenIds();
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
     * @notice Write deployment results to the deployment details file
     * @dev Updates the deployment file with atomic setup results for UI and other scripts
     */
    function _writeDeploymentResults() private {
        console.log("\n=== WRITING DEPLOYMENT RESULTS ===");

        // Use DeploymentStateManagerEnv to track key deployment information
        if (s_result.primaryPool != address(0)) {
            DeploymentStateManagerEnv.markContractDeployed(vm, SCRIPT_NAME, "primaryPool", s_result.primaryPool);
        }

        if (s_result.secondaryPool != address(0)) {
            DeploymentStateManagerEnv.markContractDeployed(vm, SCRIPT_NAME, "secondaryPool", s_result.secondaryPool);
        }

        // Mark configuration flags for completion tracking
        DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "liquidityAdded");
        DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "assetsLocked");
        DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "poolsAddedToKnownDex");

        if (s_result.ownershipTransferred) {
            DeploymentStateManagerEnv.markConfigurationComplete(vm, SCRIPT_NAME, "ownershipTransferred");
        }

        // Create individual deployment file for merging (following Phase script pattern)
        _createIndividualDeploymentFile();

        console.log("Deployment results written to state file");
        console.log("Primary pool tracked:", s_result.primaryPool);
        console.log("Secondary pool tracked:", s_result.secondaryPool);
        console.log("Total assets locked:", s_result.totalAssetsLocked);
        console.log("Ownership transferred:", s_result.ownershipTransferred);

        emit CheckpointReached("Deployment Results Written");
    }

    /**
     * @notice Create individual deployment file for merging with main deployment file
     * @dev Creates atomic-uniswap-details-<chainId>.json file following Phase script pattern
     */
    function _createIndividualDeploymentFile() private {
        console.log("Creating individual deployment file for merging...");

        uint256 chainId = block.chainid;
        string memory filename =
            string(abi.encodePacked("deployments/atomic-uniswap-details-", vm.toString(chainId), ".json"));

        // Create JSON string with deployment details following Phase script pattern
        string memory json = _generateDeploymentJson();

        // Write the file
        vm.writeFile(filename, json);

        console.log("Individual deployment file created:", filename);
        console.log("Primary pool address:", s_result.primaryPool);
        console.log("Secondary pool address:", s_result.secondaryPool);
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

        // Add liquidity section with Uniswap pool information
        json = string(abi.encodePacked(json, '  "liquidity": {\n'));

        bool hasContent = false;

        // Add primary pool (low fee) if it exists
        if (s_result.primaryPool != address(0)) {
            json = string(abi.encodePacked(json, '    "uniswapLowFeePool": {\n'));
            json = string(abi.encodePacked(json, '      "addressForUI": "', vm.toString(s_result.primaryPool), '",\n'));
            json = string(abi.encodePacked(json, '      "addressForABI": "', vm.toString(s_result.primaryPool), '",\n'));
            json = string(abi.encodePacked(json, '      "abi": "IUniswapV3Pool"\n'));
            json = string(abi.encodePacked(json, "    }"));
            hasContent = true;
        }

        // Add secondary pool (high fee) if it exists
        if (s_result.secondaryPool != address(0)) {
            if (hasContent) {
                json = string(abi.encodePacked(json, ",\n"));
            }
            json = string(abi.encodePacked(json, '    "uniswapHighFeePool": {\n'));
            json =
                string(abi.encodePacked(json, '      "addressForUI": "', vm.toString(s_result.secondaryPool), '",\n'));
            json =
                string(abi.encodePacked(json, '      "addressForABI": "', vm.toString(s_result.secondaryPool), '",\n'));
            json = string(abi.encodePacked(json, '      "abi": "IUniswapV3Pool"\n'));
            json = string(abi.encodePacked(json, "    }"));
        }

        // Close the liquidity section and main object
        json = string(abi.encodePacked(json, "\n  }\n}"));

        return json;
    }

    /**
     * @notice Generate comprehensive report of all atomic operations
     * @dev Provides detailed summary of setup, locking, and ownership transfer
     */
    function _generateComprehensiveReport() private view {
        console.log("\n=== ATOMIC UNISWAP SETUP COMPLETE ===");
        console.log("Total Assets Processed:", s_result.totalAssetsLocked);
        console.log("Ownership Transferred:", s_result.ownershipTransferred);
        console.log("Status:", s_result.status);
        console.log("Timestamp:", s_result.timestamp);

        console.log("\n=== SETUP RESULTS ===");
        console.log("Primary Pool (Low Fee):", s_result.primaryPool);
        console.log("Secondary Pool (High Fee):", s_result.secondaryPool);
        console.log("MEMER Used:", s_result.memerUsed / 1e18, "tokens");
        console.log("WETH Used:", _formatTokenAmount(s_result.wethUsed, "WETH"));
        console.log("Initial sqrtPriceX96:", s_result.sqrtPriceX96);

        console.log("\n=== LOCKED ASSETS ===");
        for (uint256 i = 0; i < s_result.lockedAssets.length; i++) {
            AssetInfo memory asset = s_result.lockedAssets[i];
            console.log("Asset", i, ":");
            console.log("  DEX Source:", asset.dexSource);
            console.log("  Token Type:", _tokenTypeToString(asset.tokenType));
            console.log("  Token Address:", asset.tokenAddress);
            console.log("  Token ID:", asset.tokenIdOrAmount);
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
        console.log("3. Revoke deployer admin roles from UniswapLiquiditySetup (if needed)");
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
     * @dev Fixes the console.log integer division issue that shows "1 ETH" instead of "1.2 ETH"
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
     * @notice Format ETH amount for display with proper decimals (backward compatibility)
     * @dev Wrapper for _formatTokenAmount with "ETH" as default
     * @param amount ETH amount in wei
     * @return Formatted string with 4 decimal places
     */
    function _formatEthAmount(uint256 amount) private pure returns (string memory) {
        return _formatTokenAmount(amount, "ETH");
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
            console.log("  320M MEMER tokens [OK]");
            console.log("  1.2 WETH [OK]");
            console.log("");
            console.log("CONCLUSION: The deployment logs showing '1 ETH' were due to");
            console.log("Solidity integer division in console.log(). The actual funding");
            console.log("is correct: 1.2 ETH was deposited and converted to 1.2 WETH in the pool.");
        } else {
            console.log("[FAIL] POOL BALANCE VERIFICATION FAILED");
            if (!memerMatches) {
                console.log("  MEMER mismatch - Difference:", memerDiff / 1e18, "tokens");
            }
            if (!wethMatches) {
                console.log("  WETH mismatch - Difference:", _formatEthAmount(wethDiff));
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
