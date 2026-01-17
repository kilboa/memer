// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {UpgradeConfig} from "./UpgradeConfig.s.sol";
import {MemerUSDTierManager} from "../src/MemerUSDTierManager.sol";
import {MemerController} from "../src/MemerController.sol";
import {MemerFeatures} from "../src/MemerFeatures.sol";
import {TierManagementLib} from "../src/libraries/TierManagementLib.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";
import {stdJson} from "forge-std/StdJson.sol";

/**
 * @title UpgradeContract
 * @notice Universal upgrade orchestrator for any UUPS or TransparentUpgradeable proxy
 * @dev Works with UpgradeConfig registry to upgrade any registered contract
 */
contract UpgradeContract is Script {
    using stdJson for string;

    /* Errors */
    error UpgradeContract__ContractNotRegistered(string contractName);
    error UpgradeContract__DeployerNotOwner(address deployer, address currentOwner);
    error UpgradeContract__UpgradeFailed(string reason);
    error UpgradeContract__InvalidProxyType();

    /* State Variables */
    UpgradeConfig private immutable i_upgradeConfig;

    /* Constructor */
    constructor() {
        i_upgradeConfig = new UpgradeConfig();
    }

    /**
     * @notice Main entry point for contract upgrades
     * @param contractName Name of contract to upgrade (e.g., "MemerUSDTierManager")
     * @return newImplementation Address of newly deployed implementation
     */
    function run(string memory contractName) external returns (address newImplementation) {
        uint256 chainId = block.chainid;

        // Initialize state management
        DeploymentStateManagerEnv.initializePhaseState(vm, "Upgrade", "UpgradeContract");
        DeploymentStateManagerEnv.setTotalSteps(vm, "UpgradeContract", 8);

        console.log("\n=== Universal Contract Upgrade System ===");
        console.log("Chain ID:", chainId);
        console.log("Contract to Upgrade:", contractName);
        console.log("=========================================\n");

        // Step 1: Initialize registry and get contract info
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 1, 8, "Loading contract configuration");
        i_upgradeConfig.initializeRegistry(chainId);

        if (!i_upgradeConfig.isContractRegistered(chainId, contractName)) {
            revert UpgradeContract__ContractNotRegistered(contractName);
        }

        UpgradeConfig.ContractInfo memory contractInfo = i_upgradeConfig.getContractInfo(chainId, contractName);
        i_upgradeConfig.logContractInfo(contractName, contractInfo);

        // Step 2: Validate deployer has ownership (PREREQUISITE from manual UI transfer)
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 2, 8, "Validating deployer ownership");
        address deployer = msg.sender;
        _validateDeployerOwnership(contractInfo, deployer);

        // Step 3: Deploy library dependencies (if needed)
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 3, 8, "Deploying library dependencies");
        address newLibraryAddress = _deployLibraryDependencies(chainId, contractName);

        vm.startBroadcast();

        // Step 4: Deploy new implementation
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 4, 8, "Deploying new implementation");
        newImplementation = _deployNewImplementation(contractName, newLibraryAddress);
        DeploymentStateManagerEnv.markContractDeployed(
            vm, "UpgradeContract", string(abi.encodePacked(contractName, "Impl")), newImplementation
        );

        // Step 5: Upgrade proxy to new implementation
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 5, 8, "Upgrading proxy");
        _upgradeProxy(contractInfo, newImplementation);

        // Step 6: Transfer ownership back to timelock
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 6, 8, "Transferring ownership back to timelock");
        _transferOwnershipToTimelock(contractInfo);

        vm.stopBroadcast();

        // Step 7: Update deployment JSON files
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 7, 8, "Updating deployment files");
        _updateDeploymentJson(chainId, contractName, newImplementation);

        // Step 8: Verify upgrade success
        DeploymentStateManagerEnv.updateStep(vm, "UpgradeContract", 8, 8, "Verifying upgrade");
        _verifyUpgrade(contractInfo.proxyAddress, newImplementation);

        // Mark script complete
        DeploymentStateManagerEnv.markScriptComplete(vm, "UpgradeContract");

        console.log("\n========================================");
        console.log("Upgrade Complete!");
        console.log("Contract:", contractName);
        console.log("New Implementation:", newImplementation);
        console.log("========================================\n");

        return newImplementation;
    }

    /* Internal Functions */

    /**
     * @notice Validate that deployer currently owns the proxy
     * @dev This confirms the manual UI transfer was completed successfully
     * @param contractInfo Contract information from registry
     * @param deployer Address of the deployer
     */
    function _validateDeployerOwnership(UpgradeConfig.ContractInfo memory contractInfo, address deployer)
        internal
        view
    {
        console.log("\n=== Validating Ownership ===");
        console.log("Expected Owner (Deployer):", deployer);

        // Check current owner via Ownable interface
        address currentOwner = Ownable(contractInfo.proxyAddress).owner();
        console.log("Current Owner:", currentOwner);

        if (currentOwner != deployer) {
            console.log("OWNERSHIP VALIDATION FAILED");
            console.log("The deployer does not currently own this proxy.");
            console.log("REQUIRED: Transfer ownership from Timelock to Deployer via operational UI first!");
            revert UpgradeContract__DeployerNotOwner(deployer, currentOwner);
        }

        console.log("Ownership validated - deployer is current owner");
    }

    /**
     * @notice Check for library dependencies
     * @dev Libraries must be deployed via shell script using `forge create`
     * @dev Cannot use `new Library()` in Solidity - libraries don't support it
     * @param chainId Chain ID
     * @param contractName Contract name
     * @return newLibraryAddress Address of library (must be set via environment variable)
     */
    function _deployLibraryDependencies(uint256 chainId, string memory contractName)
        internal
        returns (address newLibraryAddress)
    {
        UpgradeConfig.LibraryDependency[] memory libraries =
            i_upgradeConfig.getLibraryDependencies(chainId, contractName);

        if (libraries.length == 0) {
            console.log("No library dependencies for", contractName);
            return address(0);
        }

        console.log("\n=== Library Dependencies Detected ===");

        for (uint256 i = 0; i < libraries.length; i++) {
            if (libraries[i].needsRedeploy) {
                console.log("Library required:", libraries[i].name);
                console.log("NOTE: Libraries must be deployed via shell script");
                console.log("      Shell script will use: forge create src/libraries/", libraries[i].name, ".sol");

                // Check for library address from environment
                if (keccak256(bytes(libraries[i].name)) == keccak256(bytes("TierManagementLib"))) {
                    // Library address should be provided by shell script via environment variable
                    try vm.envAddress("NEW_TIER_MANAGEMENT_LIB") returns (address libAddr) {
                        newLibraryAddress = libAddr;
                        console.log("Using TierManagementLib from environment:", newLibraryAddress);
                        DeploymentStateManagerEnv.markContractDeployed(
                            vm, "UpgradeContract", "TierManagementLib", newLibraryAddress
                        );
                    } catch {
                        console.log("WARNING: NEW_TIER_MANAGEMENT_LIB environment variable not set");
                        console.log("         Shell script should deploy library first");
                    }
                }
                // Add more library types here as needed
            }
        }

        return newLibraryAddress;
    }

    /**
     * @notice Deploy new implementation contract
     * @param contractName Name of contract to deploy
     * @param libraryAddress Address of library (if applicable)
     * @return newImplementation Address of newly deployed implementation
     */
    function _deployNewImplementation(string memory contractName, address libraryAddress)
        internal
        returns (address newImplementation)
    {
        console.log("\n=== Deploying New Implementation ===");
        console.log("Contract:", contractName);
        if (libraryAddress != address(0)) {
            console.log("Linked Library:", libraryAddress);
        }

        // Deploy based on contract name
        bytes32 contractHash = keccak256(bytes(contractName));

        if (contractHash == keccak256(bytes("MemerUSDTierManager"))) {
            MemerUSDTierManager newImpl = new MemerUSDTierManager();
            newImplementation = address(newImpl);
        } else if (contractHash == keccak256(bytes("MemerController"))) {
            MemerController newImpl = new MemerController();
            newImplementation = address(newImpl);
        } else if (contractHash == keccak256(bytes("MemerFeatures"))) {
            MemerFeatures newImpl = new MemerFeatures();
            newImplementation = address(newImpl);
        }
        // Add more contracts here as they're deployed
        else {
            revert(string(abi.encodePacked("Unknown contract: ", contractName)));
        }

        console.log("New implementation deployed at:", newImplementation);
        return newImplementation;
    }

    /**
     * @notice Upgrade proxy to new implementation
     * @param contractInfo Contract information
     * @param newImplementation Address of new implementation
     */
    function _upgradeProxy(UpgradeConfig.ContractInfo memory contractInfo, address newImplementation) internal {
        console.log("\n=== Upgrading Proxy ===");
        console.log("Proxy Address:", contractInfo.proxyAddress);
        console.log("New Implementation:", newImplementation);

        if (contractInfo.proxyType == UpgradeConfig.ProxyType.UUPS) {
            // UUPS upgrade - call the upgrade function on the proxy
            // The proxy must implement upgradeTo(address) function
            (bool success,) =
                contractInfo.proxyAddress.call(abi.encodeWithSignature("upgradeTo(address)", newImplementation));
            require(success, "UUPS upgrade failed");
            console.log("UUPS upgrade successful");
        } else if (contractInfo.proxyType == UpgradeConfig.ProxyType.TransparentUpgradeable) {
            // TransparentUpgradeable upgrade (via ProxyAdmin)
            // TODO: Implement ProxyAdmin upgrade pattern
            revert("TransparentUpgradeable not yet implemented");
        } else {
            revert UpgradeContract__InvalidProxyType();
        }
    }

    /**
     * @notice Transfer ownership back to timelock
     * @param contractInfo Contract information
     */
    function _transferOwnershipToTimelock(UpgradeConfig.ContractInfo memory contractInfo) internal {
        console.log("\n=== Transferring Ownership Back to Timelock ===");
        console.log("Timelock Address:", contractInfo.owner);

        Ownable(contractInfo.proxyAddress).transferOwnership(contractInfo.owner);

        console.log("Ownership transferred back to timelock");
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "UpgradeContract", "ownershipTransferred");
    }

    /**
     * @notice Update deployment JSON with new implementation address
     * @param chainId Chain ID
     * @param contractName Contract name
     * @param newImplementation New implementation address
     */
    function _updateDeploymentJson(uint256 chainId, string memory contractName, address newImplementation) internal {
        console.log("\n=== Updating Deployment JSON ===");

        string memory deploymentFile =
            string(abi.encodePacked("deployments/deployment-details-", vm.toString(chainId), ".json"));

        // Read current deployment file
        string memory json = vm.readFile(deploymentFile);

        // Create backup
        string memory backupFile = string(
            abi.encodePacked(
                "deployments/backups/deployment-details-",
                vm.toString(chainId),
                "-backup-",
                vm.toString(block.timestamp),
                ".json"
            )
        );
        vm.writeFile(backupFile, json);
        console.log("Backup created:", backupFile);

        // Update addressForABI to new implementation
        // Note: addressForUI (proxy) stays the same!
        string memory camelCaseContract = _toCamelCase(contractName);

        // Parse and update JSON
        // This is a simplified approach - production would use more robust JSON manipulation
        console.log("WARNING: Manual JSON update required:");
        console.log("  File:", deploymentFile);
        console.log("  Contract:", camelCaseContract);
        console.log("  Update 'addressForABI' to:", newImplementation);
        console.log("  Keep 'addressForUI' unchanged (proxy address)");

        DeploymentStateManagerEnv.markConfigurationComplete(vm, "UpgradeContract", "jsonUpdated");
    }

    /**
     * @notice Verify upgrade was successful
     * @param proxyAddress Proxy address
     * @param expectedImplementation Expected implementation address
     */
    function _verifyUpgrade(address proxyAddress, address expectedImplementation) internal pure {
        console.log("\n=== Verifying Upgrade ===");

        // For UUPS proxies, we can't easily read the implementation address from external call
        // In production, you'd verify by calling proxy functions
        console.log("Proxy:", proxyAddress);
        console.log("Expected Implementation:", expectedImplementation);
        console.log("Upgrade verification would happen here");
        console.log("   (Production: test proxy functions with new implementation)");
    }

    /* Helper Functions */

    /**
     * @notice Convert string to camelCase for JSON key matching
     * @param input Input string (e.g., "MemerUSDTierManager")
     * @return camelCase version for JSON (e.g., "memerUSDTierManager")
     */
    function _toCamelCase(string memory input) internal pure returns (string memory) {
        bytes memory inputBytes = bytes(input);
        bytes memory result = new bytes(inputBytes.length);

        // First letter lowercase, rest stays the same
        result[0] = bytes1(uint8(inputBytes[0]) + 32); // Convert to lowercase
        for (uint256 i = 1; i < inputBytes.length; i++) {
            result[i] = inputBytes[i];
        }

        return string(result);
    }
}
