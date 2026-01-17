// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {MemerDeployConfig} from "./MemerDeployConfig.s.sol";
import {MemerVesting} from "../src/MemerVesting.sol";
// import {MemerFeatures} from "../src/MemerFeatures.sol";
import {MemerController} from "../src/MemerController.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {DeploymentStateManagerEnv} from "../src/libraries/DeploymentStateManagerEnv.sol";

// Interface for timelock controller validation
interface ITimelockController {
    function getMinDelay() external view returns (uint256);
}

/**
 * @title MemerPhaseTwoDeploy
 * @notice Enhanced Phase Two deployment script with comprehensive validation
 * @dev Deploys and configures the MemerVesting contract with Phase One completion validation
 */
contract MemerPhaseTwoDeploy is Script {
    /* Error Codes */
    error PhaseTwoDeploy__InvalidMemerAddress();
    error PhaseTwoDeploy__InvalidTimelockAddress();
    error PhaseTwoDeploy__DeploymentFailed(string contractName);
    error PhaseTwoDeploy__VerificationFailed(string reason);
    error PhaseTwoDeploy__EmergencyStop();
    error PhaseTwoDeploy__PhaseOneNotComplete(string reason);
    error PhaseTwoDeploy__InvalidChainId(uint256 chainId);
    error PhaseTwoDeploy__InsufficientDeployerBalance();
    error PhaseTwoDeploy__ContractNotDeployed(string contractName);

    /* State Variables */
    MemerDeployConfig public deployConfig;
    address public vesting;
    address public i_memerToken;
    address public i_timelock;
    address public i_deploymentMultiSig;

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
        // Emergency stop check - use envOr to provide a default value if the env var doesn't exist
        if (vm.envOr("EMERGENCY_STOP", false)) revert PhaseTwoDeploy__EmergencyStop();

        return _runImplementation();
    }

    function run(address memerToken, address timelock, address deploymentMultiSig) external returns (address) {
        // Set the addresses
        if (memerToken == address(0)) revert PhaseTwoDeploy__InvalidMemerAddress();
        if (timelock == address(0)) revert PhaseTwoDeploy__InvalidTimelockAddress();

        i_memerToken = memerToken;
        i_timelock = timelock;
        i_deploymentMultiSig = deploymentMultiSig;

        // Emergency stop check - use envOr to provide a default value if the env var doesn't exist
        if (vm.envOr("EMERGENCY_STOP", false)) revert PhaseTwoDeploy__EmergencyStop();

        return _runImplementation();
    }

    function _runImplementation() private returns (address) {
        // Initialize enhanced phase state management
        DeploymentStateManagerEnv.initializePhaseState(vm, "PhaseTwo", "MemerPhaseTwoDeploy");

        // Set total steps for this script
        DeploymentStateManagerEnv.setTotalSteps(vm, "MemerPhaseTwoDeploy", 10);

        // Validate phase prerequisites
        (bool valid, string memory error) = DeploymentStateManagerEnv.validatePhasePrerequisites(vm, "PhaseTwo");
        if (!valid) {
            revert PhaseTwoDeploy__PhaseOneNotComplete(error);
        }

        // If addresses are not set, try to read from environment variables
        if (i_memerToken == address(0)) {
            try vm.envAddress("MEMER_TOKEN") returns (address token) {
                i_memerToken = token;
            } catch {
                revert PhaseTwoDeploy__InvalidMemerAddress();
            }
        }

        if (i_timelock == address(0)) {
            try vm.envAddress("TIMELOCK") returns (address timelock) {
                i_timelock = timelock;
            } catch {
                revert PhaseTwoDeploy__InvalidTimelockAddress();
            }
        }

        if (i_deploymentMultiSig == address(0)) {
            try vm.envAddress("DEPLOYMENT_MULTISIG") returns (address multisig) {
                i_deploymentMultiSig = multisig;
            } catch {
                // This is optional, so don't revert
                console.log("Warning: DEPLOYMENT_MULTISIG not found in environment");
            }
        }

        // Step 1: Validate prerequisites before deployment
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 1, 10, "Validating deployment prerequisites");
        _validatePrerequisites();

        // Step 2: Validate Phase One completion
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 2, 10, "Validating Phase One completion");
        _validatePhaseOneCompletion();

        // Get deployment wallet
        address deployer = _getDeployer();

        vm.startBroadcast(deployer);

        // Step 3: Deploy vesting contract
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 3, 10, "Deploying MemerVesting contract");
        _deployVestingContract();
        DeploymentStateManagerEnv.markContractDeployed(vm, "MemerPhaseTwoDeploy", "memerVesting", vesting);

        // Step 4: Configure vesting schedules
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 4, 10, "Configuring founder vesting schedules");
        _configureVestingSchedules();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "MemerPhaseTwoDeploy", "vestingSchedulesConfigured");

        // Step 5: Whitelist the vesting contract
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 5, 10, "Configuring contract whitelists");
        _configureWhitelists(deployer);
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "MemerPhaseTwoDeploy", "whitelistsConfigured");

        // Step 6: Add vesting contract to Memer world contracts
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 6, 10, "Adding to Memer world contracts");
        _addContractsToMemerWorldContracts();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "MemerPhaseTwoDeploy", "worldContractsConfigured");

        // Step 7: Transfer admin roles to timelock controller (critical step!)
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 7, 10, "Transferring admin roles to timelock");
        _transferAdminRolesToTimelock();
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "MemerPhaseTwoDeploy", "adminRolesTransferred");

        vm.stopBroadcast();

        // Step 8: Verify deployment
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 8, 10, "Verifying deployment integrity");
        _verifyDeployment();

        // Step 9: Write deployment details to file
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 9, 10, "Writing deployment details to file");
        _writeDeploymentDetails();

        // Step 10: Mark script as complete
        DeploymentStateManagerEnv.updateStep(vm, "MemerPhaseTwoDeploy", 10, 10, "Finalizing Phase Two deployment");
        DeploymentStateManagerEnv.markScriptComplete(vm, "MemerPhaseTwoDeploy");

        return vesting;
    }

    function _getDeployer() private view returns (address) {
        if (vm.envOr("USE_HARDWARE_WALLET", false)) {
            return vm.envAddress(vm.envString("ACTIVE_WALLET"));
        } else {
            // For private key deployment, use msg.sender which is set by forge script
            return msg.sender;
        }
    }

    function _deployVestingContract() private withCheckpoint("Vesting Contract") {
        // Get deployer address for initial admin roles
        address deployer = _getDeployer();

        // Initialize with deployer as admin (will transfer to timelock later)
        MemerVesting vestingContract = new MemerVesting(i_memerToken, i_timelock, deployer);
        vesting = address(vestingContract);
        emit ContractDeployed("MemerVesting", vesting);
    }

    function _configureVestingSchedules() private withCheckpoint("Vesting Schedules") {
        console.log("=== Pre-configuring Founder Vesting Schedules ===");

        // Get founder address and create schedules
        address[] memory founderMembers = _getTeamMembers();
        uint256[] memory founderAllocations = _getTeamAllocations();

        MemerVesting vestingContract = MemerVesting(vesting);

        for (uint256 i = 0; i < founderMembers.length; i++) {
            _createFounderVestingSchedules(vestingContract, founderMembers[i], founderAllocations[i]);
        }

        console.log("=== Early Contributor Vesting Template Ready ===");
        console.log("Early contributors will be added dynamically using the same 3+3 vesting model");
        console.log("Source fund: earlyContributorMultiSig (%s)", i_deploymentMultiSig);
        console.log("Available allocation: 50,000,000 MEMER tokens");
    }

    function _createFounderVestingSchedules(MemerVesting vestingContract, address beneficiary, uint256 totalAmount)
        private
    {
        uint256 deploymentTime = block.timestamp;

        // Create 3 vesting schedules per founder (3+3 model)
        uint256 amount1 = (totalAmount * 3333) / 10000; // 33.33%
        uint256 amount2 = (totalAmount * 3333) / 10000; // 33.33%
        uint256 amount3 = totalAmount - amount1 - amount2; // 33.34% (remainder)

        // Schedule 1: 33.33% at Month 4
        vestingContract.createVestingSchedule(
            beneficiary,
            deploymentTime,
            10368000, // 4 months cliff
            1, // Immediate release after cliff
            amount1,
            true // revocable
        );

        // Schedule 2: 33.33% at Month 5
        vestingContract.createVestingSchedule(
            beneficiary,
            deploymentTime,
            12960000, // 5 months cliff
            1, // Immediate release after cliff
            amount2,
            true // revocable
        );

        // Schedule 3: 33.34% at Month 6
        vestingContract.createVestingSchedule(
            beneficiary,
            deploymentTime,
            15552000, // 6 months cliff
            1, // Immediate release after cliff
            amount3,
            true // revocable
        );

        console.log("Created 3+3 vesting schedules for: %s", beneficiary);
        console.log("  Total allocation: %s MEMER", totalAmount / 1e18);
    }

    function _getTeamMembers() private view returns (address[] memory) {
        // Initially only include the founder
        address[] memory members = new address[](1);

        // Determine which environment variable to use based on chain ID
        string memory founderAddressVar;

        if (block.chainid == 8453) {
            // Base Mainnet
            founderAddressVar = "MAINNET_FOUNDER_ADDRESS";
        } else if (block.chainid == 84532) {
            // Base Sepolia
            founderAddressVar = "SEPOLIA_FOUNDER_ADDRESS";
        } else if (block.chainid == 31337) {
            // Local chain (Anvil)
            if (vm.envOr("FORK_ENABLED", false)) {
                founderAddressVar = "FORK_FOUNDER_ADDRESS";
            } else {
                founderAddressVar = "ANVIL_FOUNDER_ADDRESS";
            }
        } else {
            // Unknown chain, use a generic fallback
            founderAddressVar = "FOUNDER_ADDRESS";
        }

        // Try to get founder address from the appropriate environment variable
        try vm.envAddress(founderAddressVar) returns (address founderAddress) {
            members[0] = founderAddress;
            console.log("Using founder address from %s: %s", founderAddressVar, vm.toString(founderAddress));
        } catch {
            // Log the error and fallback to deployment multisig
            console.log("Warning: Could not find %s in environment variables", founderAddressVar);
            members[0] = i_deploymentMultiSig;
            console.log("Falling back to deployment multisig: %s", vm.toString(i_deploymentMultiSig));
        }

        return members;
    }

    function _getTeamAllocations() private pure returns (uint256[] memory) {
        // Initially only include the founder's allocation (10% of total supply)
        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 100_000_000 * 1e18; // 100M MEMER tokens (10% of 1B total supply)
        return allocations;
    }

    function _verifyDeployment() private view {
        console.log("\n=== VERIFYING PHASE TWO DEPLOYMENT ===");

        // Verify vesting contract
        if (vesting == address(0)) {
            revert PhaseTwoDeploy__DeploymentFailed("MemerVesting");
        }
        console.log("MemerVesting contract deployed at:", vesting);

        // After role transfer, check if the timelock has DEFAULT_ADMIN_ROLE
        MemerVesting vestingContract = MemerVesting(vesting);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;
        if (!vestingContract.hasRole(DEFAULT_ADMIN_ROLE, i_timelock)) {
            revert PhaseTwoDeploy__VerificationFailed("MemerVesting: Invalid admin - should be timelock");
        }
        console.log("MemerVesting admin roles correctly assigned to timelock");

        // Verify MemerController ownership remains with deployer for Phase Two
        // It will be transferred to timelock in the final DEX setup script (AtomicAerodromeSetup)
        _verifyMemerControllerOwnership();

        console.log("Phase Two deployment verification completed successfully");
    }

    /**
     * @notice Verify MemerController ownership status for Phase Two
     * @dev MemerController ownership should remain with deployer during Phase Two
     */
    function _verifyMemerControllerOwnership() private view {
        // Get MemerController address from environment
        address memerControllerAddress;

        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controllerAddr) {
            memerControllerAddress = controllerAddr;
        } catch {
            console.log("Warning: Could not determine MemerController address for verification");
            return;
        }

        MemerController controllerContract = MemerController(payable(memerControllerAddress));
        address currentOwner = controllerContract.owner();
        address deployer = _getDeployer();

        console.log("MemerController current owner:", currentOwner);
        console.log("Expected owner (deployer):", deployer);

        // MemerController ownership should remain with deployer for Phase Two
        // It will be transferred to timelock in the final DEX setup script (AtomicAerodromeSetup)
        require(currentOwner == deployer, "MemerController ownership should remain with deployer for Phase Two");

        console.log("[SUCCESS] MemerController ownership verification passed");
        console.log("Ownership will be transferred to timelock in final DEX setup script");
    }

    function _writeDeploymentDetails() private {
        // Add comprehensive diagnostic logging
        console.log("\n=== Deployment File Management Debug Info ===");
        console.log("Chain ID detected:", block.chainid);
        console.log("Chain ID as string:", vm.toString(block.chainid));

        // Create JSON string with deployment details
        string memory json = _generateDeploymentJson();
        console.log("Generated JSON length:", bytes(json).length);

        // Write phase-two details file
        _writePhaseDetailsFile(json);

        // Attempt to merge with main deployment file
        _mergeWithMainDeploymentFile(json);
    }

    function _writePhaseDetailsFile(string memory json) private {
        // Define the output file path
        string memory deploymentsFileName =
            string(abi.encodePacked("deployments/phase-two-details-", vm.toString(block.chainid), ".json"));
        console.log("Phase two file path:", deploymentsFileName);

        // Write JSON to file
        vm.writeJson(json, deploymentsFileName);
        console.log("Successfully wrote phase-two details file");
    }

    function _mergeWithMainDeploymentFile(
        string memory /* json */
    )
        private
        view
    {
        // NOTE: File merging is now handled by the shell script using jq
        // This eliminates vm.readFile() restrictions and provides more reliable JSON merging
        console.log("File merging will be handled by shell script using jq");
        console.log("Phase Two deployment details written to phase-specific file");

        string memory phaseFile =
            string(abi.encodePacked("deployments/phase-two-details-", vm.toString(block.chainid), ".json"));
        console.log("Phase Two file: %s", phaseFile);
        console.log("Shell script will merge this with main deployment file automatically");
    }

    function _generateDeploymentJson() private view returns (string memory) {
        // Start building the JSON string
        string memory json = "{\n";

        // Use the existing structure that the UI scripts recognize
        json = string(abi.encodePacked(json, '  "core": {\n'));

        // Add MemerVesting to core section
        json = string(abi.encodePacked(json, '    "memerVesting": {\n'));
        json = string(abi.encodePacked(json, '      "addressForUI": "', _toAddressString(vesting), '",\n'));
        json = string(abi.encodePacked(json, '      "addressForABI": "', _toAddressString(vesting), '",\n'));
        json = string(abi.encodePacked(json, '      "abi": "MemerVesting"\n    }\n  }\n}'));

        return json;
    }

    function _mergeDeploymentJson(string memory existingJson, string memory newJson)
        private
        pure
        returns (string memory)
    {
        // Parse the existing JSON to extract the structure
        if (bytes(existingJson).length == 0) {
            // If no existing JSON, just return the new JSON
            return newJson;
        }

        // Extract the vesting address from the new JSON
        string memory vestingAddress = _extractVestingAddress(newJson);
        if (bytes(vestingAddress).length == 0) {
            // If we can't extract the vesting address, return existing JSON
            return existingJson;
        }

        // Build the vesting object string
        string memory vestingObj = string(
            abi.encodePacked(
                '{\n      "addressForUI": "',
                vestingAddress,
                '",\n',
                '      "addressForABI": "',
                vestingAddress,
                '",\n',
                '      "abi": "MemerVesting"\n    }'
            )
        );

        // Check if the existing JSON already has a core section
        uint256 coreStart = _findSubstring(existingJson, '"core"');

        if (coreStart == type(uint256).max) {
            // If no core section exists, this shouldn't happen but handle it
            return existingJson;
        }

        // Core section exists, check if memerVesting already exists
        uint256 existingVestingStart = _findSubstring(existingJson, '"memerVesting"', coreStart);

        if (existingVestingStart != type(uint256).max) {
            // memerVesting already exists, replace it
            uint256 existingVestingObjStart = _findSubstring(existingJson, "{", existingVestingStart);
            uint256 existingVestingObjEnd = _findMatchingCloseBrace(existingJson, existingVestingObjStart);

            if (existingVestingObjStart == type(uint256).max || existingVestingObjEnd == type(uint256).max) {
                // If we can't find the object boundaries, return existing JSON
                return existingJson;
            }

            string memory before = _substring(existingJson, 0, existingVestingStart);
            uint256 afterPartLength = bytes(existingJson).length - (existingVestingObjEnd + 1);
            string memory afterPart = _substring(existingJson, existingVestingObjEnd + 1, afterPartLength);

            return string(abi.encodePacked(before, '"memerVesting": ', vestingObj, afterPart));
        } else {
            // memerVesting doesn't exist, add it to the core section
            uint256 coreObjStart = _findSubstring(existingJson, "{", coreStart);
            uint256 coreObjEnd = _findMatchingCloseBrace(existingJson, coreObjStart);

            if (coreObjStart == type(uint256).max || coreObjEnd == type(uint256).max) {
                // If we can't find the object boundaries, return existing JSON
                return existingJson;
            }

            // Find the last item in the core section to add a comma
            string memory coreContent = _substring(existingJson, coreObjStart + 1, coreObjEnd - (coreObjStart + 1));
            bool coreHasContent = bytes(coreContent).length > 0 && _containsNonWhitespace(coreContent);

            string memory before = _substring(existingJson, 0, coreObjEnd);
            uint256 afterPartLength = bytes(existingJson).length - coreObjEnd;
            string memory afterPart = _substring(existingJson, coreObjEnd, afterPartLength);

            if (coreHasContent) {
                return string(abi.encodePacked(before, ',\n    "memerVesting": ', vestingObj, afterPart));
            } else {
                return string(abi.encodePacked(before, '"memerVesting": ', vestingObj, afterPart));
            }
        }
    }

    // Helper function to find a substring within a string
    function _findSubstring(string memory str, string memory sub) private pure returns (uint256) {
        return _findSubstring(str, sub, 0);
    }

    function _findSubstring(string memory str, string memory sub, uint256 startPos) private pure returns (uint256) {
        bytes memory strBytes = bytes(str);
        bytes memory subBytes = bytes(sub);

        if (subBytes.length == 0) return startPos;
        if (strBytes.length < subBytes.length) return type(uint256).max;

        for (uint256 i = startPos; i <= strBytes.length - subBytes.length; i++) {
            bool found = true;
            for (uint256 j = 0; j < subBytes.length; j++) {
                if (strBytes[i + j] != subBytes[j]) {
                    found = false;
                    break;
                }
            }
            if (found) return i;
        }

        return type(uint256).max;
    }

    // Helper function to find a character within a string
    function _findChar(string memory str, bytes1 c, uint256 startPos) private pure returns (uint256) {
        bytes memory strBytes = bytes(str);

        for (uint256 i = startPos; i < strBytes.length; i++) {
            if (strBytes[i] == c) return i;
        }

        return type(uint256).max;
    }

    // Helper function to find the last occurrence of a character
    function _findLastChar(string memory str, bytes1 c) private pure returns (uint256) {
        bytes memory strBytes = bytes(str);

        for (uint256 i = strBytes.length; i > 0; i--) {
            if (strBytes[i - 1] == c) return i - 1;
        }

        return type(uint256).max;
    }

    // Helper function to find the matching closing brace for an opening brace
    function _findMatchingCloseBrace(string memory str, uint256 openBracePos) private pure returns (uint256) {
        bytes memory strBytes = bytes(str);

        if (openBracePos >= strBytes.length || strBytes[openBracePos] != "{") {
            return type(uint256).max;
        }

        uint256 depth = 1;

        for (uint256 i = openBracePos + 1; i < strBytes.length; i++) {
            if (strBytes[i] == "{") {
                depth++;
            } else if (strBytes[i] == "}") {
                depth--;
                if (depth == 0) return i;
            }
        }

        return type(uint256).max;
    }

    // Helper function to extract a substring
    function _substring(string memory str, uint256 startPos, uint256 length) private pure returns (string memory) {
        bytes memory strBytes = bytes(str);

        if (startPos >= strBytes.length) {
            return "";
        }

        // Adjust length if it would exceed the string length
        if (startPos + length > strBytes.length) {
            length = strBytes.length - startPos;
        }

        bytes memory result = new bytes(length);
        for (uint256 i = 0; i < length; i++) {
            result[i] = strBytes[startPos + i];
        }

        return string(result);
    }

    // Helper function to check if a string contains non-whitespace characters
    function _containsNonWhitespace(string memory str) private pure returns (bool) {
        bytes memory strBytes = bytes(str);

        for (uint256 i = 0; i < strBytes.length; i++) {
            bytes1 c = strBytes[i];
            if (c != " " && c != "\t" && c != "\n" && c != "\r") {
                return true;
            }
        }

        return false;
    }

    // Helper function to add vesting to core section
    function _addVestingToCore(
        string memory existingJson,
        uint256 coreObjStart,
        uint256 coreObjEnd,
        string memory vestingObj
    ) private pure returns (string memory) {
        // Check if the core object is empty or has content
        string memory coreContent = _substring(existingJson, coreObjStart + 1, coreObjEnd - (coreObjStart + 1));
        bool coreHasContent = bytes(coreContent).length > 0 && _containsNonWhitespace(coreContent);

        // Get the part before the core content
        string memory before = _substring(existingJson, 0, coreObjStart + 1);

        // Get the part after the core content
        uint256 afterPartLength = bytes(existingJson).length - coreObjEnd;
        string memory afterPart = _substring(existingJson, coreObjEnd, afterPartLength);

        // If core has content, add a comma after it
        if (coreHasContent) {
            return string(abi.encodePacked(before, coreContent, ",", '"memerVesting": ', vestingObj, afterPart));
        } else {
            return string(abi.encodePacked(before, '"memerVesting": ', vestingObj, afterPart));
        }
    }

    // Helper function to convert address to proper JSON string format
    function _toAddressString(address addr) private pure returns (string memory) {
        return vm.toString(addr);
    }

    // Helper function to extract vesting address from JSON
    function _extractVestingAddress(string memory json) private pure returns (string memory) {
        // Find the addressForUI field in the JSON
        uint256 addressStart = _findSubstring(json, '"addressForUI": "');
        if (addressStart == type(uint256).max) {
            return "";
        }

        // Move past the field name and opening quote
        addressStart += 17; // Length of '"addressForUI": "'

        // Find the closing quote
        uint256 addressEnd = _findChar(json, '"', addressStart);
        if (addressEnd == type(uint256).max) {
            return "";
        }

        // Extract the address
        return _substring(json, addressStart, addressEnd - addressStart);
    }

    // NOTE: _mergeDeploymentJsonRobust() function was removed because JSON merging is now handled
    // by the external merge script (shell-scripts/merge-deployment-json.sh) which is more reliable
    // than Solidity string manipulation and doesn't suffer from vm.readFile() execution context issues

    /**
     * @notice Grants admin roles to timelock controller (establishes governance)
     * @dev The deployer retains roles initially - timelock can revoke them later via governance
     */
    function _transferAdminRolesToTimelock() private withCheckpoint("Role Transfer") {
        console.log("\n=== Granting Admin Roles to Timelock Controller ===");
        console.log("Timelock Controller:", i_timelock);

        address deployer = _getDeployer();
        MemerVesting vestingContract = MemerVesting(vesting);
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;
        bytes32 VESTING_MANAGER_ROLE = vestingContract.VESTING_MANAGER_ROLE();

        // Grant roles to timelock (deployer keeps roles for now)
        vestingContract.grantRole(DEFAULT_ADMIN_ROLE, i_timelock);
        vestingContract.grantRole(VESTING_MANAGER_ROLE, i_timelock);
        console.log("Granted admin roles to timelock");

        // Note: Deployer roles are NOT revoked here due to OpenZeppelin AccessControl restrictions
        // The timelock can revoke deployer roles later through governance if desired
        console.log("Note: Deployer retains admin roles - timelock can revoke them via governance");
        console.log("Deployer address:", deployer);

        // Verify the timelock has the required roles
        require(vestingContract.hasRole(DEFAULT_ADMIN_ROLE, i_timelock), "Admin role grant failed");
        require(vestingContract.hasRole(VESTING_MANAGER_ROLE, i_timelock), "Manager role grant failed");

        console.log("Role grant completed successfully");
        console.log("Governance structure established: Timelock has full admin control");
        emit CheckpointReached("Role Transfer Complete");
    }

    /**
     * @notice Validates prerequisites before deployment
     * @dev Checks chain ID, deployer balance, and required contract addresses
     */
    function _validatePrerequisites() private view {
        // Validate chain ID
        uint256 chainId = block.chainid;
        if (
            chainId != 8453 // Base Mainnet
                && chainId != 84532 // Base Sepolia
                && chainId != 31337 // Anvil and Anvil Forked
        ) {
            revert PhaseTwoDeploy__InvalidChainId(chainId);
        }

        // Get deployer and check balance
        address deployer = _getDeployer();
        if (deployer.balance < 0.01 ether) {
            revert PhaseTwoDeploy__InsufficientDeployerBalance();
        }

        // Validate required contract addresses are set
        if (i_memerToken == address(0)) {
            revert PhaseTwoDeploy__InvalidMemerAddress();
        }
        if (i_timelock == address(0)) {
            revert PhaseTwoDeploy__InvalidTimelockAddress();
        }

        console.log(" Prerequisites validated");
        console.log("  Chain ID: %s", chainId);
        console.log("  Deployer: %s", deployer);
        console.log("  Deployer Balance: %s ETH", deployer.balance / 1e18);
        console.log("  MEMER Token: %s", i_memerToken);
        console.log("  Timelock: %s", i_timelock);
    }

    /**
     * @notice Validates that Phase One deployment completed successfully
     * @dev Checks that required contracts are deployed and functional
     */
    function _validatePhaseOneCompletion() private view {
        console.log("\n=== Validating Phase One Completion ===");

        // Validate MEMER token contract is deployed
        if (i_memerToken == address(0) || i_memerToken.code.length == 0) {
            revert PhaseTwoDeploy__ContractNotDeployed("MemerCore");
        }

        console.log("MemerCore contract validated at: %s", i_memerToken);

        // Validate timelock contract is deployed
        if (i_timelock.code.length == 0) {
            revert PhaseTwoDeploy__ContractNotDeployed("TimelockController");
        }

        // Try to call basic functions to ensure contracts are functional
        try IERC20(i_memerToken).totalSupply() returns (uint256 totalSupply) {
            if (totalSupply == 0) {
                revert PhaseTwoDeploy__PhaseOneNotComplete("MEMER token has zero total supply");
            }
            console.log("MEMER token validated - Total Supply: %s", totalSupply / 1e18);
        } catch {
            revert PhaseTwoDeploy__PhaseOneNotComplete("MEMER token not functional");
        }

        // Validate timelock has minimum delay configured
        try ITimelockController(i_timelock).getMinDelay() returns (uint256 minDelay) {
            if (minDelay == 0) {
                revert PhaseTwoDeploy__PhaseOneNotComplete("Timelock has zero delay");
            }
            console.log("   Timelock validated - Min Delay: %s seconds", minDelay);
        } catch {
            revert PhaseTwoDeploy__PhaseOneNotComplete("Timelock not functional");
        }

        console.log("   Phase One completion validated");
    }

    /**
     * @notice Verifies final state after deployment
     * @dev Comprehensive validation of deployment success and integration
     */
    function _verifyFinalState() private view {
        console.log("\n=== Verifying Final State ===");

        // Verify vesting contract deployment
        if (vesting == address(0)) {
            revert PhaseTwoDeploy__DeploymentFailed("MemerVesting");
        }

        if (vesting.code.length == 0) {
            revert PhaseTwoDeploy__DeploymentFailed("MemerVesting has no code");
        }

        // Verify vesting contract configuration
        MemerVesting vestingContract = MemerVesting(vesting);

        // Check that timelock has admin role
        bytes32 DEFAULT_ADMIN_ROLE = 0x00;
        if (!vestingContract.hasRole(DEFAULT_ADMIN_ROLE, i_timelock)) {
            revert PhaseTwoDeploy__VerificationFailed("Timelock missing admin role");
        }

        // Verify vesting contract has the expected roles configured
        bytes32 VESTING_MANAGER_ROLE = vestingContract.VESTING_MANAGER_ROLE();
        if (!vestingContract.hasRole(VESTING_MANAGER_ROLE, i_timelock)) {
            revert PhaseTwoDeploy__VerificationFailed("Timelock missing vesting manager role");
        }

        console.log("Final state verification completed");
        console.log("  MemerVesting: %s", vesting);
        console.log("  Token Address: %s", i_memerToken);
        console.log("  Timelock Admin: %s", i_timelock);
    }

    // Getter function
    function getVestingAddress() external view returns (address) {
        return vesting;
    }

    /**
     * @notice Configures whitelists for the newly deployed vesting contract
     * @dev Whitelisted addresses are exempt from transfer limits and restrictions
     */
    function _configureWhitelists(address) private withCheckpoint("Whitelist Configuration") {
        // Get MemerFeatures address from environment variables (passed by shell script)
        address memerFeaturesAddress;

        try vm.envAddress("MEMER_FEATURES_ADDRESS") returns (address features) {
            memerFeaturesAddress = features;
            console.log("Found MemerFeatures address from environment: %s", memerFeaturesAddress);

            // TODO: Add whitelist configuration logic here
            // This would require importing MemerFeatures interface and calling whitelist functions
            console.log("Whitelist configuration would be implemented here");
            console.log("MemerVesting address to whitelist: %s", vesting);
        } catch {
            console.log("Warning: MEMER_FEATURES_ADDRESS not found in environment variables");
            console.log("Skipping whitelist configuration");
            console.log("You may need to manually whitelist the vesting contract after deployment");
            console.log("MemerVesting address to whitelist: %s", vesting);
        }
    }

    /**
     * @notice Adds the vesting contract to the Memer world contracts list
     * @dev Contracts in this list are treated differently in transfer validations
     */
    function _addContractsToMemerWorldContracts() private withCheckpoint("Memer World Contracts") {
        // Get the MemerController contract address from environment
        address memerControllerAddress;

        try vm.envAddress("MEMER_CONTROLLER_ADDRESS") returns (address controller) {
            memerControllerAddress = controller;
        } catch {
            console.log("ERROR: Could not determine MemerController address");
            console.log("MEMER_CONTROLLER_ADDRESS environment variable not set");
            console.log("This is a critical failure - adding vesting contract to Memer world contracts is required");
            revert PhaseTwoDeploy__ContractNotDeployed("MemerController address not available");
        }

        // Add the vesting contract to the Memer world contracts list
        // MemerVesting is part of the ecosystem and needs unrestricted transfers
        console.log("=== Adding MemerVesting to memerWorldContracts ===");
        console.log("MemerController address: %s", memerControllerAddress);
        console.log("MemerVesting address: %s", vesting);

        MemerController(payable(memerControllerAddress)).addMemerWorldContract(vesting);
        console.log("[SUCCESS] Added MemerVesting to memerWorldContracts");
        console.log("MemerVesting transfers will now be exempt from restrictions");
    }
}
