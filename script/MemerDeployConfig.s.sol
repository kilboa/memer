// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";

/**
 * @title MemerDeployConfig
 * @notice Manages environment-specific configurations for MEMER token deployment
 */
contract MemerDeployConfig is Script {
    /* Error Codes */
    error MemerDeployConfig__InvalidEnvironment();
    error MemerDeployConfig__InvalidAddress();
    error MemerDeployConfig__ConfigNotFound();

    /* Structs */
    struct NetworkConfig {
        address wethAddress;
        address uniswapV3Factory;
        address uniswapPositionManager; // ✅ Changed from uniswapRouter02
        address uniswapSwapRouter; // ✅ NEW: Universal Router for swaps
        address uniswapQuoter; // ✅ NEW: Price quotes for UI
        address sushiswapRouter;
        address aerodromeRouter;
        address aerodromeFactory; // ✅ NEW: Direct factory access for pool creation
        // address dexSetupWallet; // DEPRECATED: DEX setup wallet is now always the deployer (msg.sender)
        address chainlinkEthUsdPriceFeed; // NEW: For USD tier system
        uint256 deployerMinBalance;
        string deploymentRpcUrl; // For transaction submission
        string monitoringRpcUrl; // For monitoring and read operations
        uint256 chainId;
        string networkName;
    }

    struct DEXConfig {
        uint256 uniswapAllocation; // absolute amount of MEMER tokens (e.g., 320_000_000)
        uint256 sushiswapAllocation; // absolute amount of MEMER tokens (e.g., 0)
        uint256 aerodromeAllocation; // absolute amount of MEMER tokens (e.g., 80_000_000)
        uint256 lpLockDuration; // in seconds (e.g., 180 days) - DEPRECATED: Use unlock schedule instead
        uint256 uniswapEthAmount; // amount of ETH for Uniswap liquidity
        uint256 sushiswapEthAmount; // amount of ETH for Sushiswap liquidity
        uint256 aerodromeEthAmount; // amount of ETH for Aerodrome liquidity
        // LP Token Locker Unlock Schedule Configuration
        uint256 firstUnlockDelay; // delay from deployment to first unlock (e.g., 150 days)
        uint256 secondUnlockDelay; // delay from deployment to second unlock (e.g., 180 days)
        uint256 firstUnlockPercentage; // percentage to unlock at first unlock (e.g., 2500 = 25%)
    }

    /* State Variables */
    NetworkConfig private activeNetworkConfig;
    DEXConfig private activeDEXConfig;
    string private activeEnvironment;

    /* Constants */
    uint256 private constant BASE_MAINNET_CHAIN_ID = 8453;
    uint256 private constant BASE_SEPOLIA_CHAIN_ID = 84532;
    uint256 private constant LOCAL_CHAIN_ID = 31337;

    constructor() {
        // Set initial environment based on chain ID
        if (block.chainid == BASE_MAINNET_CHAIN_ID) {
            _setConfig("mainnet");
        } else if (block.chainid == BASE_SEPOLIA_CHAIN_ID) {
            _setConfig("sepolia");
        } else if (block.chainid == LOCAL_CHAIN_ID) {
            if (vm.envOr("FORK_ENABLED", false)) {
                _setConfig("fork");
            } else {
                _setConfig("anvil");
            }
        } else {
            revert MemerDeployConfig__InvalidEnvironment();
        }
    }

    function _setConfig(string memory environment) private {
        activeEnvironment = environment;

        if (_stringEqual(environment, "mainnet")) {
            // For transaction submission (deployments)
            string memory deploymentRpcUrl = vm.envString("BASE_PRIVATE_TX_RPC_URL");

            // For monitoring and read operations
            string memory monitoringRpcUrl = vm.envString("BASE_NODE_MONITORING_RPC_URL");

            activeNetworkConfig = NetworkConfig({
                wethAddress: 0x4200000000000000000000000000000000000006,
                uniswapV3Factory: 0x33128a8fC17869897dcE68Ed026d694621f6FDfD,
                uniswapPositionManager: 0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1, // ✅ Correct Base Position Manager
                uniswapSwapRouter: 0x2626664c2603336E57B271c5C0b26F421741e481, // ✅ Base Universal Router
                uniswapQuoter: 0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a, // ✅ Base Quoter V2
                sushiswapRouter: 0x6BDED42c6DA8FBf0d2bA55B2fa120C5e0c8D7891, // ✅ Correct Base Sushiswap Router
                aerodromeRouter: 0x6Cb442acF35158D5eDa88fe602221b67B400Be3E,
                aerodromeFactory: 0x420DD381b31aEf6683db6B902084cB0FFECe40Da, // ✅ Base Mainnet Aerodrome Factory
                // dexSetupWallet: vm.envAddress("MAINNET_DEX_SETUP_WALLET"), // DEPRECATED: DEX setup wallet is now always deployer
                chainlinkEthUsdPriceFeed: 0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70, // Base Mainnet ETH/USD
                deployerMinBalance: 2 ether,
                deploymentRpcUrl: deploymentRpcUrl,
                monitoringRpcUrl: monitoringRpcUrl,
                chainId: BASE_MAINNET_CHAIN_ID,
                networkName: "Base Mainnet"
            });
        } else if (_stringEqual(environment, "sepolia")) {
            // For transaction submission (deployments)
            string memory deploymentRpcUrl = vm.envString("BASE_SEPOLIA_PRIVATE_TX_RPC_URL");

            // For monitoring and read operations
            string memory monitoringRpcUrl = vm.envString("BASE_SEPOLIA_MONITORING_RPC_URL");

            activeNetworkConfig = NetworkConfig({
                wethAddress: 0x4200000000000000000000000000000000000006,
                uniswapV3Factory: 0x4752ba5DBc23f44D87826276BF6Fd6b1C372aD24,
                uniswapPositionManager: 0x27F971cb582BF9E50F397e4d29a5C7A34f11faA2, // ✅ Base Sepolia Position Manager
                uniswapSwapRouter: address(0), // ✅ TODO: Research Base Sepolia Universal Router
                uniswapQuoter: address(0), // ✅ TODO: Research Base Sepolia Quoter
                sushiswapRouter: 0x8A84235a7d1367E782C2A8B249F4f7c97e830E3e,
                aerodromeRouter: address(0), // Aerodrome not available on Base Sepolia testnet
                aerodromeFactory: address(0), // Aerodrome not available on Base Sepolia testnet
                // dexSetupWallet: vm.envAddress("SEPOLIA_DEX_SETUP_WALLET"), // DEPRECATED: DEX setup wallet is now always deployer
                chainlinkEthUsdPriceFeed: 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1, // Base Sepolia ETH/USD
                deployerMinBalance: 0.5 ether,
                deploymentRpcUrl: deploymentRpcUrl,
                monitoringRpcUrl: monitoringRpcUrl,
                chainId: BASE_SEPOLIA_CHAIN_ID,
                networkName: "Base Sepolia"
            });
        } else if (_stringEqual(environment, "fork")) {
            // For forked environment, we use localhost for both deployment and monitoring
            string memory localRpcUrl;
            try vm.envString("FORK_RPC_URL") returns (string memory url) {
                localRpcUrl = url;
            } catch {
                localRpcUrl = "http://localhost:8545";
            }

            activeNetworkConfig = NetworkConfig({
                wethAddress: 0x4200000000000000000000000000000000000006,
                uniswapV3Factory: 0x33128a8fC17869897dcE68Ed026d694621f6FDfD,
                uniswapPositionManager: 0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1, // ✅ Correct Base Position Manager for fork
                uniswapSwapRouter: 0x2626664c2603336E57B271c5C0b26F421741e481, // ✅ Base Universal Router for fork
                uniswapQuoter: 0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a, // ✅ Base Quoter V2 for fork
                sushiswapRouter: 0x6BDED42c6DA8FBf0d2bA55B2fa120C5e0c8D7891, // ✅ Correct Base Sushiswap Router
                aerodromeRouter: 0x6Cb442acF35158D5eDa88fe602221b67B400Be3E,
                aerodromeFactory: 0x420DD381b31aEf6683db6B902084cB0FFECe40Da, // ✅ Use mainnet factory for fork
                // dexSetupWallet: vm.envAddress("FORK_DEX_SETUP_WALLET"), // DEPRECATED: DEX setup wallet is now always deployer
                chainlinkEthUsdPriceFeed: 0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70, // Use mainnet feed for fork
                deployerMinBalance: 0.1 ether,
                deploymentRpcUrl: localRpcUrl,
                monitoringRpcUrl: localRpcUrl,
                chainId: LOCAL_CHAIN_ID,
                networkName: "Base Fork"
            });
        } else if (_stringEqual(environment, "anvil")) {
            // For local testing, use real Base mainnet addresses since we're likely forking
            string memory localRpcUrl;
            try vm.envString("ANVIL_RPC_URL") returns (string memory url) {
                localRpcUrl = url;
            } catch {
                localRpcUrl = "http://localhost:8545";
            }

            activeNetworkConfig = NetworkConfig({
                wethAddress: 0x4200000000000000000000000000000000000006, // Base WETH
                uniswapV3Factory: 0x33128a8fC17869897dcE68Ed026d694621f6FDfD, // Base Uniswap V3 Factory
                uniswapPositionManager: 0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1, // ✅ Correct Base Position Manager for anvil
                uniswapSwapRouter: 0x2626664c2603336E57B271c5C0b26F421741e481, // ✅ Base Universal Router for anvil
                uniswapQuoter: 0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a, // ✅ Base Quoter V2 for anvil
                sushiswapRouter: 0x6BDED42c6DA8FBf0d2bA55B2fa120C5e0c8D7891, // ✅ Correct Base Sushiswap Router
                aerodromeRouter: 0x6Cb442acF35158D5eDa88fe602221b67B400Be3E, // Base Aerodrome Router
                aerodromeFactory: 0x420DD381b31aEf6683db6B902084cB0FFECe40Da, // ✅ Base Aerodrome Factory for anvil
                // dexSetupWallet: vm.envAddress("ANVIL_DEX_SETUP_WALLET"), // DEPRECATED: DEX setup wallet is now always deployer
                chainlinkEthUsdPriceFeed: 0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70, // Use mainnet feed for anvil
                deployerMinBalance: 0.001 ether,
                deploymentRpcUrl: localRpcUrl,
                monitoringRpcUrl: localRpcUrl,
                chainId: LOCAL_CHAIN_ID,
                networkName: "Anvil Local"
            });
        } else {
            revert MemerDeployConfig__InvalidEnvironment();
        }

        // Set DEX configuration (same for all environments)
        // NOTE: Using ASYMMETRIC range [-887220, 217000] for Uniswap V3
        // Current tick ~194024 sits at 98% from bottom → holds ~99% MEMER
        // Target ratio: 320M MEMER / 1.2 ETH = 266,666,667 MEMER per ETH
        // Aerodrome must match: 80M MEMER / 0.3 ETH = 266,666,667 MEMER per ETH
        activeDEXConfig = DEXConfig({
            uniswapAllocation: 320_000_000, // 320M MEMER tokens (asymmetric range: 98-99% utilization)
            sushiswapAllocation: 0, // 0 MEMER tokens (disabled)
            aerodromeAllocation: 80_000_000, // 80M MEMER tokens (matches Uniswap V3 ratio exactly)
            lpLockDuration: 180 days, // 6 months - DEPRECATED: Use unlock schedule instead
            uniswapEthAmount: 1.2 ether, // 1.2 ETH for Uniswap
            sushiswapEthAmount: 0 ether, // 0 ETH for Sushiswap
            aerodromeEthAmount: 0.3 ether, // 0.3 ETH for Aerodrome
            // LP Token Locker Unlock Schedule Configuration
            firstUnlockDelay: 150 days, // 5 months from deployment
            secondUnlockDelay: 180 days, // 6 months from deployment
            firstUnlockPercentage: 2500 // 25% (2500 basis points)
        });
    }

    function _deployMockContract(string memory name) private pure returns (address) {
        // Mock deployment logic - in real implementation, deploy actual mock contracts
        return address(uint160(uint256(keccak256(abi.encodePacked(name)))));
    }

    function _stringEqual(string memory a, string memory b) private pure returns (bool) {
        return keccak256(abi.encodePacked(a)) == keccak256(abi.encodePacked(b));
    }

    /* Getter Functions */
    function getActiveEnvironment() external view returns (string memory) {
        return activeEnvironment;
    }

    function getNetworkConfig() external view returns (NetworkConfig memory) {
        return activeNetworkConfig;
    }

    function getDEXConfig() external view returns (DEXConfig memory) {
        return activeDEXConfig;
    }

    // Individual getters for convenience
    function getWethAddress() external view returns (address) {
        return activeNetworkConfig.wethAddress;
    }

    function getUniswapV3Factory() external view returns (address) {
        return activeNetworkConfig.uniswapV3Factory;
    }

    function getSushiswapRouter() external view returns (address) {
        return activeNetworkConfig.sushiswapRouter;
    }

    function getAerodromeRouter() external view returns (address) {
        return activeNetworkConfig.aerodromeRouter;
    }

    function getAerodromeFactory() external view returns (address) {
        return activeNetworkConfig.aerodromeFactory;
    }

    function getDeployerMinBalance() external view returns (uint256) {
        return activeNetworkConfig.deployerMinBalance;
    }

    function getRpcUrl() external view returns (string memory) {
        return activeNetworkConfig.deploymentRpcUrl;
    }

    function getDeploymentRpcUrl() external view returns (string memory) {
        return activeNetworkConfig.deploymentRpcUrl;
    }

    function getMonitoringRpcUrl() external view returns (string memory) {
        return activeNetworkConfig.monitoringRpcUrl;
    }

    // DEPRECATED: DEX setup wallet is now always the deployer (msg.sender)
    // function getDexSetupWallet() external view returns (address) {
    //     return activeNetworkConfig.dexSetupWallet;
    // }

    function getChainlinkEthUsdPriceFeed() external view returns (address) {
        return activeNetworkConfig.chainlinkEthUsdPriceFeed;
    }

    function getUniswapSwapRouter() external view returns (address) {
        return activeNetworkConfig.uniswapSwapRouter;
    }

    function getUniswapQuoter() external view returns (address) {
        return activeNetworkConfig.uniswapQuoter;
    }
}
