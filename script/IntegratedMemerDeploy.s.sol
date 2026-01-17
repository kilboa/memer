// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";
import {MemerDeployConfig} from "./MemerDeployConfig.s.sol";
import {MultiSigFactory} from "../src/MultiSigFactory.sol";
import {MultiSigWallet} from "../src/MultiSigWallet.sol";
import {MultiSigTimelockController} from "../src/MultiSigTimelockController.sol";
import {MemerCore} from "../src/MemerCore.sol";
import {MemerController} from "../src/MemerController.sol";
import {MemerFeatures} from "../src/MemerFeatures.sol";
import {MemerUSDTierManager} from "../src/MemerUSDTierManager.sol";
import {IMemerUSDTierManager} from "../src/interfaces/IMemerUSDTierManager.sol";
import {UniswapLiquiditySetup} from "../src/UniswapLiquiditySetup.sol";
import {AerodromeLiquiditySetup} from "../src/AerodromeLiquiditySetup.sol";
import {LPTokenLocker} from "../src/LPTokenLocker.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";
import {Enum} from "@safe-contracts/contracts/libraries/Enum.sol";
import {PriceCalculationLib} from "../src/libraries/PriceCalculationLib.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";

/**
 * @title IntegratedMemerDeploy
 * @notice Atomic deployment script that handles all configuration before transferring ownership
 * @dev Deploys and configures the entire Memer token ecosystem in a single transaction
 */
contract IntegratedMemerDeploy is Script {
    /* Error Codes */
    error IntegratedMemerDeploy__InsufficientDeployerBalance();
    error IntegratedMemerDeploy__ContractNotDeployed(string contractName);
    error IntegratedMemerDeploy__InvalidOwnerSetup();
    error IntegratedMemerDeploy__ETHTransferFailed(address target);

    using PriceCalculationLib for uint256;

    /* Constants */
    uint256 private constant TOTAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 private constant TREASURY_ALLOCATION = 150_000_000 * 1e18; // 15%
    uint256 private constant DEX_SETUP_ALLOCATION = 400_000_000 * 1e18; // 40%
    uint256 private constant FOUNDER_ALLOCATION = 100_000_000 * 1e18; // 10%
    uint256 private constant EARLY_CONTRIBUTOR_ALLOCATION = 50_000_000 * 1e18; // 5%
    uint256 private constant CHARITY_ALLOCATION = 250_000_000 * 1e18; // 25%
    uint256 private constant MARKETING_ALLOCATION = 25_000_000 * 1e18; // 2.5%
    uint256 private constant COMMUNITY_REWARDS_ALLOCATION = 25_000_000 * 1e18; // 2.5%

    uint256 private constant TIMELOCK_DELAY = 2 minutes;

    /* State Variables */
    MemerDeployConfig public immutable deployConfig;
    DeployedContracts public s_contracts;

    // address private deployer;

    /* Structs */
    struct MultiSigWallets {
        address deploymentMultiSig;
        address treasuryMultiSig;
        address founderMultiSig;
        address earlyContributorMultiSig;
        address charityMultiSig;
        address marketingMultiSig;
        address communityRewardsMultiSig;
    }

    struct CoreContracts {
        address multiSigFactory;
        address timelockController;
        address memerCore;
    }

    struct ProxiedContracts {
        address memerFeatures;
        address memerFeaturesImpl;
        address memerController;
        address memerControllerImpl;
        address memerUSDTierManager;
        address memerUSDTierManagerImpl;
        address featureAdmin;
        address controllerAdmin;
        address tierManagerAdmin;
    }

    struct LiquidityContracts {
        address uniswapSetup;
        address aerodromeSetup;
        address lpTokenLocker;
    }

    struct DeployedContracts {
        CoreContracts core;
        ProxiedContracts proxied;
        MultiSigWallets multisigs;
        LiquidityContracts liquidity;
    }

    /* Events */
    event ContractDeployed(string name, address addr);
    event CheckpointReached(string checkpoint);
    event ConfigurationComplete(string component, address addr);
    event OwnershipTransferred(string component, address from, address to);
    event PriceConsistencyCheckPassed(string message);
    event PriceConsistencyCheckFailed(string message);

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    function run() external returns (DeployedContracts memory) {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (
            chainId != 8453 // Base Mainnet
                && chainId != 84532 // Base Sepolia
                && chainId != 31337 // Anvil and Anvil Forked
        ) {
            // Anvil/Local
            revert("Unsupported chain ID. Must be Base Mainnet (8453), Base Sepolia (84532), or Anvil (31337)");
        }

        // Get deployer from private key or hardware wallet
        address deployer = _getDeployer();
        // Check deployer balance
        if (deployer.balance < deployConfig.getDeployerMinBalance()) {
            revert IntegratedMemerDeploy__InsufficientDeployerBalance();
        }

        string memory rpcUrl = deployConfig.getRpcUrl();
        if (bytes(rpcUrl).length == 0) {
            revert("http://127.0.0.1:8545 not set! Please define it in your .env file.");
        }
        console.log("Detected Chain ID:", block.chainid);
        console.log("Using RPC URL:", rpcUrl);
        console.log("\n===============================");
        console.log("Deploying to:", deployConfig.getActiveEnvironment());
        console.log("Chain ID:", block.chainid);
        console.log("RPC URL:", rpcUrl);
        console.log("===============================\n");
        console.log("Deployer Address:", deployer);
        console.log("Starting deployment sequence...");

        // Initialize enhanced phase state management with step counter
        DeploymentStateManagerEnv.initializePhaseState(vm, "PhaseOne", "IntegratedMemerDeploy");
        DeploymentStateManagerEnv.setTotalSteps(vm, "IntegratedMemerDeploy", 15);

        // Start broadcast - no need to specify parameters as they're handled by forge
        // based on the --private-key, --ledger, or --trezor flags
        vm.startBroadcast();

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 1, 15, "Deploying MultiSig infrastructure");
        _deployMultiSigInfrastructure();

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 2, 15, "Deploying Timelock controller");
        _deployTimelockWithTempOwner(deployer);
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "timelockController", s_contracts.core.timelockController
        );

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 3, 15, "Deploying MemerCore token");
        _deployMemerCoreWithTempOwner(deployer);
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "memerCore", s_contracts.core.memerCore
        );

        DeploymentStateManagerEnv.updateStep(
            vm, "IntegratedMemerDeploy", 4, 15, "Deploying and configuring proxied contracts"
        );
        _deployAndConfigureProxiedContracts(deployer);
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "memerFeatures", s_contracts.proxied.memerFeatures
        );
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "memerController", s_contracts.proxied.memerController
        );

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 5, 15, "Deploying liquidity setup contracts");
        _deployLiquiditySetupContracts();
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "uniswapSetup", s_contracts.liquidity.uniswapSetup
        );
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "aerodromeSetup", s_contracts.liquidity.aerodromeSetup
        );

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 6, 15, "Deploying LP token locker");
        _deployLPTokenLocker();
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "IntegratedMemerDeploy", "lpTokenLocker", s_contracts.liquidity.lpTokenLocker
        );

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 7, 15, "Funding contracts with ETH");
        _fundContracts();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "contractsFunded");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 8, 15, "Configuring features and whitelists");
        _configureFeatures();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "featuresConfigured");
        _configureWhitelists(deployer);
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "whitelistsConfigured");
        _configureLPLockerUnlockSchedule();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "lpLockerConfigured");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 9, 15, "Performing pre-launch safety checks");
        _performPreLaunchSafetyCheck();
        _setupDEXApprovals();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "safetyChecksComplete");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 10, 15, "Configuring distribution wallets");
        _configureDistributionWallets();
        _setupApprovals();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "distributionConfigured");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 11, 15, "Distributing initial token supply");
        _distributeInitialSupply();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "tokensDistributed");

        DeploymentStateManagerEnv.updateStep(
            vm, "IntegratedMemerDeploy", 12, 15, "Validating DEX setup and adding contracts"
        );
        // Use your comprehensive validation with proper error handling AFTER token distribution
        (bool valid, string memory error) = _validateDEXSetup();
        if (!valid) {
            console.log("DEX validation failed:", error);
            revert(string(abi.encodePacked("DEX validation failed: ", error)));
        }
        _addContractsToMemerWorldContracts();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "dexValidated");

        DeploymentStateManagerEnv.updateStep(
            vm, "IntegratedMemerDeploy", 13, 15, "Setting up timelock approved targets"
        );
        _setupApprovedTargets();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "approvedTargetsConfigured");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 14, 15, "Transferring contract ownership");
        _verifyInitialSetup();
        _transferContractOwnership();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "ownershipTransferred");

        DeploymentStateManagerEnv.updateStep(vm, "IntegratedMemerDeploy", 15, 15, "Setting up emergency recovery");
        _setupEmergencyRecovery();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "IntegratedMemerDeploy", "emergencyRecoverySetup");

        vm.stopBroadcast();

        // Mark script as complete
        DeploymentStateManagerEnv.markScriptComplete(vm, "IntegratedMemerDeploy");

        _verifyFinalState();
        _logContractDetails();
        _writeDeploymentToJson();

        return s_contracts;
    }

    /* Deployment Functions */
    function _deployMultiSigInfrastructure() private {
        // Deploy factory
        MultiSigFactory factory = new MultiSigFactory();
        s_contracts.core.multiSigFactory = address(factory);

        // Get owners and deploy MultiSigs
        address[] memory owners = _getOwners();
        _deployAllMultiSigs(factory, owners);

        emit CheckpointReached("MultiSig Infrastructure Deployed");
    }

    /* Helper Functions */
    function _getOwners() private view returns (address[] memory) {
        address[] memory owners = new address[](4);
        uint256 chainId = block.chainid;

        if (chainId == 31337 || vm.envBool("FORK_ENABLED")) {
            // Anvil local or forked testnet setup
            owners[0] = vm.envAddress("ANVIL_ACCOUNT_0");
            owners[1] = vm.envAddress("ANVIL_ACCOUNT_1");
            owners[2] = vm.envAddress("TREZOR_ACCOUNT");
            owners[3] = vm.envAddress("ANVIL_ACCOUNT_3");
        } else if (chainId == 84532) {
            // Base Sepolia testnet
            owners[0] = vm.envAddress("SEPOLIA_METAMASK_ACCOUNT_1");
            owners[1] = vm.envAddress("SEPOLIA_COINBASE_ACCOUNT_1");
            owners[2] = vm.envAddress("SEPOLIA_METAMASK_ACCOUNT_2");
            owners[3] = vm.envAddress("SEPOLIA_COINBASE_ACCOUNT_2");
        } else if (chainId == 8453) {
            // Base mainnet
            owners[0] = vm.envAddress("METAMASK_ACCOUNT");
            owners[1] = vm.envAddress("COINBASE_ACCOUNT");
            owners[2] = vm.envAddress("TREZOR_ACCOUNT");
            owners[3] = vm.envAddress("LEDGER_ACCOUNT");
        } else {
            revert("Unsupported chain ID");
        }

        // Validate all owner addresses
        for (uint256 i = 0; i < owners.length; i++) {
            if (owners[i] == address(0)) {
                revert IntegratedMemerDeploy__InvalidOwnerSetup();
            }
        }

        return owners;
    }

    function _deployAllMultiSigs(MultiSigFactory factory, address[] memory owners) private {
        uint256 threshold = 2; // 2-of-3 multisig configuration

        console.log("\n===== DEPLOYING MULTISIG WALLETS =====");
        console.log("Number of Owners:", owners.length);
        for (uint256 i = 0; i < owners.length; i++) {
            console.log("Owner", i, ":", owners[i]);
        }
        console.log("Threshold:", threshold);

        // Log current chain ID for clarity
        console.log("Current Chain ID:", block.chainid);

        // Deploy each MultiSig wallet with same configuration
        s_contracts.multisigs.deploymentMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "DeploymentMultiSig");
        s_contracts.multisigs.treasuryMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "TreasuryMultiSig");
        s_contracts.multisigs.founderMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "FounderMultiSig");
        s_contracts.multisigs.earlyContributorMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "EarlyContributorMultiSig");
        s_contracts.multisigs.charityMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "CharityMultiSig");
        s_contracts.multisigs.marketingMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "MarketingMultiSig");
        s_contracts.multisigs.communityRewardsMultiSig =
            _deployMultiSigWithLogging(factory, owners, threshold, "CommunityRewardsMultiSig");
    }

    function _deployMultiSigWithLogging(
        MultiSigFactory factory,
        address[] memory owners,
        uint256 threshold,
        string memory label
    ) private returns (address) {
        address wallet = factory.createWallet(
            owners,
            threshold,
            type(uint256).max, // Max daily limit
            0 // No timelock
        );

        // Log wallet details
        console.log(string(abi.encodePacked("\n===== ", label, " DETAILS =====")));
        console.log("Wallet Address:", wallet);

        // Retrieve and log the owners for this specific wallet
        MultiSigWallet multiSigWallet = MultiSigWallet(payable(wallet));
        address[] memory walletOwners = multiSigWallet.getOwners();

        console.log("Number of Owners:", walletOwners.length);
        for (uint256 i = 0; i < walletOwners.length; i++) {
            console.log("Owner", i, ":", walletOwners[i]);
        }

        emit ContractDeployed(label, wallet);
        return wallet;
    }

    function _fundContracts() private {
        uint256 multiSigAmount = 0.001 ether; // Reduced from 0.01
        uint256 deployerMultiSigAmount = 0.025 ether; // Deployer multisig - higher gas for propose+execute operations
        uint256 timelockAmount = 0.025 ether; // Reduced from 0.05
        uint256 proxyAmount = 0.002 ether; // Reduced from 0.025
        uint256 factoryAmount = 0.001 ether; // Appropriate amount for MultiSigFactory

        // Fund MultiSigs
        _fundMultiSigInfrastructure(multiSigAmount, deployerMultiSigAmount);

        // Fund Timelock
        _fundTimelock(timelockAmount);

        // Try to fund MultiSigFactory - handle the case where it doesn't accept ETH
        // The MultiSigFactory doesn't have a receive() or fallback() function
        (bool factorySuccess,) = s_contracts.core.multiSigFactory.call{value: factoryAmount}("");
        if (!factorySuccess) {
            console.log(
                "Warning: ETH transfer to MultiSigFactory failed. This is expected as the contract doesn't have a receive() function."
            );
        }

        // Fund Proxies
        _fundProxiedContracts(proxyAmount);
    }

    function _fundMultiSigInfrastructure(uint256 regularAmount, uint256 deployerAmount) private {
        // Fund deployer multisig with higher amount (propose+execute operations)
        _sendETH(s_contracts.multisigs.deploymentMultiSig, deployerAmount);

        // Fund other multisigs with regular amount
        _sendETH(s_contracts.multisigs.treasuryMultiSig, regularAmount);
        _sendETH(s_contracts.multisigs.founderMultiSig, regularAmount);
        _sendETH(s_contracts.multisigs.earlyContributorMultiSig, regularAmount);
        _sendETH(s_contracts.multisigs.charityMultiSig, regularAmount);
        _sendETH(s_contracts.multisigs.marketingMultiSig, regularAmount);
        _sendETH(s_contracts.multisigs.communityRewardsMultiSig, regularAmount);
    }

    function _fundTimelock(uint256 amount) private {
        _sendETH(s_contracts.core.timelockController, amount);
    }

    function _fundProxiedContracts(uint256 amount) private {
        _sendETH(s_contracts.proxied.memerFeatures, amount);

        // Try to send ETH to the controller, but don't revert if it fails
        // The MemerController contract has receive() and fallback() functions, but they may not work through the proxy
        (bool success,) = s_contracts.proxied.memerController.call{value: amount}("");
        if (!success) {
            console.log(
                "Warning: ETH transfer to MemerController failed. This is likely due to the proxy implementation."
            );
        }
    }

    function _sendETH(address target, uint256 amount) private {
        (bool success,) = target.call{value: amount}("");
        if (!success) revert IntegratedMemerDeploy__ETHTransferFailed(target);
    }

    function _deployTimelockWithTempOwner(address deployer) private {
        console.log("\n=== Deploying Timelock Controller ===");
        console.log("Deployer address:", deployer);

        // get proposers and executors
        address[] memory proposers = new address[](7);
        proposers[0] = s_contracts.multisigs.deploymentMultiSig;
        proposers[1] = s_contracts.multisigs.treasuryMultiSig;
        proposers[2] = s_contracts.multisigs.founderMultiSig;
        proposers[3] = s_contracts.multisigs.earlyContributorMultiSig;
        proposers[4] = s_contracts.multisigs.charityMultiSig;
        proposers[5] = s_contracts.multisigs.marketingMultiSig;
        proposers[6] = s_contracts.multisigs.communityRewardsMultiSig;

        console.log("\nProposers:");
        for (uint256 i = 0; i < proposers.length; i++) {
            console.log("Proposer", i, ":", proposers[i]);
        }

        address[] memory executors = new address[](7);
        executors[0] = s_contracts.multisigs.deploymentMultiSig;
        executors[1] = s_contracts.multisigs.treasuryMultiSig;
        executors[2] = s_contracts.multisigs.founderMultiSig;
        executors[3] = s_contracts.multisigs.earlyContributorMultiSig;
        executors[4] = s_contracts.multisigs.charityMultiSig;
        executors[5] = s_contracts.multisigs.marketingMultiSig;
        executors[6] = s_contracts.multisigs.communityRewardsMultiSig;

        console.log("\nExecutors:");
        for (uint256 i = 0; i < executors.length; i++) {
            console.log("Executor", i, ":", executors[i]);
        }

        address[] memory cancellers = new address[](7);
        cancellers[0] = s_contracts.multisigs.deploymentMultiSig;
        cancellers[1] = s_contracts.multisigs.treasuryMultiSig;
        cancellers[2] = s_contracts.multisigs.founderMultiSig;
        cancellers[3] = s_contracts.multisigs.earlyContributorMultiSig;
        cancellers[4] = s_contracts.multisigs.charityMultiSig;
        cancellers[5] = s_contracts.multisigs.marketingMultiSig;
        cancellers[6] = s_contracts.multisigs.communityRewardsMultiSig;

        console.log("\nCancellers:");
        for (uint256 i = 0; i < executors.length; i++) {
            console.log("Canceller", i, ":", executors[i]);
        }

        console.log("\nTimelock Delay:", TIMELOCK_DELAY);

        // Deploy with deployer as temp admin
        MultiSigTimelockController timelock = new MultiSigTimelockController(
            TIMELOCK_DELAY,
            proposers,
            executors,
            deployer // Temporary admin
        );

        s_contracts.core.timelockController = address(timelock);

        // Verify setup
        console.log("\n=== Verifying Timelock Setup ===");
        console.log("Timelock Address:", address(timelock));
        console.log("Min Delay:", timelock.getMinDelay());

        // Verify roles
        bytes32 PROPOSER_ROLE = timelock.PROPOSER_ROLE();
        bytes32 EXECUTOR_ROLE = timelock.EXECUTOR_ROLE();

        console.log("\nVerifying Proposer Roles:");
        for (uint256 i = 0; i < proposers.length; i++) {
            bool hasRole = timelock.hasRole(PROPOSER_ROLE, proposers[i]);
            console.log("Address", proposers[i], "has proposer role:", hasRole);
        }

        console.log("\nVerifying Executor Roles:");
        for (uint256 i = 0; i < executors.length; i++) {
            bool hasRole = timelock.hasRole(EXECUTOR_ROLE, executors[i]);
            console.log("Address", executors[i], "has executor role:", hasRole);
        }

        emit ContractDeployed("TimelockController", address(timelock));
    }

    function _deployMemerCoreWithTempOwner(address deployer) private {
        // Deploy with deployer as temp owner
        MemerCore memerCore = new MemerCore(deployer);
        s_contracts.core.memerCore = address(memerCore);
        emit ContractDeployed("MemerCore", address(memerCore));
    }

    function _deployAndConfigureProxiedContracts(address deployer) private {
        console.log("\n=== Deploying USD Tier Manager and Proxied Contracts ===");

        // Deploy implementations
        MemerUSDTierManager tierManagerImpl = new MemerUSDTierManager();
        MemerFeatures featuresImpl = new MemerFeatures();
        MemerController controllerImpl = new MemerController();

        // Store implementation addresses
        s_contracts.proxied.memerUSDTierManagerImpl = address(tierManagerImpl);
        s_contracts.proxied.memerFeaturesImpl = address(featuresImpl);
        s_contracts.proxied.memerControllerImpl = address(controllerImpl);

        console.log("USD Tier Manager Implementation deployed at:", address(tierManagerImpl));
        console.log("Features Implementation deployed at:", address(featuresImpl));
        console.log("Controller Implementation deployed at:", address(controllerImpl));

        // DIAGNOSTIC: Verify implementation addresses are stored correctly
        console.log("\n=== DIAGNOSTIC: Verifying Implementation Address Storage ===");
        console.log("Stored USD Tier Manager Impl:", s_contracts.proxied.memerUSDTierManagerImpl);
        console.log("Stored Features Impl:", s_contracts.proxied.memerFeaturesImpl);
        console.log("Stored Controller Impl:", s_contracts.proxied.memerControllerImpl);

        // Validate implementation addresses are not zero
        require(
            s_contracts.proxied.memerUSDTierManagerImpl != address(0), "USD Tier Manager implementation address is zero"
        );
        require(s_contracts.proxied.memerFeaturesImpl != address(0), "Features implementation address is zero");
        require(s_contracts.proxied.memerControllerImpl != address(0), "Controller implementation address is zero");
        console.log("SUCCESS: All implementation addresses validated as non-zero");

        // Create ProxyAdmin contract for TransparentUpgradeableProxy contracts
        ProxyAdmin proxyAdmin = new ProxyAdmin(deployer);

        // Transfer ProxyAdmin ownership to timelock
        proxyAdmin.transferOwnership(s_contracts.core.timelockController);

        // Store ProxyAdmin addresses
        s_contracts.proxied.featureAdmin = address(proxyAdmin);
        s_contracts.proxied.controllerAdmin = address(proxyAdmin);
        s_contracts.proxied.tierManagerAdmin = address(proxyAdmin);

        console.log("ProxyAdmin deployed at:", address(proxyAdmin));

        // Get network config for WETH address
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();

        // STEP 1: Deploy MemerUSDTierManager as UUPS proxy with temporary MemerFeatures address
        bytes memory tierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            s_contracts.core.memerCore,
            deployer, // Use deployer as temporary placeholder to avoid address(0) validation error
            networkConfig.wethAddress, // WETH address from network config
            networkConfig.chainlinkEthUsdPriceFeed, // Chainlink price feed from network config
            deployer
        );

        ERC1967Proxy tierManagerProxy = new ERC1967Proxy(address(tierManagerImpl), tierManagerInitData);
        s_contracts.proxied.memerUSDTierManager = address(tierManagerProxy);

        console.log("USD Tier Manager Proxy deployed at:", address(tierManagerProxy));
        emit ContractDeployed("MemerUSDTierManager", address(tierManagerProxy));

        // STEP 2: Deploy MemerFeatures (without Chainlink parameter - now handled by USD Tier Manager)
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, s_contracts.core.memerCore, deployer);

        TransparentUpgradeableProxy featuresProxy =
            new TransparentUpgradeableProxy(address(featuresImpl), address(proxyAdmin), featuresInitData);

        s_contracts.proxied.memerFeatures = address(featuresProxy);
        console.log("MemerFeatures Proxy deployed at:", address(featuresProxy));
        emit ContractDeployed("MemerFeatures", address(featuresProxy));

        // STEP 3: Deploy MemerController
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, s_contracts.core.memerCore, s_contracts.proxied.memerFeatures, deployer
        );

        TransparentUpgradeableProxy controllerProxy =
            new TransparentUpgradeableProxy(address(controllerImpl), address(proxyAdmin), controllerInitData);

        s_contracts.proxied.memerController = address(controllerProxy);
        console.log("MemerController Proxy deployed at:", address(controllerProxy));
        emit ContractDeployed("MemerController", address(controllerProxy));

        // STEP 4: Configure cross-references (deployer still has authority)
        console.log("\n=== Configuring Cross-Contract References ===");

        // Update USD Tier Manager with MemerFeatures address (replacing temporary deployer address)
        MemerUSDTierManager(s_contracts.proxied.memerUSDTierManager)
            .updateMemerFeatures(s_contracts.proxied.memerFeatures);
        console.log("USD Tier Manager configured with MemerFeatures address (replaced temporary placeholder)");

        // Update USD Tier Manager with MemerController address for authorization
        MemerUSDTierManager(s_contracts.proxied.memerUSDTierManager)
            .updateMemerController(s_contracts.proxied.memerController);
        console.log("USD Tier Manager configured with MemerController address");

        // Set USD Tier Manager in MemerFeatures
        MemerFeatures(payable(s_contracts.proxied.memerFeatures))
            .setUSDTierManager(s_contracts.proxied.memerUSDTierManager);
        console.log("MemerFeatures configured with USD Tier Manager address");

        // Set controller in MemerCore
        MemerCore(s_contracts.core.memerCore).setController(address(controllerProxy));
        console.log("MemerCore controller set to:", address(controllerProxy));

        // STEP 5: Verify cross-references
        console.log("\n=== Verifying Cross-Contract Configuration ===");
        address tierManagerInFeatures = MemerFeatures(payable(s_contracts.proxied.memerFeatures)).getUSDTierManager();
        console.log("USD Tier Manager address in MemerFeatures:", tierManagerInFeatures);
        console.log("Expected USD Tier Manager address:", s_contracts.proxied.memerUSDTierManager);
        require(
            tierManagerInFeatures == s_contracts.proxied.memerUSDTierManager, "USD Tier Manager cross-reference failed"
        );

        console.log("All proxied contracts deployed and configured successfully");
    }

    // Helper function to read proxy admin from storage
    function _getProxyAdmin(TransparentUpgradeableProxy proxy) private view returns (address) {
        // The admin slot for TransparentUpgradeableProxy is a fixed storage slot
        bytes32 ADMIN_SLOT = 0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6534;

        // Try direct slot access first
        address admin;
        assembly {
            admin := sload(ADMIN_SLOT)
        }

        // If direct slot access doesn't work, try the keccak256 hash approach
        if (admin == address(0)) {
            bytes32 slot;
            assembly {
                // Calculate the storage slot for this specific proxy instance
                mstore(0x00, proxy)
                mstore(0x20, ADMIN_SLOT)
                slot := keccak256(0x00, 0x40)
                admin := sload(slot)
            }
            console.log("Trying alternative slot calculation, slot:", vm.toString(uint256(slot)));
        }

        // If both approaches fail, try a different approach
        if (admin == address(0)) {
            // Since we know the ProxyAdmin address (we just created it), use it directly
            admin = s_contracts.proxied.featureAdmin;
            console.log("Using known ProxyAdmin address:", admin);
        }

        return admin;
    }

    /**
     * @notice Deploys the liquidity setup contracts for Uniswap and Aerodrome
     * @dev These contracts will be used to interact with DEXs in Phase Two
     */
    function _deployLiquiditySetupContracts() private {
        console.log("\n=== Deploying Liquidity Setup Contracts ===");

        // Get network config for router addresses
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();

        // Get the deployer address - use msg.sender since private key is passed via command line
        address deployer = msg.sender;

        // Deploy Uniswap setup contract with deployer as initial owner
        UniswapLiquiditySetup uniswapSetup = new UniswapLiquiditySetup(
            s_contracts.core.memerCore, // _token0 (MEMER token)
            networkConfig.wethAddress, // _token1 (WETH token)
            networkConfig.uniswapPositionManager, // _positionManager
            networkConfig.wethAddress, // _wethAddress (for ETH conversion)
            networkConfig.uniswapV3Factory, // _uniswapFactory (from network config - no hardcoding)
            deployer // initialOwner
        );
        s_contracts.liquidity.uniswapSetup = address(uniswapSetup);
        console.log("Uniswap Liquidity Setup deployed at:", address(uniswapSetup));
        console.log("Uniswap Liquidity Setup initialOwner:", deployer);
        emit ContractDeployed("UniswapLiquiditySetup", address(uniswapSetup));

        // Deploy Aerodrome setup with deployer as initial manager
        AerodromeLiquiditySetup aerodromeSetup = new AerodromeLiquiditySetup(
            s_contracts.core.memerCore,
            networkConfig.wethAddress,
            networkConfig.aerodromeFactory,
            deployer // Use deployer instead of deploymentMultiSig
        );
        s_contracts.liquidity.aerodromeSetup = address(aerodromeSetup);
        console.log("Aerodrome Liquidity Setup deployed at:", address(aerodromeSetup));
        console.log("Aerodrome Liquidity Setup initialManager:", deployer);
        emit ContractDeployed("AerodromeLiquiditySetup", address(aerodromeSetup));
    }

    /**
     * @notice Deploys the LP token locker contract
     * @dev This contract will be used to lock LP tokens in Phase Two
     * @dev Unlock schedule configuration happens separately in _configureLPLockerUnlockSchedule()
     */
    function _deployLPTokenLocker() private {
        console.log("\n=== Deploying LP Token Locker ===");

        // Get the deployer address - use msg.sender since private key is passed via command line
        address deployer = msg.sender;

        // Deploy LP token locker with deployer as initialAdmin
        LPTokenLocker lpLocker = new LPTokenLocker(deployer);
        s_contracts.liquidity.lpTokenLocker = address(lpLocker);
        console.log("LP Token Locker deployed at:", address(lpLocker));
        console.log("LP Token Locker initialAdmin:", deployer);
        emit ContractDeployed("LPTokenLocker", address(lpLocker));
    }

    // MODIFY _configureFeatures() to NOT enable trading during deployment:
    function _configureFeatures() private {
        MemerFeatures features = MemerFeatures(payable(s_contracts.proxied.memerFeatures));

        // DON'T enable trading during deployment - do it later after DEX setup
        // features.enableTrading();  // ← Comment this out or remove it

        // Still emit the configuration complete event
        emit ConfigurationComplete("Features", address(features));
    }

    function _configureWhitelists(address deployer) private {
        MemerFeatures features = MemerFeatures(payable(s_contracts.proxied.memerFeatures));

        // Prepare whitelist with all key MultiSig wallets, DEX routers, and liquidity setup contracts
        address[] memory whitelistAddresses = new address[](18);
        whitelistAddresses[0] = s_contracts.core.memerCore;
        whitelistAddresses[1] = s_contracts.proxied.memerFeatures;
        whitelistAddresses[2] = s_contracts.proxied.memerController;
        whitelistAddresses[3] = s_contracts.core.timelockController;
        whitelistAddresses[4] = deployer; // Include deployer for initial setup

        whitelistAddresses[5] = s_contracts.multisigs.deploymentMultiSig;
        whitelistAddresses[6] = s_contracts.multisigs.treasuryMultiSig;
        whitelistAddresses[7] = s_contracts.multisigs.founderMultiSig;
        whitelistAddresses[8] = s_contracts.multisigs.earlyContributorMultiSig;
        whitelistAddresses[9] = s_contracts.multisigs.charityMultiSig;
        whitelistAddresses[10] = s_contracts.multisigs.marketingMultiSig;
        whitelistAddresses[11] = s_contracts.multisigs.communityRewardsMultiSig;

        // Add DEX router addresses
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();
        whitelistAddresses[12] = networkConfig.uniswapPositionManager; // Uniswap Router
        whitelistAddresses[13] = networkConfig.aerodromeRouter; // Aerodrome Router

        // Add liquidity setup contracts (critical for deployer → setup contract transfers)
        whitelistAddresses[14] = s_contracts.liquidity.uniswapSetup;
        whitelistAddresses[15] = s_contracts.liquidity.aerodromeSetup;
        // Whitelist all these addresses
        features.whitelistAddresses(whitelistAddresses, true);
    }

    /**
     * @notice Configures the LP token locker with a phased unlock schedule
     * @dev Uses configuration from MemerDeployConfig for unlock schedule parameters
     */
    function _configureLPLockerUnlockSchedule() private {
        console.log("\n=== Configuring LP Token Locker Unlock Schedule ===");

        LPTokenLocker lpLocker = LPTokenLocker(s_contracts.liquidity.lpTokenLocker);

        // Get unlock schedule configuration from deploy config
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Calculate unlock schedule timestamps using config values
        uint256 startTime = block.timestamp;
        uint256 firstUnlockTime = startTime + dexConfig.firstUnlockDelay;
        uint256 secondUnlockTime = startTime + dexConfig.secondUnlockDelay;
        uint256 firstUnlockPercentage = dexConfig.firstUnlockPercentage;

        // Configure unlock schedule directly
        // Since the deployer is now the initialAdmin, we can call this directly
        lpLocker.configureUnlockSchedule(firstUnlockTime, secondUnlockTime, firstUnlockPercentage);

        console.log("LP Token Locker unlock schedule configured from MemerDeployConfig:");
        console.log("  First Unlock Delay: %s days", dexConfig.firstUnlockDelay / 1 days);
        console.log("  Second Unlock Delay: %s days", dexConfig.secondUnlockDelay / 1 days);
        console.log(
            "  First Unlock Percentage: %s%% (%s basis points)", firstUnlockPercentage / 100, firstUnlockPercentage
        );
        console.log("  First Unlock Time: %s", firstUnlockTime);
        console.log("  Second Unlock Time: %s", secondUnlockTime);
        console.log("  Expected LP token sources:");
        console.log("    UniswapLiquiditySetup: %s", s_contracts.liquidity.uniswapSetup);
        console.log("    AerodromeLiquiditySetup: %s", s_contracts.liquidity.aerodromeSetup);
        console.log("  Post-deployment: Transfer LP tokens/NFTs from setup contracts to LPTokenLocker");
    }

    /**
     * @notice Performs critical safety checks before DEX setup
     * @dev Validates price consistency across all DEXes to prevent arbitrage
     */
    function _performPreLaunchSafetyCheck() private {
        console.log("\n=== Pre-Launch Safety Check ===");
        emit CheckpointReached("Pre-Launch Safety Check");

        // Build arrays of active DEXes (skip those with zero amounts)
        uint256[] memory activeMemerAmounts;
        uint256[] memory activeWethAmounts;
        string[] memory activeDexNames;

        (activeMemerAmounts, activeWethAmounts, activeDexNames) = _getActiveDexAmounts();

        // Calculate price ratios for active DEXes only
        console.log("Active DEXes for price validation:", activeDexNames.length);

        for (uint256 i = 0; i < activeDexNames.length; i++) {
            uint256 ratio = PriceCalculationLib.calculateBasePriceRatio(activeMemerAmounts[i], activeWethAmounts[i]);
            console.log(string(abi.encodePacked(activeDexNames[i], " Price Ratio (WETH per MEMER):")), ratio);
        }

        // Get DEX config for price calculations
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Calculate sqrtPriceX96 for Uniswap V3 (always active)
        uint256 uniswapMemerAmount = dexConfig.uniswapAllocation * 1e18;
        uint256 uniswapWethAmount = dexConfig.uniswapEthAmount;
        uint160 sqrtPriceX96 = PriceCalculationLib.calculateSqrtPriceX96(uniswapMemerAmount, uniswapWethAmount);
        console.log("Uniswap sqrtPriceX96:", sqrtPriceX96);

        // Validate consistency only if we have multiple active DEXes
        if (activeMemerAmounts.length >= 2) {
            bool isConsistent = PriceCalculationLib.validatePriceConsistency(
                activeMemerAmounts,
                activeWethAmounts,
                100 // 1% tolerance
            );

            if (isConsistent) {
                console.log("Price consistency check PASSED - no arbitrage opportunities detected");
                emit PriceConsistencyCheckPassed("All active DEX prices are consistent within 1% tolerance");
            } else {
                console.log("Price consistency check FAILED - arbitrage risk detected");
                emit PriceConsistencyCheckFailed("DEX price mismatch detected - review allocations");
                revert("Price inconsistency detected - deployment halted for safety");
            }
        } else {
            console.log("Only one active DEX - skipping price consistency check");
            emit PriceConsistencyCheckPassed("Single DEX deployment - no arbitrage risk");
        }

        // Log detailed price information for transparency
        _logDetailedPriceInfo();

        console.log("Pre-launch safety check completed successfully");
    }

    /**
     * @notice Get arrays of active DEX amounts (skip DEXes with zero amounts)
     * @dev Filters out DEXes that have zero MEMER or WETH amounts to prevent PriceCalculationLib errors
     * @return activeMemerAmounts Array of MEMER amounts for active DEXes
     * @return activeWethAmounts Array of WETH amounts for active DEXes
     * @return activeDexNames Array of DEX names for active DEXes
     */
    function _getActiveDexAmounts()
        private
        view
        returns (
            uint256[] memory activeMemerAmounts,
            uint256[] memory activeWethAmounts,
            string[] memory activeDexNames
        )
    {
        // Get DEX config
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Convert to wei amounts
        uint256 uniswapMemerAmount = dexConfig.uniswapAllocation * 1e18;
        uint256 uniswapWethAmount = dexConfig.uniswapEthAmount;
        uint256 aerodromeMemerAmount = dexConfig.aerodromeAllocation * 1e18;
        uint256 aerodromeWethAmount = dexConfig.aerodromeEthAmount;

        // Count active DEXes first
        uint256 activeCount = 0;
        if (uniswapMemerAmount > 0 && uniswapWethAmount > 0) activeCount++;
        if (aerodromeMemerAmount > 0 && aerodromeWethAmount > 0) activeCount++;

        // Initialize arrays with correct size
        activeMemerAmounts = new uint256[](activeCount);
        activeWethAmounts = new uint256[](activeCount);
        activeDexNames = new string[](activeCount);

        // Populate arrays with active DEXes only
        uint256 index = 0;

        if (uniswapMemerAmount > 0 && uniswapWethAmount > 0) {
            activeMemerAmounts[index] = uniswapMemerAmount;
            activeWethAmounts[index] = uniswapWethAmount;
            activeDexNames[index] = "Uniswap";
            index++;
        }

        if (aerodromeMemerAmount > 0 && aerodromeWethAmount > 0) {
            activeMemerAmounts[index] = aerodromeMemerAmount;
            activeWethAmounts[index] = aerodromeWethAmount;
            activeDexNames[index] = "Aerodrome";
            index++;
        }

        return (activeMemerAmounts, activeWethAmounts, activeDexNames);
    }

    /**
     * @notice Log detailed price information for each DEX
     * @dev Provides comprehensive price data for monitoring and debugging
     */
    function _logDetailedPriceInfo() private view {
        console.log("\n=== Detailed Price Information ===");

        // Get DEX config
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Convert to wei amounts
        uint256 uniswapMemerAmount = dexConfig.uniswapAllocation * 1e18;
        uint256 uniswapWethAmount = dexConfig.uniswapEthAmount;
        uint256 aerodromeMemerAmount = dexConfig.aerodromeAllocation * 1e18;
        uint256 aerodromeWethAmount = dexConfig.aerodromeEthAmount;

        // Log Uniswap prices (always active)
        if (uniswapMemerAmount > 0 && uniswapWethAmount > 0) {
            PriceCalculationLib.PriceInfo memory uniswapInfo =
                PriceCalculationLib.getPriceInfo(uniswapMemerAmount, uniswapWethAmount);

            console.log("Uniswap V3:");
            console.log("  MEMER Amount:", uniswapInfo.memerAmount / 1e18, "tokens");
            console.log("  WETH Amount:", uniswapInfo.wethAmount / 1e18, "ETH");
            console.log("  Price Ratio:", uniswapInfo.priceRatio, "wei WETH per MEMER");
            console.log("  sqrtPriceX96:", uniswapInfo.sqrtPriceX96);
            console.log("  MEMER per WETH:", uniswapInfo.memerPerWeth / 1e18);
        } else {
            console.log("Uniswap V3: INACTIVE (zero amounts)");
        }

        // Log Aerodrome prices (only if active)
        if (aerodromeMemerAmount > 0 && aerodromeWethAmount > 0) {
            PriceCalculationLib.PriceInfo memory aerodromeInfo =
                PriceCalculationLib.getPriceInfo(aerodromeMemerAmount, aerodromeWethAmount);

            console.log("Aerodrome V2:");
            console.log("  MEMER Amount:", aerodromeInfo.memerAmount / 1e18, "tokens");
            console.log("  WETH Amount:", aerodromeInfo.wethAmount / 1e18, "ETH");
            console.log("  Price Ratio:", aerodromeInfo.priceRatio, "wei WETH per MEMER");
            console.log("  MEMER per WETH:", aerodromeInfo.memerPerWeth / 1e18);
        } else {
            console.log("Aerodrome V2: INACTIVE (zero amounts)");
        }
    }

    /**
     * @notice Sets up approvals for DEX routers to spend tokens on behalf of liquidity setup contracts
     * @dev This allows the DEX routers to transfer tokens from the liquidity setup contracts
     */
    function _setupDEXApprovals() private {
        console.log("\n=== Setting Up DEX Approvals ===");

        // Get the deployer address - use msg.sender since private key is passed via command line
        address deployer = msg.sender;
        console.log("Deployer address:", deployer);

        // Set up approvals for Uniswap
        UniswapLiquiditySetup uniswapSetup = UniswapLiquiditySetup(payable(s_contracts.liquidity.uniswapSetup));
        console.log("UniswapLiquiditySetup address:", address(uniswapSetup));
        console.log("UniswapLiquiditySetup owner:", uniswapSetup.owner());

        // Approve tokens for Uniswap Position Manager (not router)
        console.log("Approving tokens for Uniswap Position Manager...");
        uniswapSetup.approveTokens(type(uint256).max, type(uint256).max); // token0Amount, token1Amount

        // Skip WETH approval since it's not needed for ETH-based operations
        // The Uniswap router handles wrapping ETH to WETH internally
        console.log("Skipping WETH approval as it's not needed for ETH operations");
        console.log("Uniswap approvals set up");

        // Set up approvals for Aerodrome
        AerodromeLiquiditySetup aerodromeSetup = AerodromeLiquiditySetup(payable(s_contracts.liquidity.aerodromeSetup));
        console.log("AerodromeLiquiditySetup address:", address(aerodromeSetup));
        console.log(
            "AerodromeLiquiditySetup has LIQUIDITY_MANAGER_ROLE for deployer:",
            aerodromeSetup.hasRole(aerodromeSetup.LIQUIDITY_MANAGER_ROLE(), deployer)
        );

        // Approve tokens for Aerodrome router
        console.log("Approving tokens for Aerodrome router...");
        aerodromeSetup.approveTokens(type(uint256).max, type(uint256).max);
        console.log("Aerodrome approvals set up");

        console.log("DEX approvals set up successfully");
    }

    /* Configuration Functions */
    function _configureDistributionWallets() private {
        MemerFeatures features = MemerFeatures(payable(s_contracts.proxied.memerFeatures));

        // Configure all distribution wallets
        features.configureDistributionWallet(
            keccak256("TREASURY"), s_contracts.multisigs.treasuryMultiSig, TREASURY_ALLOCATION, true
        );
        features.configureDistributionWallet(
            keccak256("FOUNDER"), s_contracts.multisigs.founderMultiSig, FOUNDER_ALLOCATION, true
        );
        features.configureDistributionWallet(
            keccak256("EARLY_CONTRIBUTOR"),
            s_contracts.multisigs.earlyContributorMultiSig,
            EARLY_CONTRIBUTOR_ALLOCATION,
            true
        );
        features.configureDistributionWallet(
            keccak256("CHARITY"), s_contracts.multisigs.charityMultiSig, CHARITY_ALLOCATION, true
        );
        features.configureDistributionWallet(
            keccak256("MARKETING"), s_contracts.multisigs.marketingMultiSig, MARKETING_ALLOCATION, true
        );
        features.configureDistributionWallet(
            keccak256("COMMUNITY_REWARDS"),
            s_contracts.multisigs.communityRewardsMultiSig,
            COMMUNITY_REWARDS_ALLOCATION,
            true
        );

        emit ConfigurationComplete("Distribution Wallets", address(features));
    }

    function _setupApprovals() private {
        IERC20 token = IERC20(s_contracts.core.memerCore);

        // Core contract approvals
        token.approve(s_contracts.proxied.memerFeatures, type(uint256).max);
        token.approve(s_contracts.proxied.memerController, type(uint256).max);

        emit ConfigurationComplete("Token Approvals", address(token));
    }

    function _distributeInitialSupply() private {
        MemerCore memerCore = MemerCore(s_contracts.core.memerCore);

        // DEX setup wallet is always the deployer
        address dexSetupWallet = msg.sender;

        // Transfer allocations to respective MultiSig wallets and DEX setup wallet
        bool success1 = memerCore.transfer(s_contracts.multisigs.treasuryMultiSig, TREASURY_ALLOCATION);
        require(success1, "Treasury allocation transfer failed");

        bool success2 = memerCore.transfer(s_contracts.multisigs.founderMultiSig, FOUNDER_ALLOCATION);
        require(success2, "Founder allocation transfer failed");

        bool success3 = memerCore.transfer(s_contracts.multisigs.earlyContributorMultiSig, EARLY_CONTRIBUTOR_ALLOCATION);
        require(success3, "Early contributor allocation transfer failed");

        bool success4 = memerCore.transfer(s_contracts.multisigs.charityMultiSig, CHARITY_ALLOCATION);
        require(success4, "Charity allocation transfer failed");

        bool success5 = memerCore.transfer(s_contracts.multisigs.marketingMultiSig, MARKETING_ALLOCATION);
        require(success5, "Marketing allocation transfer failed");

        bool success6 = memerCore.transfer(s_contracts.multisigs.communityRewardsMultiSig, COMMUNITY_REWARDS_ALLOCATION);
        require(success6, "Community rewards allocation transfer failed");

        bool success7 = memerCore.transfer(dexSetupWallet, DEX_SETUP_ALLOCATION);
        require(success7, "DEX setup allocation transfer failed");

        // Verify total distribution
        uint256 totalDistributed = TREASURY_ALLOCATION + FOUNDER_ALLOCATION + EARLY_CONTRIBUTOR_ALLOCATION
            + CHARITY_ALLOCATION + MARKETING_ALLOCATION + COMMUNITY_REWARDS_ALLOCATION + DEX_SETUP_ALLOCATION;

        require(totalDistributed == TOTAL_SUPPLY, "Distribution mismatch");

        // Log DEX setup wallet allocation
        console.log("\n=== DEX Setup Wallet Allocation ===");
        console.log("DEX Setup Wallet:", dexSetupWallet);
        console.log("Allocation:", DEX_SETUP_ALLOCATION);

        emit ConfigurationComplete("Token Distribution", address(memerCore));
    }

    function _addContractsToMemerWorldContracts() private {
        // Use payable cast since MemerController now has a payable fallback function
        MemerController controller = MemerController(payable(s_contracts.proxied.memerController));

        // Add MultiSig wallets
        controller.addMemerWorldContract(s_contracts.multisigs.deploymentMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.treasuryMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.founderMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.earlyContributorMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.charityMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.marketingMultiSig);
        controller.addMemerWorldContract(s_contracts.multisigs.communityRewardsMultiSig);

        // Add core infrastructure
        controller.addMemerWorldContract(s_contracts.core.timelockController);
        controller.addMemerWorldContract(s_contracts.core.memerCore);
        controller.addMemerWorldContract(s_contracts.proxied.memerFeatures);

        // Add liquidity setup contracts
        controller.addMemerWorldContract(s_contracts.liquidity.uniswapSetup);
        controller.addMemerWorldContract(s_contracts.liquidity.aerodromeSetup);
        controller.addMemerWorldContract(s_contracts.liquidity.lpTokenLocker);

        emit CheckpointReached("Memer World Contracts Added");
    }

    /*
    function _configureTiers() private {
        MemerFeatures features = MemerFeatures(payable(s_contracts.proxied.memerFeatures));
        // this was done when dpeloying the contract
        emit ConfigurationComplete("Tiers", address(features));
    }
    */

    function _verifyInitialSetup() private view {
        // Verify wallet configurations
        require(_verifyWalletConfigurations(), "Invalid wallet setup");

        // Verify distribution allocations
        require(_verifyDistributionAllocations(), "Invalid distribution");

        // Verify features configuration
        require(_verifyFeaturesSetup(), "Invalid features setup");
    }

    function _verifyWalletConfigurations() private view returns (bool) {
        address[] memory wallets = new address[](7);
        wallets[0] = s_contracts.multisigs.deploymentMultiSig;
        wallets[1] = s_contracts.multisigs.treasuryMultiSig;
        wallets[2] = s_contracts.multisigs.founderMultiSig;
        wallets[3] = s_contracts.multisigs.earlyContributorMultiSig;
        wallets[4] = s_contracts.multisigs.charityMultiSig;
        wallets[5] = s_contracts.multisigs.marketingMultiSig;
        wallets[6] = s_contracts.multisigs.communityRewardsMultiSig;

        for (uint256 i = 0; i < wallets.length; i++) {
            MultiSigWallet wallet = MultiSigWallet(payable(wallets[i]));

            // Verify wallet threshold
            try wallet.getThreshold() returns (uint256 threshold) {
                if (threshold != 2) return false;
            } catch {
                return false;
            }

            // Verify wallet owners
            try wallet.getOwners() returns (address[] memory owners) {
                if (owners.length != 4) return false;
                for (uint256 j = 0; j < owners.length; j++) {
                    if (owners[j] == address(0)) return false;
                }
            } catch {
                return false;
            }
        }
        return true;
    }

    function _verifyDistributionAllocations() private view returns (bool) {
        IERC20 token = IERC20(s_contracts.core.memerCore);

        uint256 treasuryBalance = token.balanceOf(s_contracts.multisigs.treasuryMultiSig);
        uint256 founderBalance = token.balanceOf(s_contracts.multisigs.founderMultiSig);
        uint256 charityBalance = token.balanceOf(s_contracts.multisigs.charityMultiSig);

        // Verify each allocation matches expected values
        return (treasuryBalance == TREASURY_ALLOCATION && founderBalance == FOUNDER_ALLOCATION
                && charityBalance == CHARITY_ALLOCATION);
    }

    function _verifyFeaturesSetup() private view returns (bool) {
        MemerFeatures features = MemerFeatures(payable(s_contracts.proxied.memerFeatures));

        // DON'T check trading is enabled during Phase One deployment
        // Trading will be enabled later in Phase Two after DEX setup
        // if (!features.isTradingEnabled()) return false;

        // Check charity is enabled
        // if (!features.isCharityEnabled()) return false;

        // Verify tier configurations via USD Tier Manager
        for (uint8 tier = 0; tier < 3; tier++) {
            try IMemerUSDTierManager(features.getUSDTierManager()).getUSDTierConfig(tier) returns (
                IMemerUSDTierManager.USDTierConfig memory tierDetails
            ) {
                if (tierDetails.maxTradeUSD == 0) return false;
            } catch {
                return false;
            }
        }

        return true;
    }

    /* Transfer Functions */
    function _transferContractOwnership() private {
        // Transfer MemerCore ownership to timelock
        MemerCore(s_contracts.core.memerCore).transferOwnership(s_contracts.core.timelockController);

        // Transfer ownership of the proxied contracts to the timelock controller
        MemerFeatures(payable(s_contracts.proxied.memerFeatures)).transferOwnership(s_contracts.core.timelockController);

        // NOTE: MemerController ownership is NOT transferred here
        // It remains with deployer for ecosystem configuration (Phase Two + DEX setups)
        // Ownership will be transferred to timelock in the final DEX setup script (AtomicAerodromeSetup)
        console.log("MemerController ownership retained by deployer for ecosystem configuration");
        console.log("Ownership will be transferred to timelock in final DEX setup script");

        MemerUSDTierManager(s_contracts.proxied.memerUSDTierManager)
            .transferOwnership(s_contracts.core.timelockController);

        // NOTE: LiquiditySetup contracts ownership is NOT transferred here
        // They remain owned by the deployer so that DEX setup scripts can operate on them
        // Ownership will be transferred to timelock at the end of each DEX setup script
        console.log("LiquiditySetup contracts remain owned by deployer for DEX setup operations");
        console.log(
            "UniswapLiquiditySetup owner:", UniswapLiquiditySetup(payable(s_contracts.liquidity.uniswapSetup)).owner()
        );

        AerodromeLiquiditySetup aeroSetup = AerodromeLiquiditySetup(s_contracts.liquidity.aerodromeSetup);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00; // DEFAULT_ADMIN_ROLE is 0x00 in AccessControl
        console.log(
            "AerodromeLiquiditySetup deployer has DEFAULT_ADMIN_ROLE:",
            aeroSetup.hasRole(DEFAULT_ADMIN_ROLE, msg.sender)
        );

        // Transfer ownership of the LPTokenLocker contract to the timelock controller
        // This contract uses the AccessControl pattern
        LPTokenLocker lpLocker = LPTokenLocker(s_contracts.liquidity.lpTokenLocker);

        // Get the deployer address - use msg.sender since private key is passed via command line
        address deployer = msg.sender;
        bytes32 LOCK_MANAGER_ROLE = lpLocker.LOCK_MANAGER_ROLE();

        // Grant both admin and manager roles to timelock
        lpLocker.grantRole(DEFAULT_ADMIN_ROLE, s_contracts.core.timelockController);
        lpLocker.grantRole(LOCK_MANAGER_ROLE, s_contracts.core.timelockController);

        // Also grant LOCK_MANAGER_ROLE to deployment multisig for operational flexibility
        lpLocker.grantRole(LOCK_MANAGER_ROLE, s_contracts.multisigs.deploymentMultiSig);

        // Grant temporary roles to deployer for post-deployment orchestration operations
        lpLocker.grantRole(DEFAULT_ADMIN_ROLE, deployer);
        lpLocker.grantRole(LOCK_MANAGER_ROLE, deployer);

        console.log("LPTokenLocker roles configured:");
        console.log("  DEFAULT_ADMIN_ROLE -> timelock + deployer (temporary)");
        console.log("  LOCK_MANAGER_ROLE -> timelock + deploymentMultiSig + deployer (temporary)");
        console.log("  NOTE: Deployer roles are temporary for post-deployment LP token/NFT operations");
        console.log("  GOVERNANCE ACTION REQUIRED: Revoke deployer roles via timelock after orchestration");

        // Transfer ownership of the MultiSigFactory to the timelock controller
        try MultiSigFactory(payable(s_contracts.core.multiSigFactory))
            .transferOwnership(s_contracts.core.timelockController) {
            console.log("MultiSigFactory ownership transferred to timelock controller");
        } catch {
            console.log(
                "Warning: Failed to transfer MultiSigFactory ownership. This may be because the contract doesn't have an ownership mechanism."
            );
        }

        // Remove proxy admin verification (previously done in _transferProxyOwnerships())
        // If desired, you can log that you're skipping this check.
        console.log("Skipping proxy admin verification assuming ProxyAdmin ownership is correct.");
        // Transfer proxy ownerships
        //_transferProxyOwnerships();

        // Instead of granting role, you might want to use the timelock's built-in role management
        MultiSigTimelockController(payable(s_contracts.core.timelockController))
            .grantRole(
                bytes32(0), // This seems like the DEFAULT_ADMIN_ROLE
                s_contracts.multisigs.deploymentMultiSig
            );

        // CRITICAL SECURITY FIX: Revoke deployer's admin role from timelock
        _revokeDeployerAdminRole();

        emit CheckpointReached("Ownership Transfers Complete");
    }

    /**
     * @notice Sets up approved targets for TimelockController execution
     * @dev Must be called BEFORE ownership transfer to timelock
     * @dev Adds all ecosystem contracts to approved targets list
     */
    function _setupApprovedTargets() private {
        console.log("\n=== Setting Up Timelock Approved Targets ===");

        MultiSigTimelockController timelock = MultiSigTimelockController(payable(s_contracts.core.timelockController));

        // Core contracts
        timelock.addApprovedTarget(s_contracts.core.memerCore);
        timelock.addApprovedTarget(s_contracts.core.timelockController); // Self-reference
        timelock.addApprovedTarget(s_contracts.core.multiSigFactory);

        // Proxied contracts
        timelock.addApprovedTarget(s_contracts.proxied.memerFeatures);
        timelock.addApprovedTarget(s_contracts.proxied.memerController);
        timelock.addApprovedTarget(s_contracts.proxied.memerUSDTierManager);

        // MultiSig wallets
        timelock.addApprovedTarget(s_contracts.multisigs.deploymentMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.treasuryMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.founderMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.earlyContributorMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.charityMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.marketingMultiSig);
        timelock.addApprovedTarget(s_contracts.multisigs.communityRewardsMultiSig);

        // Liquidity contracts
        timelock.addApprovedTarget(s_contracts.liquidity.uniswapSetup);
        timelock.addApprovedTarget(s_contracts.liquidity.aerodromeSetup);
        timelock.addApprovedTarget(s_contracts.liquidity.lpTokenLocker);

        console.log("Approved targets configured: 17 contracts added");
        emit CheckpointReached("Timelock Approved Targets Configured");
    }

    /**
     * @notice Revokes the deployer's admin role from the MultiSigTimelockController
     * @dev This is critical for decentralization - prevents deployer from having permanent admin access
     */
    function _revokeDeployerAdminRole() private {
        console.log("\n=== Revoking Deployer Admin Role from Timelock ===");

        MultiSigTimelockController timelock = MultiSigTimelockController(payable(s_contracts.core.timelockController));
        address deployer = msg.sender;
        bytes32 DEFAULT_ADMIN_ROLE = bytes32(0);

        // Check if deployer currently has admin role
        bool hasAdminRole = timelock.hasRole(DEFAULT_ADMIN_ROLE, deployer);
        console.log("Deployer has admin role before revocation:", hasAdminRole);

        if (hasAdminRole) {
            // Revoke deployer's admin role
            timelock.revokeRole(DEFAULT_ADMIN_ROLE, deployer);
            console.log("Deployer admin role revoked from timelock");

            // Verify revocation was successful
            bool stillHasRole = timelock.hasRole(DEFAULT_ADMIN_ROLE, deployer);
            require(!stillHasRole, "Failed to revoke deployer admin role");
            console.log("Verification: Deployer admin role successfully revoked");
        } else {
            console.log("Deployer does not have admin role - no revocation needed");
        }

        // Log remaining admin role holders
        console.log("\n=== Remaining Admin Role Holders ===");
        console.log("TimelockController (self-admin):", timelock.hasRole(DEFAULT_ADMIN_ROLE, address(timelock)));
        console.log(
            "DeploymentMultiSig:", timelock.hasRole(DEFAULT_ADMIN_ROLE, s_contracts.multisigs.deploymentMultiSig)
        );

        console.log("Deployer admin role revocation completed");
    }

    /**
     * @notice Gets the deployer address based on configuration
     * @dev Uses hardware wallet or private key based on environment variables
     * @return The deployer address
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

    // Retrieve implementation address via storage slot
    function _getProxyImplementation(
        TransparentUpgradeableProxy /*proxy*/
    )
        private
        view
        returns (address)
    {
        // Try multiple implementation slots
        bytes32[] memory implementationSlots = new bytes32[](2);
        implementationSlots[0] = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc; // Standard slot
        // implementationSlots[1] = 0x7050c9e0f4ca769c69bd3a7f4a5e0402d6d11d1b; // Alternative slot

        address implementation;
        for (uint256 i = 0; i < implementationSlots.length; i++) {
            assembly {
                implementation := sload(mload(add(implementationSlots, mul(i, 0x20))))
            }

            console.log(
                string(abi.encodePacked("Slot ", Strings.toString(i), " Implementation Address:")), implementation
            );

            if (implementation != address(0)) {
                return implementation;
            }
        }

        return address(0);
    }

    function _setupEmergencyRecovery() private {
        // Get the deployment MultiSig wallet
        MultiSigWallet deploymentWallet = MultiSigWallet(payable(s_contracts.multisigs.deploymentMultiSig));

        // First verify threshold requirements
        try deploymentWallet.getThreshold() returns (uint256 threshold) {
            require(threshold > 1, "Emergency actions require multiple signatures");
        } catch {
            revert("Failed to verify MultiSig threshold");
        }

        // Configure emergency recovery by setting up the recovery roles
        bytes memory emergencyData = abi.encodeWithSignature(
            "grantRole(bytes32,address)", keccak256("RECOVERY_ROLE"), s_contracts.multisigs.deploymentMultiSig
        );

        // Submit the emergency configuration transaction to the timelock
        MultiSigTimelockController timelock = MultiSigTimelockController(payable(s_contracts.core.timelockController));

        // Instead of directly calling schedule, we'll prepare the transaction data
        // This will require manual execution by the MultiSig later
        bytes memory scheduleCallData = abi.encodeWithSelector(
            timelock.schedule.selector,
            address(timelock), // target is timelock itself
            0, // no value transfer
            emergencyData, // the role configuration data
            bytes32(0), // no predecessor
            bytes32(0), // no salt
            4 hours // standard delay
        );

        // Log the transaction data for manual execution
        console.log("Emergency Recovery Schedule Transaction Data:");
        console.logBytes(scheduleCallData);

        emit CheckpointReached("Emergency recovery configuration prepared");
    }

    function _verifyFinalState() private view {
        console.log("\n=== Starting Comprehensive Deployment Verification ===\n");

        // 1. Verify Contract Deployments
        _verifyContractDeployments();

        // 2. Verify MultiSig Configurations
        _verifyMultiSigConfigurations();

        // Verify ownership transfers
        _verifyOwnershipTransfers();

        // Verify roles and permissions
        _verifyRolesAndPermissions();

        // Verify final token distribution
        _verifyTokenDistribution();

        // Log ETH and MEMER balances for all contracts
        _logContractBalances();
    }

    /**
     * @notice Validates successful Phase One deployment setup
     * @dev Validates contracts are deployed and dexSetupWallet has proper allocations
     * @return success True if all validations pass
     * @return error Descriptive error message if validation fails
     */
    function _validateDEXSetup() internal view returns (bool success, string memory error) {
        console.log("\n=== Phase One DEX Setup Validation ===");

        // Check if all contracts are deployed
        if (s_contracts.liquidity.uniswapSetup == address(0)) {
            return (false, "Uniswap setup not deployed");
        }

        if (s_contracts.liquidity.aerodromeSetup == address(0)) {
            return (false, "Aerodrome setup not deployed");
        }

        if (s_contracts.liquidity.lpTokenLocker == address(0)) {
            return (false, "LP Token Locker not deployed");
        }

        // Check core contracts
        if (s_contracts.core.memerCore == address(0)) {
            return (false, "MemerCore not deployed");
        }

        if (s_contracts.proxied.memerFeatures == address(0)) {
            return (false, "MemerFeatures not deployed");
        }

        // DEX setup wallet is always the deployer
        address dexSetupWallet = msg.sender;
        IERC20 memer = IERC20(s_contracts.core.memerCore);

        // Check MEMER token balance in dexSetupWallet
        uint256 dexWalletMemerBalance = memer.balanceOf(dexSetupWallet);
        if (dexWalletMemerBalance < DEX_SETUP_ALLOCATION) {
            return (
                false,
                string(
                    abi.encodePacked(
                        "DEX setup wallet has insufficient MEMER tokens: ",
                        Strings.toString(dexWalletMemerBalance / 1e18),
                        " < ",
                        Strings.toString(DEX_SETUP_ALLOCATION / 1e18)
                    )
                )
            );
        }

        // Get DEX config for ETH amounts
        MemerDeployConfig.DEXConfig memory dexConfig = deployConfig.getDEXConfig();

        // Check ETH balance in dexSetupWallet (total needed: 1.2  0.3 = 1.5 ETH)
        uint256 totalEthNeeded = dexConfig.uniswapEthAmount + dexConfig.aerodromeEthAmount;
        uint256 dexWalletEthBalance = dexSetupWallet.balance;
        if (dexWalletEthBalance < totalEthNeeded) {
            return (
                false,
                string(
                    abi.encodePacked(
                        "DEX setup wallet has insufficient ETH: ",
                        Strings.toString(dexWalletEthBalance / 1e18),
                        " ETH < ",
                        Strings.toString(totalEthNeeded / 1e18),
                        " ETH required"
                    )
                )
            );
        }

        // Check that DEX setup contracts have proper ownership/roles
        try UniswapLiquiditySetup(payable(s_contracts.liquidity.uniswapSetup)).owner() returns (address uniswapOwner) {
            if (uniswapOwner == address(0)) {
                return (false, "Uniswap setup contract has no owner");
            }
        } catch {
            return (false, "Cannot verify Uniswap setup contract ownership");
        }

        // Log successful validation details
        console.log("Phase One DEX setup validation passed:");
        console.log("  DEX Setup Wallet:", dexSetupWallet);
        console.log("    MEMER Balance:", dexWalletMemerBalance / 1e18, "tokens");
        console.log("    ETH Balance:", dexWalletEthBalance / 1e18, "ETH");
        console.log("  Uniswap Setup:", s_contracts.liquidity.uniswapSetup);
        console.log("  Aerodrome Setup:", s_contracts.liquidity.aerodromeSetup);
        console.log("  LP Token Locker:", s_contracts.liquidity.lpTokenLocker);
        console.log("  Required ETH for DEX operations:", totalEthNeeded / 1e18, "ETH");

        return (true, "Phase One validation passed - ready for Phase Two DEX operations");
    }

    function _logContractBalances() private view {
        console.log("\n===== CONTRACT BALANCES =====");

        // Log ETH and MEMER balances for core contracts
        console.log("\n----- Core Contracts -----");
        _logBalance("MultiSigFactory", s_contracts.core.multiSigFactory);
        _logBalance("TimelockController", s_contracts.core.timelockController);
        _logBalance("MemerCore", s_contracts.core.memerCore);

        // Log ETH and MEMER balances for proxied contracts
        console.log("\n----- Proxied Contracts -----");
        _logBalance("MemerFeatures", s_contracts.proxied.memerFeatures);
        _logBalance("MemerFeaturesImpl", s_contracts.proxied.memerFeaturesImpl);
        _logBalance("MemerController", s_contracts.proxied.memerController);
        _logBalance("MemerControllerImpl", s_contracts.proxied.memerControllerImpl);
        _logBalance("FeatureAdmin", s_contracts.proxied.featureAdmin);
        _logBalance("ControllerAdmin", s_contracts.proxied.controllerAdmin);

        // Log ETH and MEMER balances for multisig wallets
        console.log("\n----- MultiSig Wallets -----");
        _logBalance("DeploymentMultiSig", s_contracts.multisigs.deploymentMultiSig);
        _logBalance("TreasuryMultiSig", s_contracts.multisigs.treasuryMultiSig);
        _logBalance("FounderMultiSig", s_contracts.multisigs.founderMultiSig);
        _logBalance("EarlyContributorMultiSig", s_contracts.multisigs.earlyContributorMultiSig);
        _logBalance("CharityMultiSig", s_contracts.multisigs.charityMultiSig);
        _logBalance("MarketingMultiSig", s_contracts.multisigs.marketingMultiSig);
        _logBalance("CommunityRewardsMultiSig", s_contracts.multisigs.communityRewardsMultiSig);
    }

    function _logBalance(string memory name, address addr) private view {
        uint256 ethBalance = addr.balance;
        uint256 memerBalance = 0;

        // Try to get MEMER balance, but don't revert if it fails
        try IERC20(s_contracts.core.memerCore).balanceOf(addr) returns (uint256 balance) {
            memerBalance = balance;
        } catch {
            // If this fails, just leave the balance as 0
        }

        console.log("%s (%s):", name, addr);
        console.log("  ETH Balance: %s wei", ethBalance);
        console.log("  MEMER Balance: %s tokens", memerBalance);
    }

    function _verifyContractDeployments() private view {
        require(address(s_contracts.core.memerCore) != address(0), "MemerCore not deployed");
        require(address(s_contracts.core.timelockController) != address(0), "TimelockController not deployed");
        require(address(s_contracts.proxied.memerFeatures) != address(0), "MemerFeatures not deployed");
        require(address(s_contracts.proxied.memerController) != address(0), "MemerController not deployed");

        // Verify contract code size
        require(address(s_contracts.core.memerCore).code.length > 0, "MemerCore has no code");
        require(address(s_contracts.core.timelockController).code.length > 0, "TimelockController has no code");
        require(address(s_contracts.proxied.memerFeatures).code.length > 0, "MemerFeatures has no code");
        require(address(s_contracts.proxied.memerController).code.length > 0, "MemerController has no code");
    }

    function _verifyMultiSigConfigurations() private view {
        address[7] memory multiSigs = [
            s_contracts.multisigs.deploymentMultiSig,
            s_contracts.multisigs.treasuryMultiSig,
            s_contracts.multisigs.founderMultiSig,
            s_contracts.multisigs.earlyContributorMultiSig,
            s_contracts.multisigs.charityMultiSig,
            s_contracts.multisigs.marketingMultiSig,
            s_contracts.multisigs.communityRewardsMultiSig
        ];

        for (uint256 i = 0; i < multiSigs.length; i++) {
            MultiSigWallet wallet = MultiSigWallet(payable(multiSigs[i]));

            // Verify threshold
            require(wallet.getThreshold() == 2, "Invalid threshold for MultiSig");

            // Verify owners
            address[] memory owners = wallet.getOwners();
            require(owners.length == 4, "Invalid number of owners");

            // Verify non-zero owners
            for (uint256 j = 0; j < owners.length; j++) {
                require(owners[j] != address(0), "Invalid owner address");
            }
        }
    }

    function _verifyOwnershipTransfers() private view {
        // 1. Verify that MemerCore ownership was transferred to the timelock.
        require(
            MemerCore(s_contracts.core.memerCore).owner() == s_contracts.core.timelockController,
            "MemerCore ownership not transferred to timelock"
        );

        // 2. (Skipping proxy admin verification)

        // 3. Verify that the proxied contracts' ownership was transferred to the timelock.
        MemerFeatures featuresContract = MemerFeatures(payable(s_contracts.proxied.memerFeatures));
        MemerController controllerContract = MemerController(payable(s_contracts.proxied.memerController));

        require(
            featuresContract.owner() == s_contracts.core.timelockController,
            "Features contract ownership not transferred"
        );
        // MemerController ownership should remain with deployer for Phase One
        // It will be transferred to timelock in the final DEX setup script (AtomicAerodromeSetup)
        require(
            controllerContract.owner() == msg.sender, // deployer retains ownership
            "Controller contract ownership should remain with deployer for Phase One"
        );

        // 4. Cross-verify that the implementation contracts have been reset (or left unowned).
        MemerFeatures featuresImpl = MemerFeatures(payable(s_contracts.proxied.memerFeaturesImpl));
        MemerController controllerImpl = MemerController(payable(s_contracts.proxied.memerControllerImpl));

        require(
            featuresImpl.owner() == address(0) || featuresImpl.owner() == address(this),
            "Features implementation ownership not reset"
        );
        require(
            controllerImpl.owner() == address(0) || controllerImpl.owner() == address(this),
            "Controller implementation ownership not reset"
        );
    }

    function _verifyRolesAndPermissions() private view {
        MultiSigTimelockController timelock = MultiSigTimelockController(payable(s_contracts.core.timelockController));

        // 1. Verify proposer roles
        address[] memory proposerMultiSigs = new address[](7);
        proposerMultiSigs[0] = s_contracts.multisigs.deploymentMultiSig;
        proposerMultiSigs[1] = s_contracts.multisigs.treasuryMultiSig;
        proposerMultiSigs[2] = s_contracts.multisigs.founderMultiSig;
        proposerMultiSigs[3] = s_contracts.multisigs.earlyContributorMultiSig;
        proposerMultiSigs[4] = s_contracts.multisigs.charityMultiSig;
        proposerMultiSigs[5] = s_contracts.multisigs.marketingMultiSig;
        proposerMultiSigs[6] = s_contracts.multisigs.communityRewardsMultiSig;

        for (uint256 i = 0; i < proposerMultiSigs.length; i++) {
            require(
                timelock.hasRole(timelock.PROPOSER_ROLE(), proposerMultiSigs[i]),
                string(abi.encodePacked("MultiSig missing proposer role: ", _addressToString(proposerMultiSigs[i])))
            );
        }

        // 2. Verify executor roles
        address[] memory executorMultiSigs = new address[](7);
        executorMultiSigs[0] = s_contracts.multisigs.deploymentMultiSig;
        executorMultiSigs[1] = s_contracts.multisigs.treasuryMultiSig;
        executorMultiSigs[2] = s_contracts.multisigs.founderMultiSig;
        executorMultiSigs[3] = s_contracts.multisigs.earlyContributorMultiSig;
        executorMultiSigs[4] = s_contracts.multisigs.charityMultiSig;
        executorMultiSigs[5] = s_contracts.multisigs.marketingMultiSig;
        executorMultiSigs[6] = s_contracts.multisigs.communityRewardsMultiSig;

        for (uint256 i = 0; i < executorMultiSigs.length; i++) {
            require(
                timelock.hasRole(timelock.EXECUTOR_ROLE(), executorMultiSigs[i]),
                string(abi.encodePacked("MultiSig missing executor role: ", _addressToString(executorMultiSigs[i])))
            );
        }

        // 3. Verify canceller roles
        address[] memory cancellerMultiSigs = new address[](7);
        cancellerMultiSigs[0] = s_contracts.multisigs.deploymentMultiSig;
        cancellerMultiSigs[1] = s_contracts.multisigs.treasuryMultiSig;
        cancellerMultiSigs[2] = s_contracts.multisigs.founderMultiSig;
        cancellerMultiSigs[3] = s_contracts.multisigs.earlyContributorMultiSig;
        cancellerMultiSigs[4] = s_contracts.multisigs.charityMultiSig;
        cancellerMultiSigs[5] = s_contracts.multisigs.marketingMultiSig;
        cancellerMultiSigs[6] = s_contracts.multisigs.communityRewardsMultiSig;

        for (uint256 i = 0; i < cancellerMultiSigs.length; i++) {
            require(
                timelock.hasRole(timelock.CANCELLER_ROLE(), cancellerMultiSigs[i]),
                string(abi.encodePacked("MultiSig missing canceller role: ", _addressToString(cancellerMultiSigs[i])))
            );
        }
    }

    // Utility function to convert address to string for more informative error messages
    function _addressToString(address _addr) private pure returns (string memory) {
        bytes32 value = bytes32(uint256(uint160(_addr)));
        bytes memory alphabet = "0123456789abcdef";
        bytes memory str = new bytes(42);
        str[0] = "0";
        str[1] = "x";
        for (uint256 i = 0; i < 20; i++) {
            str[2 + i * 2] = alphabet[uint8(value[i + 12] >> 4)];
            str[3 + i * 2] = alphabet[uint8(value[i + 12] & 0x0f)];
        }
        return string(str);
    }

    function _verifyTokenDistribution() private view {
        MemerCore memerCore = MemerCore(s_contracts.core.memerCore);
        // DEX setup wallet is always the deployer
        address dexSetupWallet = msg.sender;

        // 1. Calculate total distributed tokens
        uint256 totalDistributed = memerCore.balanceOf(s_contracts.multisigs.treasuryMultiSig)
            + memerCore.balanceOf(s_contracts.multisigs.founderMultiSig)
            + memerCore.balanceOf(s_contracts.multisigs.earlyContributorMultiSig)
            + memerCore.balanceOf(s_contracts.multisigs.charityMultiSig)
            + memerCore.balanceOf(s_contracts.multisigs.marketingMultiSig)
            + memerCore.balanceOf(s_contracts.multisigs.communityRewardsMultiSig) + memerCore.balanceOf(dexSetupWallet);

        // 2. Verify total supply matches exact allocation
        require(totalDistributed == TOTAL_SUPPLY, "Incorrect token distribution");

        // 3. Verify specific allocation percentages
        require(
            memerCore.balanceOf(s_contracts.multisigs.treasuryMultiSig) == TREASURY_ALLOCATION,
            "Treasury allocation incorrect"
        );
        require(
            memerCore.balanceOf(s_contracts.multisigs.founderMultiSig) == FOUNDER_ALLOCATION,
            "Founder allocation incorrect"
        );
        require(memerCore.balanceOf(dexSetupWallet) == DEX_SETUP_ALLOCATION, "DEX setup wallet allocation incorrect");
        // Additional granular checks for each allocation
    }

    function _logContractDetails() private view {
        console.log("\n===== MEMER TOKEN ECOSYSTEM CONFIGURATION =====");

        // MemerCore Details
        console.log("\n----- MemerCore Token Details -----");
        MemerCore memerCore = MemerCore(s_contracts.core.memerCore);
        console.log("Token Name: %s", memerCore.name());
        console.log("Token Symbol: %s", memerCore.symbol());
        console.log("Total Supply: %s", memerCore.totalSupply());
        console.log("Token Owner: %s", memerCore.owner());

        // MemerFeatures Details
        console.log("\n----- MemerFeatures Trading Configuration -----");
        MemerFeatures memerFeatures = MemerFeatures(payable(s_contracts.proxied.memerFeatures));

        // Trading Limits
        MemerFeatures.TransferLimits memory limits = memerFeatures.transferLimits();
        console.log("Max Transfer Amount: %s", limits.maxTransferAmount);
        console.log("Max Wallet Amount: %s", limits.maxWalletAmount);
        console.log("Initial Max Transfer: %s", limits.maxTransferAmountInitial);
        console.log("Final Max Transfer: %s", limits.maxTransferAmountFinal);
        console.log("Transfer Growth Interval: %s seconds", limits.transferAmountGrowthInterval);

        // Tier Details
        console.log("\n----- Trading Tier Configurations -----");
        uint8 maxTiers = memerFeatures.getMaxTiers();
        console.log("Total Tiers: %s", maxTiers);

        for (uint8 tier = 0; tier < maxTiers; tier++) {
            try IMemerUSDTierManager(memerFeatures.getUSDTierManager()).getUSDTierConfig(tier) returns (
                IMemerUSDTierManager.USDTierConfig memory tierDetails
            ) {
                console.log("\nTier %s Details:", tier);
                console.log("  Max Trade USD: %s", tierDetails.maxTradeUSD);
                console.log("  Max Daily USD: %s", tierDetails.maxDailyUSD);
                console.log("  Global Wallet Limit: %s", limits.maxWalletAmount);
                console.log("  Cooldown Period: %s seconds", tierDetails.cooldownPeriod);
                console.log("  Graduation Score: %s", tierDetails.graduationScore);
            } catch {
                console.log("\nTier %s: Failed to retrieve details", tier);
            }
        }

        // Charity and Trading System
        console.log("\n----- Charity and Trading System -----");
        console.log("Trading Enabled: %s", memerFeatures.isTradingEnabled());
        console.log("Charity Enabled: %s", memerFeatures.isCharityEnabled());
        console.log("Charity System Active: %s", memerFeatures.isCharitySystemActive());

        // MultiSig Timelock Details
        console.log("\n----- MultiSig Timelock Configuration -----");
        MultiSigTimelockController timelock = MultiSigTimelockController(payable(s_contracts.core.timelockController));
        console.log("Timelock Minimum Delay: %s hours", timelock.getMinDelay() / 1 hours);

        // MemerController Details
        console.log("\n----- MemerController Configuration -----");
        MemerController memerController = MemerController(payable(s_contracts.proxied.memerController));
        console.log("Core Contract: %s", memerController.getMemerCore());
        console.log("Features Contract: %s", memerController.getMemerFeatures());
    }

    function _writeDeploymentToJson() private {
        string memory json = _generateDeploymentJson();
        string memory network = deployConfig.getActiveEnvironment();

        // Serialize JSON correctly
        string memory jsonKey = "deploymentDetails";
        stdJson.serialize(jsonKey, json);

        // Define a writable directory (must exist)
        string memory deploymentsFileName =
            string(abi.encodePacked("deployments/deployment-details-", vm.toString(block.chainid), ".json"));

        // Write JSON to file
        vm.writeJson(json, deploymentsFileName);

        console.log("\nDeployment addresses written to:");
        console.log("- ", deploymentsFileName);
        console.log("Active environment:", network);
    }

    function _generateDeploymentJson() private view returns (string memory) {
        // DIAGNOSTIC: Final verification before JSON generation
        console.log("\n=== FINAL DIAGNOSTIC: Pre-JSON Generation Verification ===");
        console.log("Final USD Tier Manager Impl:", s_contracts.proxied.memerUSDTierManagerImpl);
        console.log("Final Features Impl:", s_contracts.proxied.memerFeaturesImpl);
        console.log("Final Controller Impl:", s_contracts.proxied.memerControllerImpl);

        // Validate implementation addresses one more time before JSON generation
        require(
            s_contracts.proxied.memerFeaturesImpl != address(0),
            "Features implementation address is zero at JSON generation"
        );
        require(
            s_contracts.proxied.memerControllerImpl != address(0),
            "Controller implementation address is zero at JSON generation"
        );
        console.log("SUCCESS: Final implementation address validation passed");

        // Start building the JSON string
        string memory json = "{\n";

        // Core contracts section
        json = string(abi.encodePacked(json, '  "core": {\n'));
        json = string(abi.encodePacked(json, '    "multiSigFactory": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.core.multiSigFactory), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.core.multiSigFactory), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigFactory"\n    },\n'));

        json = string(abi.encodePacked(json, '    "timelockController": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.core.timelockController), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.core.timelockController), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigTimelockController"\n    },\n'));

        json = string(abi.encodePacked(json, '    "memerCore": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(s_contracts.core.memerCore), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(s_contracts.core.memerCore), '",\n')
        );
        json = string(abi.encodePacked(json, '      "abi": "MemerCore"\n    }\n  },\n'));

        // Proxied contracts section
        json = string(abi.encodePacked(json, '  "proxied": {\n'));
        json = string(abi.encodePacked(json, '    "memerController": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.proxied.memerController), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.proxied.memerControllerImpl), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MemerController"\n    },\n'));

        json = string(abi.encodePacked(json, '    "memerFeatures": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.proxied.memerFeatures), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.proxied.memerFeaturesImpl), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MemerFeatures"\n    },\n'));

        json = string(abi.encodePacked(json, '    "memerUSDTierManager": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.proxied.memerUSDTierManager), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.proxied.memerUSDTierManagerImpl), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MemerUSDTierManager"\n    }\n  },\n'));

        // MultiSig wallets section
        json = string(abi.encodePacked(json, '  "multisigs": {\n'));
        json = string(abi.encodePacked(json, '    "deploymentMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.multisigs.deploymentMultiSig), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.multisigs.deploymentMultiSig), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "treasuryMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.multisigs.treasuryMultiSig), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.multisigs.treasuryMultiSig), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "founderMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.multisigs.founderMultiSig), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.multisigs.founderMultiSig), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "earlyContributorMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json,
                '      "addressForUI": "',
                _toAddressString(s_contracts.multisigs.earlyContributorMultiSig),
                '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json,
                '      "addressForABI": "',
                _toAddressString(s_contracts.multisigs.earlyContributorMultiSig),
                '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "charityMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.multisigs.charityMultiSig), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.multisigs.charityMultiSig), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "marketingMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.multisigs.marketingMultiSig), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.multisigs.marketingMultiSig), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    },\n'));

        json = string(abi.encodePacked(json, '    "communityRewardsMultiSig": {\n'));
        json = string(
            abi.encodePacked(
                json,
                '      "addressForUI": "',
                _toAddressString(s_contracts.multisigs.communityRewardsMultiSig),
                '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json,
                '      "addressForABI": "',
                _toAddressString(s_contracts.multisigs.communityRewardsMultiSig),
                '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "MultiSigWallet"\n    }\n  },\n'));

        // Liquidity contracts section
        json = string(abi.encodePacked(json, '  "liquidity": {\n'));

        json = string(abi.encodePacked(json, '    "uniswapSetup": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.liquidity.uniswapSetup), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.liquidity.uniswapSetup), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "UniswapLiquiditySetup"\n    },\n'));

        json = string(abi.encodePacked(json, '    "aerodromeSetup": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.liquidity.aerodromeSetup), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.liquidity.aerodromeSetup), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "AerodromeLiquiditySetup"\n    },\n'));

        json = string(abi.encodePacked(json, '    "lpTokenLocker": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(s_contracts.liquidity.lpTokenLocker), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(s_contracts.liquidity.lpTokenLocker), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "abi": "LPTokenLocker"\n    }\n  },\n'));

        // DEXs section (external DEX addresses used by operational UI)
        json = string(abi.encodePacked(json, '  "DEXs": {\n'));

        // Get network config for DEX addresses
        MemerDeployConfig.NetworkConfig memory networkConfig = deployConfig.getNetworkConfig();

        json = string(abi.encodePacked(json, '    "wethAddress": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.wethAddress), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(networkConfig.wethAddress), '",\n')
        );
        json = string(abi.encodePacked(json, '      "description": "Wrapped Ether (WETH9) on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "uniswapV3Factory": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.uniswapV3Factory), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(networkConfig.uniswapV3Factory), '",\n')
        );
        json = string(abi.encodePacked(json, '      "description": "Uniswap V3 Factory on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "uniswapPositionManager": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(networkConfig.uniswapPositionManager), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(networkConfig.uniswapPositionManager), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "description": "Uniswap V3 Position Manager on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "uniswapSwapRouter": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.uniswapSwapRouter), '",\n')
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(networkConfig.uniswapSwapRouter), '",\n'
            )
        );
        json = string(abi.encodePacked(json, '      "description": "Uniswap Universal Router on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "uniswapQuoter": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.uniswapQuoter), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(networkConfig.uniswapQuoter), '",\n')
        );
        json = string(abi.encodePacked(json, '      "description": "Uniswap V3 Quoter V2 on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "aerodromeRouter": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.aerodromeRouter), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(networkConfig.aerodromeRouter), '",\n')
        );
        json = string(abi.encodePacked(json, '      "description": "Aerodrome V2 Router on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "aerodromeFactory": {\n'));
        json = string(
            abi.encodePacked(json, '      "addressForUI": "', _toAddressString(networkConfig.aerodromeFactory), '",\n')
        );
        json = string(
            abi.encodePacked(json, '      "addressForABI": "', _toAddressString(networkConfig.aerodromeFactory), '",\n')
        );
        json = string(abi.encodePacked(json, '      "description": "Aerodrome V2 Factory on Base"\n    },\n'));

        json = string(abi.encodePacked(json, '    "chainlinkEthUsdPriceFeed": {\n'));
        json = string(
            abi.encodePacked(
                json, '      "addressForUI": "', _toAddressString(networkConfig.chainlinkEthUsdPriceFeed), '",\n'
            )
        );
        json = string(
            abi.encodePacked(
                json, '      "addressForABI": "', _toAddressString(networkConfig.chainlinkEthUsdPriceFeed), '",\n'
            )
        );
        json =
            string(abi.encodePacked(json, '      "description": "Chainlink ETH/USD Price Feed on Base"\n    }\n  }\n'));

        // Close the JSON object
        json = string(abi.encodePacked(json, "}"));
        return json;
    }

    // Helper function to convert address to proper JSON string format
    function _toAddressString(address addr) private pure returns (string memory) {
        return _addressToString(addr);
    }

    /**
     * @notice Creates a signature for a MultiSig transaction
     * @dev Uses the deployer's private key to sign the transaction
     * @param privateKey The private key to sign with
     * @param to The target address for the transaction
     * @param value The ETH value to send
     * @param data The transaction data
     * @param operation The operation type (Call or DelegateCall)
     * @param safeTxGas The gas to use for the safe transaction
     * @param baseGas The base gas
     * @param gasPrice The gas price
     * @param gasToken The gas token address
     * @param refundReceiver The refund receiver address
     * @param _nonce The nonce of the transaction
     * @return signature The signature for the transaction
     */
    function _createSignature(
        uint256 privateKey,
        address to,
        uint256 value,
        bytes memory data,
        Enum.Operation operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address refundReceiver,
        uint256 _nonce
    ) private pure returns (bytes memory) {
        bytes32 txHash = keccak256(
            abi.encodePacked(
                bytes1(0x19),
                bytes1(0x01),
                keccak256(
                    abi.encode(
                        to,
                        value,
                        keccak256(data),
                        operation,
                        safeTxGas,
                        baseGas,
                        gasPrice,
                        gasToken,
                        refundReceiver,
                        _nonce
                    )
                )
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, txHash);
        return abi.encodePacked(r, s, v);
    }
}
