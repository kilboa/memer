// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {MemerDeployConfig} from "./MemerDeployConfig.s.sol";
import {MemerTransparency} from "../src/MemerTransparency.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";

/**
 * @title MemerTransparencyDeploy
 * @notice Deploys MemerTransparency contract for addressing automated scanner false positives
 * @dev Simple deployment script - MemerTransparency is a read-only information contract
 */
contract MemerTransparencyDeploy is Script {
    /* Error Codes */
    error TransparencyDeploy__InvalidMemerCoreAddress();
    error TransparencyDeploy__InvalidMemerControllerAddress();
    error TransparencyDeploy__InvalidMemerFeaturesAddress();
    error TransparencyDeploy__DeploymentFailed(string contractName);
    error TransparencyDeploy__VerificationFailed(string reason);
    error TransparencyDeploy__EmergencyStop();
    error TransparencyDeploy__InvalidChainId(uint256 chainId);
    error TransparencyDeploy__InsufficientDeployerBalance();
    error TransparencyDeploy__ContractNotDeployed(string contractName);

    /* State Variables */
    MemerDeployConfig public deployConfig;
    address public transparency;
    address public i_memerCore;
    address public i_memerController;
    address public i_memerFeatures;

    /* Events */
    event ContractDeployed(string name, address addr);
    event CheckpointReached(string checkpoint);

    /* Modifiers */
    modifier withCheckpoint(string memory checkpointName) {
        if (vm.envOr("ENABLE_CHECKPOINTS", false)) {
            console.log("\n=== Checkpoint:", checkpointName, "===");
            emit CheckpointReached(checkpointName);
            vm.pauseGasMetering();
        }
        _;
    }

    constructor() {
        deployConfig = new MemerDeployConfig();
    }

    function run() external returns (address) {
        // Emergency stop check
        if (vm.envOr("EMERGENCY_STOP", false)) revert TransparencyDeploy__EmergencyStop();

        return _runImplementation();
    }

    function run(address memerCore, address memerController, address memerFeatures) external returns (address) {
        // Set the addresses
        if (memerCore == address(0)) revert TransparencyDeploy__InvalidMemerCoreAddress();
        if (memerController == address(0)) revert TransparencyDeploy__InvalidMemerControllerAddress();
        if (memerFeatures == address(0)) revert TransparencyDeploy__InvalidMemerFeaturesAddress();

        i_memerCore = memerCore;
        i_memerController = memerController;
        i_memerFeatures = memerFeatures;

        // Emergency stop check
        if (vm.envOr("EMERGENCY_STOP", false)) revert TransparencyDeploy__EmergencyStop();

        return _runImplementation();
    }

    function _runImplementation() private returns (address) {
        // Initialize deployment state management
        DeploymentStateManagerEnv.initializePhaseState(vm, "Transparency", "MemerTransparencyDeploy");

        // Set total steps for this script
        DeploymentStateManagerEnv.setTotalSteps(vm, "MemerTransparencyDeploy", 6);

        // If addresses are not set, try to read from environment variables
        if (i_memerCore == address(0)) {
            try vm.envAddress("MEMER_CORE_ADDRESS") returns (address core) {
                i_memerCore = core;
            } catch {
                // Try alternative name
                try vm.envAddress("MEMER_TOKEN") returns (address token) {
                    i_memerCore = token;
                } catch {
                    revert TransparencyDeploy__InvalidMemerCoreAddress();
                }
            }
        }

        if (i_memerController == address(0)) {
            try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controller) {
                i_memerController = controller;
            } catch {
                revert TransparencyDeploy__InvalidMemerControllerAddress();
            }
        }

        if (i_memerFeatures == address(0)) {
            try vm.envAddress("MEMER_FEATURES_ADDRESS") returns (address features) {
                i_memerFeatures = features;
            } catch {
                revert TransparencyDeploy__InvalidMemerFeaturesAddress();
            }
        }

        // Step 1: Validate prerequisites before deployment
        DeploymentStateManagerEnv.updateStep(vm, "MemerTransparencyDeploy", 1, 6, "Validating deployment prerequisites");
        _validatePrerequisites();

        // Get deployment wallet
        address deployer = _getDeployer();

        vm.startBroadcast(deployer);

        // Step 2: Deploy transparency contract
        DeploymentStateManagerEnv.updateStep(
            vm, "MemerTransparencyDeploy", 2, 6, "Deploying MemerTransparency contract"
        );
        _deployTransparencyContract();
        DeploymentStateManagerEnv.markContractDeployed(vm, "MemerTransparencyDeploy", "memerTransparency", transparency);

        vm.stopBroadcast();

        // Step 3: Verify deployment
        DeploymentStateManagerEnv.updateStep(vm, "MemerTransparencyDeploy", 3, 6, "Verifying deployment integrity");
        _verifyDeployment();

        // Step 4: Test transparency functions
        DeploymentStateManagerEnv.updateStep(vm, "MemerTransparencyDeploy", 4, 6, "Testing transparency functions");
        _testTransparencyFunctions();

        // Step 5: Write deployment details to file
        DeploymentStateManagerEnv.updateStep(vm, "MemerTransparencyDeploy", 5, 6, "Writing deployment details to file");
        _writeDeploymentDetails();

        // Step 6: Mark script as complete
        DeploymentStateManagerEnv.updateStep(vm, "MemerTransparencyDeploy", 6, 6, "Finalizing Transparency deployment");
        DeploymentStateManagerEnv.markScriptComplete(vm, "MemerTransparencyDeploy");

        console.log("\n=== TRANSPARENCY CONTRACT DEPLOYMENT COMPLETE ===");
        console.log("MemerTransparency deployed at:", transparency);
        console.log("Next steps:");
        console.log("1. Verify contract on Basescan");
        console.log("2. Test all transparency functions on Basescan");
        console.log("3. Proceed with GitHub transparency implementation");

        return transparency;
    }

    function _getDeployer() private view returns (address) {
        if (vm.envOr("USE_HARDWARE_WALLET", false)) {
            return vm.envAddress(vm.envString("ACTIVE_WALLET"));
        } else {
            // For private key deployment, use msg.sender which is set by forge script
            return msg.sender;
        }
    }

    function _deployTransparencyContract() private withCheckpoint("Transparency Contract") {
        // Deploy the transparency contract with the required addresses
        MemerTransparency transparencyContract = new MemerTransparency(i_memerCore, i_memerController, i_memerFeatures);
        transparency = address(transparencyContract);

        console.log("=== MemerTransparency Contract Deployed ===");
        console.log("Address:", transparency);
        console.log("MemerCore:", i_memerCore);
        console.log("MemerController:", i_memerController);
        console.log("MemerFeatures:", i_memerFeatures);

        emit ContractDeployed("MemerTransparency", transparency);
    }

    function _verifyDeployment() private view {
        console.log("\n=== VERIFYING TRANSPARENCY DEPLOYMENT ===");

        // Verify transparency contract
        if (transparency == address(0)) {
            revert TransparencyDeploy__DeploymentFailed("MemerTransparency");
        }

        if (transparency.code.length == 0) {
            revert TransparencyDeploy__DeploymentFailed("MemerTransparency has no code");
        }

        console.log("MemerTransparency contract deployed at:", transparency);

        // Verify the contract has the correct addresses stored
        MemerTransparency transparencyContract = MemerTransparency(transparency);

        address storedCore = address(transparencyContract.memerCore());
        address storedController = address(transparencyContract.memerController());
        address storedFeatures = address(transparencyContract.memerFeatures());

        if (storedCore != i_memerCore) {
            revert TransparencyDeploy__VerificationFailed("MemerCore address mismatch");
        }
        if (storedController != i_memerController) {
            revert TransparencyDeploy__VerificationFailed("MemerController address mismatch");
        }
        if (storedFeatures != i_memerFeatures) {
            revert TransparencyDeploy__VerificationFailed("MemerFeatures address mismatch");
        }

        console.log("Address verification passed");
        console.log("Transparency deployment verification completed successfully");
    }

    function _testTransparencyFunctions() private {
        console.log("\n=== TESTING TRANSPARENCY FUNCTIONS ===");

        MemerTransparency transparencyContract = MemerTransparency(transparency);

        // Test getHoneypotStatus
        try transparencyContract.getHoneypotStatus() returns (bool isHoneypot, string memory explanation) {
            console.log("getHoneypotStatus():");
            console.log("  isHoneypot:", isHoneypot);
            console.log("  Explanation length:", bytes(explanation).length);
        } catch {
            console.log("ERROR: getHoneypotStatus() failed");
        }

        // Test getVerificationLinks
        try transparencyContract.getVerificationLinks() returns (
            string memory githubRepo,
            string memory basescanContract,
            string memory documentationSite,
            string memory securityDocs
        ) {
            console.log("getVerificationLinks():");
            console.log("  GitHub:", githubRepo);
            console.log("  Basescan:", basescanContract);
            console.log("  Docs:", documentationSite);
            console.log("  Security:", securityDocs);
        } catch {
            console.log("ERROR: getVerificationLinks() failed");
        }

        console.log("Function testing completed");
    }

    function _writeDeploymentDetails() private {
        console.log("\n=== Writing Deployment Details ===");
        console.log("Chain ID:", block.chainid);

        // Create JSON string with deployment details
        string memory json = _generateDeploymentJson();
        console.log("Generated JSON length:", bytes(json).length);

        // Write transparency details file
        _writeTransparencyDetailsFile(json);

        console.log("Deployment details written successfully");
    }

    function _writeTransparencyDetailsFile(string memory json) private {
        // Define the output file path
        string memory deploymentsFileName =
            string(abi.encodePacked("deployments/transparency-details-", vm.toString(block.chainid), ".json"));
        console.log("Transparency file path:", deploymentsFileName);

        // Write JSON to file
        vm.writeJson(json, deploymentsFileName);
        console.log("Successfully wrote transparency details file");
        console.log("Shell script will merge this with main deployment file");
    }

    function _generateDeploymentJson() private view returns (string memory) {
        // Build JSON string for transparency contract
        string memory json = "{\n";
        json = string(abi.encodePacked(json, '  "transparency": {\n'));
        json = string(abi.encodePacked(json, '    "memerTransparency": {\n'));
        json = string(abi.encodePacked(json, '      "addressForUI": "', _toAddressString(transparency), '",\n'));
        json = string(abi.encodePacked(json, '      "addressForABI": "', _toAddressString(transparency), '",\n'));
        json = string(abi.encodePacked(json, '      "abi": "MemerTransparency",\n'));
        json = string(abi.encodePacked(json, '      "purpose": "Scanner flag transparency and verification",\n'));
        json = string(abi.encodePacked(json, '      "memerCore": "', _toAddressString(i_memerCore), '",\n'));
        json = string(abi.encodePacked(json, '      "memerController": "', _toAddressString(i_memerController), '",\n'));
        json = string(abi.encodePacked(json, '      "memerFeatures": "', _toAddressString(i_memerFeatures), '"\n'));
        json = string(abi.encodePacked(json, "    }\n"));
        json = string(abi.encodePacked(json, "  }\n"));
        json = string(abi.encodePacked(json, "}"));

        return json;
    }

    function _toAddressString(address addr) private pure returns (string memory) {
        return vm.toString(addr);
    }

    function _validatePrerequisites() private view {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (
            chainId != 8453 // Base Mainnet
                && chainId != 84532 // Base Sepolia
                && chainId != 31337 // Anvil and Anvil Forked
        ) {
            revert TransparencyDeploy__InvalidChainId(chainId);
        }

        // Get deployer and check balance
        address deployer = _getDeployer();
        if (deployer.balance < 0.01 ether) {
            revert TransparencyDeploy__InsufficientDeployerBalance();
        }

        // Validate required contract addresses are set
        if (i_memerCore == address(0)) {
            revert TransparencyDeploy__InvalidMemerCoreAddress();
        }
        if (i_memerController == address(0)) {
            revert TransparencyDeploy__InvalidMemerControllerAddress();
        }
        if (i_memerFeatures == address(0)) {
            revert TransparencyDeploy__InvalidMemerFeaturesAddress();
        }

        // Validate contracts are deployed
        if (i_memerCore.code.length == 0) {
            revert TransparencyDeploy__ContractNotDeployed("MemerCore");
        }
        if (i_memerController.code.length == 0) {
            revert TransparencyDeploy__ContractNotDeployed("MemerController");
        }
        if (i_memerFeatures.code.length == 0) {
            revert TransparencyDeploy__ContractNotDeployed("MemerFeatures");
        }

        console.log("Prerequisites validated");
        console.log("  Chain ID:", chainId);
        console.log("  Deployer:", deployer);
        console.log("  Deployer Balance:", deployer.balance / 1e18, "ETH");
        console.log("  MemerCore:", i_memerCore);
        console.log("  MemerController:", i_memerController);
        console.log("  MemerFeatures:", i_memerFeatures);
    }

    // Getter function
    function getTransparencyAddress() external view returns (address) {
        return transparency;
    }
}
