// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Vm} from "forge-std/Vm.sol";
import {console} from "forge-std/console.sol";

/**
 * @title DeploymentStateManagerEnv
 * @notice Environment variable-based state management library for deployment scripts
 * @dev Replaces vm.readFile() operations with environment variables to avoid file access restrictions
 * @dev Uses console logging to communicate state updates back to shell scripts
 * @dev Shell scripts handle all JSON file operations and pass data via environment variables
 */
library DeploymentStateManagerEnv {
    /* Custom Errors */
    error DeploymentStateManagerEnv__InvalidStep();
    error DeploymentStateManagerEnv__InvalidChainId();
    error DeploymentStateManagerEnv__PhasePrerequisitesNotMet(string reason);
    error DeploymentStateManagerEnv__InvalidPhase(string phaseName);

    /* Events for logging */
    event StepCompleted(string indexed scriptName, string indexed stepName, uint256 timestamp);
    event StepFailed(string indexed scriptName, string indexed stepName, string reason, uint256 timestamp);
    event StateFileUpdated(string indexed scriptName, string status, uint256 timestamp);
    event ContractDeployed(string indexed scriptName, string indexed contractName, address contractAddress);
    event ConfigurationCompleted(string indexed scriptName, string indexed configName);
    event PhaseCompleted(string indexed phaseName, uint256 timestamp);

    /* Enhanced Phase-Aware Functions */

    /**
     * @notice Initialize phase state tracking for a script
     * @dev Uses console logging to communicate with shell script for state initialization
     * @param phaseName Name of the phase (e.g., "PhaseOne", "PhaseTwo", "PhaseThree", "DEXUniswap", "DEXAerodrome")
     * @param scriptName Name of the script (e.g., "IntegratedMemerDeploy")
     */
    function initializePhaseState(Vm vm, string memory phaseName, string memory scriptName) internal {
        console.log("=== INITIALIZING PHASE STATE MANAGEMENT ===");
        console.log("Phase:", phaseName);
        console.log("Script:", scriptName);
        console.log("Chain ID:", block.chainid);

        // Check if state already exists via environment variables
        string memory existingStatus = _getStateFromEnv(vm, "DEPLOYMENT_STATE_STATUS");
        if (bytes(existingStatus).length > 0 && keccak256(bytes(existingStatus)) != keccak256(bytes("PENDING"))) {
            console.log("Existing script state found, status:", existingStatus);
            return;
        }

        console.log("No existing state found, initializing new state");

        // Signal shell script to initialize state
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " INITIALIZE_PHASE ", phaseName)));

        console.log("Phase state management initialized successfully");
        emit StateFileUpdated(scriptName, "INITIALIZED", block.timestamp);
    }

    /**
     * @notice Update resume point for a script
     * @dev Uses console logging to communicate resume point updates to shell script
     * @param scriptName Name of the script
     * @param resumePoint Current resume point identifier
     */
    function updateResumePoint(
        Vm,
        /* vm */
        string memory scriptName,
        string memory resumePoint
    )
        internal
    {
        console.log("=== UPDATING RESUME POINT ===");
        console.log("Script:", scriptName);
        console.log("Resume Point:", resumePoint);
        console.log("Timestamp:", block.timestamp);

        // Signal shell script to update resume point
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " RESUME_POINT ", resumePoint)));

        console.log("Resume point updated successfully");
        emit StepCompleted(scriptName, resumePoint, block.timestamp);
    }

    /**
     * @notice Mark a contract as deployed
     * @dev Uses console logging to communicate contract deployment to shell script
     * @param scriptName Name of the script
     * @param contractName Name of the deployed contract
     * @param contractAddress Address of the deployed contract
     */
    function markContractDeployed(
        Vm, /* vm */
        string memory scriptName,
        string memory contractName,
        address contractAddress
    )
        internal
    {
        console.log("=== MARKING CONTRACT DEPLOYED ===");
        console.log("Script:", scriptName);
        console.log("Contract:", contractName);
        console.log("Address:", contractAddress);

        // Signal shell script to mark contract as deployed
        console.log(
            string(
                abi.encodePacked(
                    "STATE_UPDATE: ",
                    scriptName,
                    " CONTRACT_DEPLOYED ",
                    contractName,
                    " ",
                    _addressToString(contractAddress)
                )
            )
        );

        console.log("Contract deployment tracked successfully");
        emit ContractDeployed(scriptName, contractName, contractAddress);
    }

    /**
     * @notice Mark a configuration as complete
     * @dev Uses console logging to communicate configuration completion to shell script
     * @param scriptName Name of the script
     * @param configName Name of the configuration
     */
    function markConfigurationComplete(
        Vm,
        /* vm */
        string memory scriptName,
        string memory configName
    )
        internal
    {
        console.log("=== MARKING CONFIGURATION COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Configuration:", configName);

        // Signal shell script to mark configuration as complete
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " CONFIG_COMPLETE ", configName)));

        console.log("Configuration completion tracked successfully");
        emit ConfigurationCompleted(scriptName, configName);
    }

    /**
     * @notice Validate phase prerequisites using environment variables
     * @dev Reads prerequisite status from environment variables set by shell script
     * @param vm Foundry VM instance for environment variable access
     * @param phaseName Name of the phase to validate
     * @return valid True if prerequisites are met
     * @return error Error message if prerequisites not met
     */
    function validatePhasePrerequisites(Vm vm, string memory phaseName)
        internal
        view
        returns (bool valid, string memory error)
    {
        console.log("=== VALIDATING PHASE PREREQUISITES ===");
        console.log("Phase:", phaseName);

        bytes32 phaseHash = keccak256(bytes(phaseName));

        if (phaseHash == keccak256(bytes("PhaseOne"))) {
            // Phase One has no prerequisites - it provides the foundation
            console.log("Phase One - no prerequisites required (foundation phase)");
            return (true, "");
        } else if (
            phaseHash == keccak256(bytes("PhaseTwo")) || phaseHash == keccak256(bytes("PhaseThree"))
                || phaseHash == keccak256(bytes("DEXUniswap")) || phaseHash == keccak256(bytes("DEXAerodrome"))
        ) {
            // All other phases require only Phase One completion
            string memory phaseOneStatus = _getStateFromEnv(vm, "DEPLOYMENT_STATE_PHASE_ONE_COMPLETE");
            bool phaseOneComplete = keccak256(bytes(phaseOneStatus)) == keccak256(bytes("true"));

            if (!phaseOneComplete) {
                return (false, "Phase One (IntegratedMemerDeploy) not complete - required by all deployment phases");
            }
            console.log("Phase prerequisites validated - Phase One foundation available");
            return (true, "");
        } else {
            return (false, string(abi.encodePacked("Unknown phase: ", phaseName)));
        }
    }

    /**
     * @notice Get current resume point for a script
     * @dev Reads resume point from environment variables set by shell script
     * @param vm Foundry VM instance for environment variable access
     * @return resumePoint Current resume point identifier
     */
    function getResumePoint(
        Vm vm,
        string memory /* scriptName */
    )
        internal
        view
        returns (string memory resumePoint)
    {
        return _getStateFromEnv(vm, "DEPLOYMENT_STATE_RESUME_POINT");
    }

    /**
     * @notice Get deployed contract address
     * @dev Reads contract address from environment variables set by shell script
     * @param vm Foundry VM instance for environment variable access
     * @param contractName Name of the contract
     * @return contractAddress Address of the deployed contract (address(0) if not found)
     */
    function getDeployedContract(
        Vm vm,
        string memory,
        /* scriptName */
        string memory contractName
    )
        internal
        view
        returns (address contractAddress)
    {
        // Try to get contract address from environment variable
        string memory envVarName = string(abi.encodePacked("DEPLOYMENT_STATE_CONTRACT_", contractName));
        try vm.envAddress(envVarName) returns (address addr) {
            return addr;
        } catch {
            return address(0);
        }
    }

    /**
     * @notice Check if configuration is complete
     * @dev Reads configuration status from environment variables set by shell script
     * @param vm Foundry VM instance for environment variable access
     * @param configName Name of the configuration
     * @return complete True if configuration is complete
     */
    function isConfigurationComplete(
        Vm vm,
        string memory,
        /* scriptName */
        string memory configName
    )
        internal
        view
        returns (bool complete)
    {
        string memory envVarName = string(abi.encodePacked("DEPLOYMENT_STATE_CONFIG_", configName));
        try vm.envBool(envVarName) returns (bool flag) {
            return flag;
        } catch {
            return false;
        }
    }

    /* Legacy Functions (maintained for backward compatibility) */

    /**
     * @notice Initialize state tracking for a script (legacy)
     * @dev Creates initial state using environment variables
     * @param vm Foundry VM instance for environment variable access
     * @param scriptName Name of the script (e.g., "AtomicUniswapSetup")
     */
    function initializeState(Vm vm, string memory scriptName) internal {
        console.log("=== INITIALIZING STATE MANAGEMENT (LEGACY) ===");
        console.log("Script:", scriptName);
        console.log("Chain ID:", block.chainid);

        // Check if state already exists
        string memory existingStatus = _getStateFromEnv(vm, "DEPLOYMENT_STATE_STATUS");
        if (bytes(existingStatus).length > 0 && keccak256(bytes(existingStatus)) != keccak256(bytes("PENDING"))) {
            console.log("Existing script state found, status:", existingStatus);
            return;
        }

        // Signal shell script to initialize state
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " INITIALIZE")));

        console.log("State management initialized successfully");
        emit StateFileUpdated(scriptName, "INITIALIZED", block.timestamp);
    }

    /**
     * @notice Mark a deployment step as completed
     * @dev Uses console logging to communicate step completion to shell script
     * @param scriptName Name of the script
     * @param stepName Name of the completed step
     */
    function markStepComplete(
        Vm,
        /* vm */
        string memory scriptName,
        string memory stepName
    )
        internal
    {
        console.log("=== MARKING STEP COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Step:", stepName);
        console.log("Timestamp:", block.timestamp);

        // Signal shell script to mark step as complete
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " STEP_COMPLETE ", stepName)));

        console.log("Step marked as complete");
        emit StepCompleted(scriptName, stepName, block.timestamp);
    }

    /**
     * @notice Mark a deployment step as failed
     * @dev Uses console logging to communicate step failure to shell script
     * @param scriptName Name of the script
     * @param stepName Name of the failed step
     * @param reason Reason for failure
     */
    function markStepFailed(
        Vm,
        /* vm */
        string memory scriptName,
        string memory stepName,
        string memory reason
    )
        internal
    {
        console.log("=== MARKING STEP FAILED ===");
        console.log("Script:", scriptName);
        console.log("Step:", stepName);
        console.log("Reason:", reason);
        console.log("Timestamp:", block.timestamp);

        // Signal shell script to mark step as failed
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " STEP_FAILED ", stepName, " ", reason)));

        console.log("Step marked as failed");
        emit StepFailed(scriptName, stepName, reason, block.timestamp);
    }

    /**
     * @notice Get the last completed step for a script
     * @dev Reads last completed step from environment variables
     * @param vm Foundry VM instance for environment variable access
     * @return lastStep Name of the last completed step, empty if none
     */
    function getLastCompletedStep(
        Vm vm,
        string memory /* scriptName */
    )
        internal
        view
        returns (string memory lastStep)
    {
        return _getStateFromEnv(vm, "DEPLOYMENT_STATE_LAST_STEP");
    }

    /**
     * @notice Check if a script can be resumed
     * @dev Reads resume capability from environment variables
     * @param vm Foundry VM instance for environment variable access
     * @return canResume True if script can be resumed
     */
    function canResumeScript(
        Vm vm,
        string memory /* scriptName */
    )
        internal
        view
        returns (bool canResume)
    {
        string memory canResumeStr = _getStateFromEnv(vm, "DEPLOYMENT_STATE_CAN_RESUME");
        return keccak256(bytes(canResumeStr)) == keccak256(bytes("true"));
    }

    /**
     * @notice Set total steps for a script
     * @dev Uses console logging to communicate total steps to shell script
     * @param scriptName Name of the script
     * @param totalSteps Total number of steps in this script
     */
    function setTotalSteps(
        Vm,
        /* vm */
        string memory scriptName,
        uint256 totalSteps
    )
        internal
        pure
    {
        console.log("=== SETTING TOTAL STEPS ===");
        console.log("Script:", scriptName);
        console.log("Total Steps:", totalSteps);

        // Signal shell script to set total steps
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " TOTAL_STEPS ", _uint2str(totalSteps))));

        console.log("Total steps set successfully");
    }

    /**
     * @notice Update current step with description
     * @dev Uses console logging to communicate step progress to shell script
     * @param scriptName Name of the script
     * @param currentStep Current step number (1, 2, 3, etc.)
     * @param totalSteps Total number of steps (passed directly for self-contained messages)
     * @param stepDescription Description of what this step does
     */
    function updateStep(
        Vm, /* vm */
        string memory scriptName,
        uint256 currentStep,
        uint256 totalSteps,
        string memory stepDescription
    ) internal {
        console.log("=== UPDATING STEP PROGRESS ===");
        console.log("Script:", scriptName);
        console.log("Step:", currentStep);
        console.log("Total Steps:", totalSteps);
        console.log("Description:", stepDescription);

        // Display progress
        if (totalSteps > 0) {
            console.log(
                string(
                    abi.encodePacked(
                        scriptName,
                        " Progress: Step ",
                        _uint2str(currentStep),
                        " of ",
                        _uint2str(totalSteps),
                        " - ",
                        stepDescription
                    )
                )
            );
        } else {
            console.log(
                string(abi.encodePacked(scriptName, " Progress: Step ", _uint2str(currentStep), " - ", stepDescription))
            );
        }

        // Signal shell script to update step progress with self-contained message
        // Each STEP_PROGRESS line now contains ALL information (no dependency on setTotalSteps)
        console.log(
            string(
                abi.encodePacked(
                    "STATE_UPDATE: ",
                    scriptName,
                    " STEP_PROGRESS ",
                    _uint2str(currentStep),
                    " ",
                    _uint2str(totalSteps),
                    " ",
                    stepDescription
                )
            )
        );

        console.log("Step progress updated successfully");
        emit StepCompleted(scriptName, stepDescription, block.timestamp);
    }

    /**
     * @notice Mark script as completed successfully
     * @dev Uses console logging to communicate script completion to shell script
     * @param scriptName Name of the script
     */
    function markScriptComplete(
        Vm,
        /* vm */
        string memory scriptName
    )
        internal
    {
        console.log("=== MARKING SCRIPT COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Timestamp:", block.timestamp);

        // Signal shell script to mark script as complete
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " SCRIPT_COMPLETE")));

        console.log("Script marked as complete");
        emit StateFileUpdated(scriptName, "COMPLETE", block.timestamp);
    }

    /**
     * @notice Clear script state (for fresh runs)
     * @dev Uses console logging to signal state clearing to shell script
     * @param scriptName Name of the script
     */
    function clearScriptState(
        Vm,
        /* vm */
        string memory scriptName
    )
        internal
    {
        console.log("=== CLEARING SCRIPT STATE ===");
        console.log("Script:", scriptName);

        // Signal shell script to clear state
        console.log(string(abi.encodePacked("STATE_UPDATE: ", scriptName, " CLEAR_STATE")));

        console.log("Script state cleared");
        emit StateFileUpdated(scriptName, "CLEARED", block.timestamp);
    }

    /**
     * @notice Get comprehensive script state information
     * @dev Returns state information from environment variables
     * @param vm Foundry VM instance for environment variable access
     * @return status Current script status
     * @return lastStep Last completed step
     * @return canResume Whether script can be resumed
     * @return timestamp Last update timestamp
     */
    function getScriptState(
        Vm vm,
        string memory /* scriptName */
    )
        internal
        view
        returns (string memory status, string memory lastStep, bool canResume, uint256 timestamp)
    {
        status = _getStateFromEnv(vm, "DEPLOYMENT_STATE_STATUS");
        lastStep = _getStateFromEnv(vm, "DEPLOYMENT_STATE_LAST_STEP");

        string memory canResumeStr = _getStateFromEnv(vm, "DEPLOYMENT_STATE_CAN_RESUME");
        canResume = keccak256(bytes(canResumeStr)) == keccak256(bytes("true"));

        string memory timestampStr = _getStateFromEnv(vm, "DEPLOYMENT_STATE_TIMESTAMP");
        timestamp = _stringToUint(timestampStr);

        // Provide defaults if environment variables are not set
        if (bytes(status).length == 0) status = "NOT_FOUND";
        if (bytes(lastStep).length == 0) lastStep = "";
    }

    /* Internal Helper Functions */

    /**
     * @notice Get state value from environment variable with fallback
     * @dev Safely reads environment variables with error handling
     * @param vm Foundry VM instance for environment variable access
     * @param envVarName Name of the environment variable
     * @return value Value from environment variable or empty string if not found
     */
    function _getStateFromEnv(Vm vm, string memory envVarName) internal view returns (string memory value) {
        try vm.envString(envVarName) returns (string memory envValue) {
            return envValue;
        } catch {
            return "";
        }
    }

    /**
     * @notice Convert address to string
     * @dev Helper function for console logging
     * @param addr The address to convert
     * @return String representation of the address
     */
    function _addressToString(address addr) internal pure returns (string memory) {
        bytes32 value = bytes32(uint256(uint160(addr)));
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

    /**
     * @notice Convert uint256 to string
     * @dev Helper function for console logging
     * @param value The uint256 value to convert
     * @return String representation of the value
     */
    function _uint2str(uint256 value) internal pure returns (string memory) {
        if (value == 0) {
            return "0";
        }
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }

    /**
     * @notice Convert string to uint256
     * @dev Helper function for parsing numeric strings from environment variables
     * @param str The string to convert
     * @return The uint256 value
     */
    function _stringToUint(string memory str) internal pure returns (uint256) {
        bytes memory b = bytes(str);
        uint256 result = 0;
        for (uint256 i = 0; i < b.length; i++) {
            uint256 c = uint256(uint8(b[i]));
            if (c >= 48 && c <= 57) {
                result = result * 10 + (c - 48);
            }
        }
        return result;
    }
}
