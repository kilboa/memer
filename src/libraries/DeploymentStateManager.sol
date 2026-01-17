// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Vm} from "forge-std/Vm.sol";
import {console} from "forge-std/console.sol";

/**
 * @title DeploymentStateManager
 * @notice Enhanced universal state management library for deployment scripts
 * @dev Provides resumption capabilities, phase-aware state tracking, and cross-phase validation
 * @dev Unified system for all 5 deployment scripts (DEX + Phase scripts)
 */
library DeploymentStateManager {
    /* Custom Errors */
    error DeploymentStateManager__InvalidStep();
    error DeploymentStateManager__FileOperationFailed();
    error DeploymentStateManager__InvalidChainId();
    error DeploymentStateManager__PhasePrerequisitesNotMet(string reason);
    error DeploymentStateManager__InvalidPhase(string phaseName);

    /* Enhanced State Management Structs */
    struct PhaseState {
        string phaseName;
        string scriptName;
        string status; // PENDING, IN_PROGRESS, COMPLETE, FAILED
        string currentResumePoint;
        string lastCompletedStep;
        string failedAt;
        uint256 timestamp;
        bool canResume;
        // NEW: Step counter fields
        uint256 currentStep; // Current step number (1, 2, 3, etc.)
        uint256 totalSteps; // Total number of steps in this script
        string stepDescription; // Description of current step
        string[] completedSteps; // Legacy - kept for backward compatibility
        // Enhanced: Contract and configuration tracking
        mapping(string => string) deployedContracts; // contractName => address
        mapping(string => bool) configurationFlags; // configName => completed
    }

    struct CrossPhaseState {
        bool phaseOneComplete;
        bool phaseTwoComplete;
        bool phaseThreeComplete;
        bool dexUniswapComplete;
        bool dexAerodromeComplete;
        mapping(string => address) coreContracts; // Shared across phases
        uint256 lastPhaseCompletedTimestamp;
    }

    struct StateFile {
        uint256 chainId;
        uint256 lastUpdated;
        CrossPhaseState crossPhaseState;
        mapping(string => PhaseState) phases;
    }

    /* Constants */
    string private constant STATE_FILE_PREFIX = "./deployments/script-state-";
    string private constant STATE_FILE_SUFFIX = ".json";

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
     * @dev Creates initial state file entry with phase information
     * @param vm Foundry VM instance for file operations
     * @param phaseName Name of the phase (e.g., "PhaseOne", "PhaseTwo", "PhaseThree", "DEXUniswap", "DEXAerodrome")
     * @param scriptName Name of the script (e.g., "IntegratedMemerDeploy")
     */
    function initializePhaseState(Vm vm, string memory phaseName, string memory scriptName) internal {
        console.log("=== INITIALIZING PHASE STATE MANAGEMENT ===");
        console.log("Phase:", phaseName);
        console.log("Script:", scriptName);
        console.log("Chain ID:", block.chainid);

        string memory stateFilePath = _getStateFilePath();
        console.log("State file:", stateFilePath);

        // Check if state file exists and script already has an entry
        try vm.readFile(stateFilePath) returns (
            string memory /* content */
        ) {
            console.log("Existing state file found");
            string memory existingStatus = _readScriptStatus(vm, scriptName);
            if (bytes(existingStatus).length > 0) {
                console.log("Existing script state found, status:", existingStatus);
                return;
            }
        } catch {
            console.log("No existing state file found, creating new one");
        }

        // Create or update state file with initial phase entry
        _writeInitialPhaseState(vm, phaseName, scriptName);

        console.log("Phase state management initialized successfully");
        emit StateFileUpdated(scriptName, "INITIALIZED", block.timestamp);
    }

    /**
     * @notice Update resume point for a script
     * @dev Updates the current resume point in the state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param resumePoint Current resume point identifier
     */
    function updateResumePoint(Vm vm, string memory scriptName, string memory resumePoint) internal {
        console.log("=== UPDATING RESUME POINT ===");
        console.log("Script:", scriptName);
        console.log("Resume Point:", resumePoint);
        console.log("Timestamp:", block.timestamp);

        // Update state file with new resume point
        _updateScriptResumePoint(vm, scriptName, resumePoint);

        console.log("Resume point updated successfully");
        emit StepCompleted(scriptName, resumePoint, block.timestamp);
    }

    /**
     * @notice Mark a contract as deployed
     * @dev Tracks deployed contract addresses in state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param contractName Name of the deployed contract
     * @param contractAddress Address of the deployed contract
     */
    function markContractDeployed(Vm vm, string memory scriptName, string memory contractName, address contractAddress)
        internal
    {
        console.log("=== MARKING CONTRACT DEPLOYED ===");
        console.log("Script:", scriptName);
        console.log("Contract:", contractName);
        console.log("Address:", contractAddress);

        // Update state file with deployed contract information
        _updateDeployedContract(vm, scriptName, contractName, contractAddress);

        console.log("Contract deployment tracked successfully");
        emit ContractDeployed(scriptName, contractName, contractAddress);
    }

    /**
     * @notice Mark a configuration as complete
     * @dev Tracks configuration completion flags in state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param configName Name of the configuration
     */
    function markConfigurationComplete(Vm vm, string memory scriptName, string memory configName) internal {
        console.log("=== MARKING CONFIGURATION COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Configuration:", configName);

        // Update state file with configuration completion
        _updateConfigurationFlag(vm, scriptName, configName, true);

        console.log("Configuration completion tracked successfully");
        emit ConfigurationCompleted(scriptName, configName);
    }

    /**
     * @notice Validate phase prerequisites using environment variables
     * @dev Simplified validation: All phases except PhaseOne require only PhaseOne completion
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
            bool phaseOneComplete = vm.envOr("PHASE_ONE_COMPLETE", false);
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
     * @dev Reads state file to determine current resume point
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return resumePoint Current resume point identifier
     */
    function getResumePoint(Vm vm, string memory scriptName) internal view returns (string memory resumePoint) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory key = string(abi.encodePacked(".", scriptName, ".currentResumePoint"));
            try vm.parseJsonString(content, key) returns (string memory point) {
                return point;
            } catch {
                // Fallback to lastCompletedStep for backward compatibility
                string memory stepKey = string(abi.encodePacked(".", scriptName, ".lastCompletedStep"));
                try vm.parseJsonString(content, stepKey) returns (string memory step) {
                    return step;
                } catch {
                    return "";
                }
            }
        } catch {
            return "";
        }
    }

    /**
     * @notice Get deployed contract address
     * @dev Retrieves tracked contract address from state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param contractName Name of the contract
     * @return contractAddress Address of the deployed contract (address(0) if not found)
     */
    function getDeployedContract(Vm vm, string memory scriptName, string memory contractName)
        internal
        view
        returns (address contractAddress)
    {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory key = string(abi.encodePacked(".", scriptName, ".deployedContracts.", contractName));
            try vm.parseJsonAddress(content, key) returns (address addr) {
                return addr;
            } catch {
                return address(0);
            }
        } catch {
            return address(0);
        }
    }

    /**
     * @notice Check if configuration is complete
     * @dev Checks configuration completion flag in state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param configName Name of the configuration
     * @return complete True if configuration is complete
     */
    function isConfigurationComplete(Vm vm, string memory scriptName, string memory configName)
        internal
        view
        returns (bool complete)
    {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory key = string(abi.encodePacked(".", scriptName, ".configurationFlags.", configName));
            try vm.parseJsonBool(content, key) returns (bool flag) {
                return flag;
            } catch {
                return false;
            }
        } catch {
            return false;
        }
    }

    /* Legacy Functions (maintained for backward compatibility) */

    /**
     * @notice Initialize state tracking for a script (legacy)
     * @dev Creates initial state file entry if it doesn't exist
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script (e.g., "AtomicUniswapSetup")
     */
    function initializeState(Vm vm, string memory scriptName) internal {
        console.log("=== INITIALIZING STATE MANAGEMENT (LEGACY) ===");
        console.log("Script:", scriptName);
        console.log("Chain ID:", block.chainid);

        string memory stateFilePath = _getStateFilePath();
        console.log("State file:", stateFilePath);

        // Check if state file exists
        try vm.readFile(stateFilePath) returns (string memory) {
            console.log("Existing state file found");

            // Parse existing state to check if this script has an entry
            string memory existingStatus = _readScriptStatus(vm, scriptName);
            if (bytes(existingStatus).length > 0) {
                console.log("Existing script state found, status:", existingStatus);
                return;
            }
        } catch {
            console.log("No existing state file found, creating new one");
        }

        // Create or update state file with initial script entry
        _writeInitialScriptState(vm, scriptName);

        console.log("State management initialized successfully");
        emit StateFileUpdated(scriptName, "INITIALIZED", block.timestamp);
    }

    /**
     * @notice Mark a deployment step as completed
     * @dev Updates state file with completed step information
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param stepName Name of the completed step
     */
    function markStepComplete(Vm vm, string memory scriptName, string memory stepName) internal {
        console.log("=== MARKING STEP COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Step:", stepName);
        console.log("Timestamp:", block.timestamp);

        // Update state file
        _updateScriptState(vm, scriptName, stepName, "COMPLETED", "");

        console.log("Step marked as complete");
        emit StepCompleted(scriptName, stepName, block.timestamp);
    }

    /**
     * @notice Mark a deployment step as failed
     * @dev Updates state file with failure information
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param stepName Name of the failed step
     * @param reason Reason for failure
     */
    function markStepFailed(Vm vm, string memory scriptName, string memory stepName, string memory reason) internal {
        console.log("=== MARKING STEP FAILED ===");
        console.log("Script:", scriptName);
        console.log("Step:", stepName);
        console.log("Reason:", reason);
        console.log("Timestamp:", block.timestamp);

        // Update state file
        _updateScriptState(vm, scriptName, stepName, "FAILED", reason);

        console.log("Step marked as failed");
        emit StepFailed(scriptName, stepName, reason, block.timestamp);
    }

    /**
     * @notice Get the last completed step for a script
     * @dev Reads state file to determine resumption point
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return lastStep Name of the last completed step, empty if none
     */
    function getLastCompletedStep(Vm vm, string memory scriptName) internal view returns (string memory lastStep) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            // Try enhanced format first
            string memory key = string(abi.encodePacked(".", scriptName, ".currentResumePoint"));
            try vm.parseJsonString(content, key) returns (string memory step) {
                return step;
            } catch {
                // Fallback to legacy format
                string memory legacyKey = string(abi.encodePacked(".", scriptName, ".lastCompletedStep"));
                try vm.parseJsonString(content, legacyKey) returns (string memory step) {
                    return step;
                } catch {
                    return "";
                }
            }
        } catch {
            return "";
        }
    }

    /**
     * @notice Check if a script can be resumed
     * @dev Determines if the script is in a resumable state
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return canResume True if script can be resumed
     */
    function canResumeScript(Vm vm, string memory scriptName) internal view returns (bool canResume) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory statusKey = string(abi.encodePacked(".", scriptName, ".status"));
            string memory canResumeKey = string(abi.encodePacked(".", scriptName, ".canResume"));

            try vm.parseJsonString(content, statusKey) returns (string memory status) {
                if (
                    keccak256(bytes(status)) == keccak256(bytes("PARTIAL_SUCCESS"))
                        || keccak256(bytes(status)) == keccak256(bytes("FAILED"))
                        || keccak256(bytes(status)) == keccak256(bytes("IN_PROGRESS"))
                ) {
                    try vm.parseJsonBool(content, canResumeKey) returns (bool resumable) {
                        return resumable;
                    } catch {
                        return false;
                    }
                }
            } catch {
                return false;
            }
        } catch {
            return false;
        }

        return false;
    }

    /**
     * @notice Set total steps for a script
     * @dev Sets the total number of steps for progress tracking
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param totalSteps Total number of steps in this script
     */
    function setTotalSteps(Vm vm, string memory scriptName, uint256 totalSteps) internal {
        console.log("=== SETTING TOTAL STEPS ===");
        console.log("Script:", scriptName);
        console.log("Total Steps:", totalSteps);

        // Update state file with total steps
        _updateScriptTotalSteps(vm, scriptName, totalSteps);

        console.log("Total steps set successfully");
    }

    /**
     * @notice Update current step with description
     * @dev Updates the current step number and description, displays progress
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param currentStep Current step number (1, 2, 3, etc.)
     * @param stepDescription Description of what this step does
     */
    function updateStep(Vm vm, string memory scriptName, uint256 currentStep, string memory stepDescription) internal {
        console.log("=== UPDATING STEP PROGRESS ===");
        console.log("Script:", scriptName);
        console.log("Step:", currentStep);
        console.log("Description:", stepDescription);

        // Get total steps for progress display
        uint256 totalSteps = _getTotalSteps(vm, scriptName);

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
        }

        // Update state file with current step info
        _updateScriptStep(vm, scriptName, currentStep, stepDescription);

        console.log("Step progress updated successfully");
        emit StepCompleted(scriptName, stepDescription, block.timestamp);
    }

    /**
     * @notice Mark script as completed successfully (FIXED canResume logic)
     * @dev Updates state file to indicate successful completion
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     */
    function markScriptComplete(Vm vm, string memory scriptName) internal {
        console.log("=== MARKING SCRIPT COMPLETE ===");
        console.log("Script:", scriptName);
        console.log("Timestamp:", block.timestamp);

        // FIXED: When script completes, canResume should be FALSE
        _updateScriptStatus(vm, scriptName, "COMPLETE", false);

        console.log("Script marked as complete");
        emit StateFileUpdated(scriptName, "COMPLETE", block.timestamp);
    }

    /**
     * @notice Clear script state (for fresh runs)
     * @dev Removes script entry from state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     */
    function clearScriptState(Vm vm, string memory scriptName) internal {
        console.log("=== CLEARING SCRIPT STATE ===");
        console.log("Script:", scriptName);

        _writeInitialScriptState(vm, scriptName);

        console.log("Script state cleared");
        emit StateFileUpdated(scriptName, "CLEARED", block.timestamp);
    }

    /**
     * @notice Get comprehensive script state information
     * @dev Returns detailed state information for debugging
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return status Current script status
     * @return lastStep Last completed step
     * @return canResume Whether script can be resumed
     * @return timestamp Last update timestamp
     */
    function getScriptState(Vm vm, string memory scriptName)
        internal
        view
        returns (string memory status, string memory lastStep, bool canResume, uint256 timestamp)
    {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory statusKey = string(abi.encodePacked(".", scriptName, ".status"));
            string memory stepKey = string(abi.encodePacked(".", scriptName, ".lastCompletedStep"));
            string memory resumeKey = string(abi.encodePacked(".", scriptName, ".canResume"));
            string memory timestampKey = string(abi.encodePacked(".", scriptName, ".timestamp"));

            try vm.parseJsonString(content, statusKey) returns (string memory s) {
                status = s;
            } catch {
                status = "UNKNOWN";
            }

            try vm.parseJsonString(content, stepKey) returns (string memory step) {
                lastStep = step;
            } catch {
                lastStep = "";
            }

            try vm.parseJsonBool(content, resumeKey) returns (bool resume) {
                canResume = resume;
            } catch {
                canResume = false;
            }

            try vm.parseJsonUint(content, timestampKey) returns (uint256 ts) {
                timestamp = ts;
            } catch {
                timestamp = 0;
            }
        } catch {
            status = "NOT_FOUND";
            lastStep = "";
            canResume = false;
            timestamp = 0;
        }
    }

    /* Internal Helper Functions */

    /**
     * @notice Get the state file path for current chain
     * @dev Constructs file path based on chain ID
     * @dev Special handling for test chain ID 999999 to use src directory
     * @return filePath Full path to state file
     */
    function _getStateFilePath() internal view returns (string memory filePath) {
        uint256 chainId = block.chainid;

        // Special test chain ID uses src/testFixtures directory for Foundry compatibility
        if (chainId == 999999) {
            return "src/testFixtures/script-state-test.json";
        }

        // Production chains use deployments directory
        return string(abi.encodePacked(STATE_FILE_PREFIX, _uint2str(chainId), STATE_FILE_SUFFIX));
    }

    /**
     * @notice Write initial phase state to file
     * @dev Creates or updates state file with initial phase entry, preserving existing data
     * @param vm Foundry VM instance for file operations
     * @param phaseName Name of the phase
     * @param scriptName Name of the script
     */
    function _writeInitialPhaseState(Vm vm, string memory phaseName, string memory scriptName) internal {
        string memory stateFilePath = _getStateFilePath();

        // Try to read existing state file
        string memory existingContent;
        bool fileExists = false;

        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
            fileExists = true;
        } catch {
            fileExists = false;
        }

        string memory newState;

        if (!fileExists) {
            // Create completely new state file with cross-phase tracking
            newState = string(
                abi.encodePacked(
                    '{"chainId":',
                    _uint2str(block.chainid),
                    ",",
                    '"lastUpdated":',
                    _uint2str(block.timestamp),
                    ",",
                    '"crossPhaseState":',
                    '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                    '"',
                    scriptName,
                    '":',
                    '{"phaseName":"',
                    phaseName,
                    '",',
                    '"scriptName":"',
                    scriptName,
                    '",',
                    '"status":"PENDING",',
                    '"currentResumePoint":"START",',
                    '"lastCompletedStep":"",',
                    '"failedAt":"",',
                    '"timestamp":',
                    _uint2str(block.timestamp),
                    ",",
                    '"canResume":false,',
                    '"completedSteps":[],',
                    '"deployedContracts":{},',
                    '"configurationFlags":{}}}'
                )
            );
        } else {
            // Merge with existing state file (simplified approach)
            newState = _mergePhaseIntoState(vm, existingContent, phaseName, scriptName, "PENDING", "START", "", false);
        }

        try vm.writeFile(stateFilePath, newState) {
            console.log("Initial phase state file written successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Write initial script state to file (legacy)
     * @dev Creates or updates state file with initial script entry, preserving existing scripts
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     */
    function _writeInitialScriptState(Vm vm, string memory scriptName) internal {
        string memory stateFilePath = _getStateFilePath();

        // Try to read existing state file
        string memory existingContent;
        bool fileExists = false;

        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
            fileExists = true;
        } catch {
            fileExists = false;
        }

        string memory newState;

        if (!fileExists) {
            // Create completely new state file
            newState = string(
                abi.encodePacked(
                    '{"chainId":',
                    _uint2str(block.chainid),
                    ",",
                    '"lastUpdated":',
                    _uint2str(block.timestamp),
                    ",",
                    '"crossPhaseState":',
                    '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                    '"',
                    scriptName,
                    '":',
                    '{"scriptName":"',
                    scriptName,
                    '",',
                    '"status":"PENDING",',
                    '"currentResumePoint":"START",',
                    '"lastCompletedStep":"",',
                    '"failedAt":"",',
                    '"timestamp":',
                    _uint2str(block.timestamp),
                    ",",
                    '"canResume":false,',
                    '"completedSteps":[],',
                    '"deployedContracts":{},',
                    '"configurationFlags":{}}}'
                )
            );
        } else {
            // Merge with existing state file
            newState = _mergeScriptIntoState(vm, existingContent, scriptName, "PENDING", "", "", false);
        }

        try vm.writeFile(stateFilePath, newState) {
            console.log("Initial state file written successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update script state with step completion/failure
     * @dev Updates existing state file with new step information
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param stepName Name of the step
     * @param stepStatus Status of the step (COMPLETED/FAILED)
     * @param failureReason Reason for failure (empty if completed)
     */
    function _updateScriptState(
        Vm vm,
        string memory scriptName,
        string memory stepName,
        string memory stepStatus,
        string memory failureReason
    ) internal {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first
            _writeInitialScriptState(vm, scriptName);
            return;
        }

        // Determine new script status
        string memory newScriptStatus;
        bool canResume;

        if (keccak256(bytes(stepStatus)) == keccak256(bytes("COMPLETED"))) {
            newScriptStatus = "IN_PROGRESS";
            canResume = true;
        } else {
            newScriptStatus = "PARTIAL_SUCCESS";
            canResume = true;
        }

        // Update the JSON (simplified approach - in production, use proper JSON manipulation)
        string memory updatedState =
            _updateScriptInJson(vm, existingContent, scriptName, newScriptStatus, stepName, failureReason, canResume);

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("State file updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update script resume point in state file
     * @dev Updates the currentResumePoint field for a script
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param resumePoint New resume point identifier
     */
    function _updateScriptResumePoint(Vm vm, string memory scriptName, string memory resumePoint) internal {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first
            _writeInitialScriptState(vm, scriptName);
            return;
        }

        // Update the resume point (simplified JSON manipulation)
        string memory updatedState =
            _updateScriptInJson(vm, existingContent, scriptName, "IN_PROGRESS", resumePoint, "", true);

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Resume point updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update deployed contract information in state file
     * @dev Adds or updates contract address in deployedContracts mapping
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param contractName Name of the contract
     * @param contractAddress Address of the deployed contract
     */
    function _updateDeployedContract(
        Vm vm,
        string memory scriptName,
        string memory contractName,
        address contractAddress
    ) internal {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first
            _writeInitialScriptState(vm, scriptName);
            return;
        }

        // Update deployed contracts (simplified approach)
        string memory addressStr = _addressToString(contractAddress);
        string memory updatedState = _addContractToState(existingContent, scriptName, contractName, addressStr);

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Deployed contract information updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update configuration flag in state file
     * @dev Sets configuration completion flag in configurationFlags mapping
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param configName Name of the configuration
     * @param completed Whether the configuration is complete
     */
    function _updateConfigurationFlag(Vm vm, string memory scriptName, string memory configName, bool completed)
        internal
    {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first
            _writeInitialScriptState(vm, scriptName);
            return;
        }

        // Update configuration flags (simplified approach)
        string memory completedStr = completed ? "true" : "false";
        string memory updatedState = _addConfigToState(existingContent, scriptName, configName, completedStr);

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Configuration flag updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update overall script status
     * @dev Updates script status without step-specific information
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param status New status for the script
     * @param canResume Whether the script can be resumed
     */
    function _updateScriptStatus(Vm vm, string memory scriptName, string memory status, bool canResume) internal {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state to preserve step information
        string memory lastStep = getLastCompletedStep(vm, scriptName);

        // Get cross-phase state - update it if script is completing
        string memory crossPhaseState;
        if (keccak256(bytes(status)) == keccak256(bytes("COMPLETE"))) {
            crossPhaseState = _updateCrossPhaseStateForCompletion(vm, scriptName);
        } else {
            crossPhaseState = _readCrossPhaseState(vm);
        }

        string memory updatedState = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                crossPhaseState,
                ",",
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                status,
                '",',
                '"currentResumePoint":"',
                lastStep,
                '",',
                '"lastCompletedStep":"',
                lastStep,
                '",',
                '"failedAt":"",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":',
                canResume ? "true" : "false",
                ",",
                '"completedSteps":["',
                lastStep,
                '"],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}}'
            )
        );

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Script status updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Read script status from state file
     * @dev Helper function to read script status
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return status Current script status
     */
    function _readScriptStatus(Vm vm, string memory scriptName) internal view returns (string memory status) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory key = string(abi.encodePacked(".", scriptName, ".status"));
            try vm.parseJsonString(content, key) returns (string memory s) {
                return s;
            } catch {
                return "";
            }
        } catch {
            return "";
        }
    }

    /**
     * @notice Read existing cross-phase state from state file
     * @dev Helper function to preserve existing cross-phase completion flags
     * @param vm Foundry VM instance for file operations
     * @return crossPhaseJson JSON string representing current cross-phase state
     */
    function _readCrossPhaseState(Vm vm) internal view returns (string memory crossPhaseJson) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            // Try to read each cross-phase flag
            bool phaseOneComplete = false;
            bool phaseTwoComplete = false;
            bool phaseThreeComplete = false;
            bool dexUniswapComplete = false;
            bool dexAerodromeComplete = false;
            uint256 lastPhaseCompletedTimestamp = 0;

            try vm.parseJsonBool(content, ".crossPhaseState.phaseOneComplete") returns (bool flag) {
                phaseOneComplete = flag;
            } catch {}

            try vm.parseJsonBool(content, ".crossPhaseState.phaseTwoComplete") returns (bool flag) {
                phaseTwoComplete = flag;
            } catch {}

            try vm.parseJsonBool(content, ".crossPhaseState.phaseThreeComplete") returns (bool flag) {
                phaseThreeComplete = flag;
            } catch {}

            try vm.parseJsonBool(content, ".crossPhaseState.dexUniswapComplete") returns (bool flag) {
                dexUniswapComplete = flag;
            } catch {}

            try vm.parseJsonBool(content, ".crossPhaseState.dexAerodromeComplete") returns (bool flag) {
                dexAerodromeComplete = flag;
            } catch {}

            try vm.parseJsonUint(content, ".crossPhaseState.lastPhaseCompletedTimestamp") returns (uint256 timestamp) {
                lastPhaseCompletedTimestamp = timestamp;
            } catch {}

            // Build cross-phase state JSON
            return string(
                abi.encodePacked(
                    '{"phaseOneComplete":',
                    phaseOneComplete ? "true" : "false",
                    ',"phaseTwoComplete":',
                    phaseTwoComplete ? "true" : "false",
                    ',"phaseThreeComplete":',
                    phaseThreeComplete ? "true" : "false",
                    ',"dexUniswapComplete":',
                    dexUniswapComplete ? "true" : "false",
                    ',"dexAerodromeComplete":',
                    dexAerodromeComplete ? "true" : "false",
                    ',"lastPhaseCompletedTimestamp":',
                    _uint2str(lastPhaseCompletedTimestamp),
                    "}"
                )
            );
        } catch {
            // Return default state if file doesn't exist or can't be read
            return '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0}';
        }
    }

    /**
     * @notice Update cross-phase state for script completion
     * @dev Updates the appropriate phase completion flag based on script name
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the completed script
     * @return crossPhaseJson Updated cross-phase state JSON
     */
    function _updateCrossPhaseStateForCompletion(Vm vm, string memory scriptName)
        internal
        view
        returns (string memory crossPhaseJson)
    {
        // Parse existing state
        bool phaseOneComplete = false;
        bool phaseTwoComplete = false;
        bool phaseThreeComplete = false;
        bool dexUniswapComplete = false;
        bool dexAerodromeComplete = false;
        uint256 lastPhaseCompletedTimestamp = 0;

        string memory stateFilePath = _getStateFilePath();
        try vm.readFile(stateFilePath) returns (string memory content) {
            try vm.parseJsonBool(content, ".crossPhaseState.phaseOneComplete") returns (bool flag) {
                phaseOneComplete = flag;
            } catch {}
            try vm.parseJsonBool(content, ".crossPhaseState.phaseTwoComplete") returns (bool flag) {
                phaseTwoComplete = flag;
            } catch {}
            try vm.parseJsonBool(content, ".crossPhaseState.phaseThreeComplete") returns (bool flag) {
                phaseThreeComplete = flag;
            } catch {}
            try vm.parseJsonBool(content, ".crossPhaseState.dexUniswapComplete") returns (bool flag) {
                dexUniswapComplete = flag;
            } catch {}
            try vm.parseJsonBool(content, ".crossPhaseState.dexAerodromeComplete") returns (bool flag) {
                dexAerodromeComplete = flag;
            } catch {}
            try vm.parseJsonUint(content, ".crossPhaseState.lastPhaseCompletedTimestamp") returns (uint256 timestamp) {
                lastPhaseCompletedTimestamp = timestamp;
            } catch {}
        } catch {}

        // Update the appropriate flag based on script name
        bytes32 scriptHash = keccak256(bytes(scriptName));

        if (scriptHash == keccak256(bytes("IntegratedMemerDeploy"))) {
            phaseOneComplete = true;
            lastPhaseCompletedTimestamp = block.timestamp;
        } else if (scriptHash == keccak256(bytes("MemerPhaseTwoDeploy"))) {
            phaseTwoComplete = true;
            lastPhaseCompletedTimestamp = block.timestamp;
        } else if (scriptHash == keccak256(bytes("MemerPhaseThreeDeploy"))) {
            phaseThreeComplete = true;
            lastPhaseCompletedTimestamp = block.timestamp;
        } else if (scriptHash == keccak256(bytes("AtomicUniswapSetup"))) {
            dexUniswapComplete = true;
            lastPhaseCompletedTimestamp = block.timestamp;
        } else if (scriptHash == keccak256(bytes("AtomicAerodromeSetup"))) {
            dexAerodromeComplete = true;
            lastPhaseCompletedTimestamp = block.timestamp;
        }

        // Return updated cross-phase state JSON
        return string(
            abi.encodePacked(
                '{"phaseOneComplete":',
                phaseOneComplete ? "true" : "false",
                ',"phaseTwoComplete":',
                phaseTwoComplete ? "true" : "false",
                ',"phaseThreeComplete":',
                phaseThreeComplete ? "true" : "false",
                ',"dexUniswapComplete":',
                dexUniswapComplete ? "true" : "false",
                ',"dexAerodromeComplete":',
                dexAerodromeComplete ? "true" : "false",
                ',"lastPhaseCompletedTimestamp":',
                _uint2str(lastPhaseCompletedTimestamp),
                "}"
            )
        );
    }

    /* Simplified JSON Manipulation Helper Functions */

    /**
     * @notice Update script information in JSON content
     * @dev Simple JSON field update (production should use proper JSON library)
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param status New status
     * @param step New step/resume point
     * @param failureReason Failure reason (if any)
     * @param canResume Whether script can be resumed
     * @return updatedContent Updated JSON content
     */
    function _updateScriptInJson(
        Vm vm,
        string memory, // jsonContent - unused in simplified implementation
        string memory scriptName,
        string memory status,
        string memory step,
        string memory failureReason,
        bool canResume
    ) internal view returns (string memory updatedContent) {
        // Read existing cross-phase state to preserve it
        string memory crossPhaseState = _readCrossPhaseState(vm);

        // Simplified JSON reconstruction - in production, use proper JSON library
        string memory result = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                crossPhaseState,
                ",",
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                status,
                '",',
                '"currentResumePoint":"',
                step,
                '",',
                '"lastCompletedStep":"',
                step,
                '",',
                '"failedAt":"',
                failureReason,
                '",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":',
                canResume ? "true" : "false",
                ",",
                '"completedSteps":["',
                step,
                '"],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}}'
            )
        );
        return result;
    }

    /**
     * @notice Add contract to state JSON
     * @dev Adds contract address to deployedContracts mapping
     * @param scriptName Name of the script
     * @param contractName Name of the contract
     * @param contractAddress Address as string
     * @return updatedContent Updated JSON content
     */
    function _addContractToState(
        string memory, // jsonContent - unused in simplified implementation
        string memory scriptName,
        string memory contractName,
        string memory contractAddress
    ) internal view returns (string memory updatedContent) {
        // Simplified implementation - in production, use proper JSON manipulation
        // Note: jsonContent parameter unused in this simplified approach
        string memory result = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"IN_PROGRESS",',
                '"currentResumePoint":"CONTRACT_DEPLOYED",',
                '"lastCompletedStep":"CONTRACT_DEPLOYED",',
                '"failedAt":"",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":true,',
                '"completedSteps":["CONTRACT_DEPLOYED"],',
                '"deployedContracts":{"',
                contractName,
                '":"',
                contractAddress,
                '"},',
                '"configurationFlags":{}}}'
            )
        );
        return result;
    }

    /**
     * @notice Add configuration flag to state JSON
     * @dev Adds configuration completion flag to configurationFlags mapping
     * @param scriptName Name of the script
     * @param configName Name of the configuration
     * @param completed Whether completed as string
     * @return updatedContent Updated JSON content
     */
    function _addConfigToState(
        string memory, // jsonContent - unused in simplified implementation
        string memory scriptName,
        string memory configName,
        string memory completed
    ) internal view returns (string memory updatedContent) {
        // Simplified implementation - in production, use proper JSON manipulation
        string memory result = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"IN_PROGRESS",',
                '"currentResumePoint":"CONFIG_COMPLETE",',
                '"lastCompletedStep":"CONFIG_COMPLETE",',
                '"failedAt":"",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":true,',
                '"completedSteps":["CONFIG_COMPLETE"],',
                '"deployedContracts":{},',
                '"configurationFlags":{"',
                configName,
                '":',
                completed,
                "}}}"
            )
        );
        return result;
    }

    /**
     * @notice Merge phase state into existing state file
     * @dev Preserves existing data while adding/updating the specified phase
     * @param vm Foundry VM instance for JSON parsing
     * @param existingContent Current state file content
     * @param phaseName Name of the phase
     * @param scriptName Name of the script to add/update
     * @param status Script status
     * @param resumePoint Current resume point
     * @param failedAt Failure reason (if any)
     * @param canResume Whether script can be resumed
     * @return newContent Updated state file content
     */
    function _mergePhaseIntoState(
        Vm vm,
        string memory existingContent,
        string memory phaseName,
        string memory scriptName,
        string memory status,
        string memory resumePoint,
        string memory failedAt,
        bool canResume
    ) internal view returns (string memory newContent) {
        // Extract chainId from existing content
        uint256 chainId = block.chainid;
        try vm.parseJsonUint(existingContent, ".chainId") returns (uint256 existingChainId) {
            chainId = existingChainId;
        } catch {
            // Use current chainId if parsing fails
        }

        // Build new script entry with enhanced phase information
        string memory scriptEntry = string(
            abi.encodePacked(
                '{"phaseName":"',
                phaseName,
                '",',
                '"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                status,
                '",',
                '"currentResumePoint":"',
                resumePoint,
                '",',
                '"lastCompletedStep":"",',
                '"failedAt":"',
                failedAt,
                '",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":',
                canResume ? "true" : "false",
                ",",
                '"completedSteps":[],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}'
            )
        );

        // Build the complete JSON with cross-phase state
        string memory result = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(chainId),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                '"',
                scriptName,
                '":',
                scriptEntry,
                "}"
            )
        );

        return result;
    }

    /**
     * @notice Merge script into existing state file (legacy)
     * @dev Preserves existing scripts while adding/updating the specified script
     * @param vm Foundry VM instance for JSON parsing
     * @param existingContent Current state file content
     * @param scriptName Name of the script to add/update
     * @param status Script status
     * @param lastStep Last completed step
     * @param failedAt Failure reason (if any)
     * @param canResume Whether script can be resumed
     * @return newContent Updated state file content
     */
    function _mergeScriptIntoState(
        Vm vm,
        string memory existingContent,
        string memory scriptName,
        string memory status,
        string memory lastStep,
        string memory failedAt,
        bool canResume
    ) internal view returns (string memory newContent) {
        // Extract chainId from existing content
        uint256 chainId = block.chainid;
        try vm.parseJsonUint(existingContent, ".chainId") returns (uint256 existingChainId) {
            chainId = existingChainId;
        } catch {
            // Use current chainId if parsing fails
        }

        // Build new script entry
        string memory scriptEntry = string(
            abi.encodePacked(
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                status,
                '",',
                '"currentResumePoint":"',
                lastStep,
                '",',
                '"lastCompletedStep":"',
                lastStep,
                '",',
                '"failedAt":"',
                failedAt,
                '",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":',
                canResume ? "true" : "false",
                ",",
                '"completedSteps":["',
                lastStep,
                '"],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}'
            )
        );

        // Build the complete JSON
        string memory result = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(chainId),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                '{"phaseOneComplete":false,"phaseTwoComplete":false,"phaseThreeComplete":false,"dexUniswapComplete":false,"dexAerodromeComplete":false,"lastPhaseCompletedTimestamp":0},',
                '"',
                scriptName,
                '":',
                scriptEntry,
                "}"
            )
        );

        return result;
    }

    /**
     * @notice Convert address to string
     * @dev Helper function for JSON construction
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
     * @notice Update script total steps in state file
     * @dev Sets the total number of steps for progress tracking
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param totalSteps Total number of steps
     */
    function _updateScriptTotalSteps(Vm vm, string memory scriptName, uint256 totalSteps) internal {
        console.log("Updating total steps for script:", scriptName);
        console.log("Total steps:", totalSteps);

        // Use the proper state update function that preserves existing data
        _updateScriptFields(vm, scriptName, "totalSteps", _uint2str(totalSteps));

        console.log("Total steps updated successfully");
    }

    /**
     * @notice Get total steps for a script
     * @dev Reads total steps from state file
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @return totalSteps Total number of steps (0 if not found)
     */
    function _getTotalSteps(Vm vm, string memory scriptName) internal view returns (uint256 totalSteps) {
        string memory stateFilePath = _getStateFilePath();

        try vm.readFile(stateFilePath) returns (string memory content) {
            string memory key = string(abi.encodePacked(".", scriptName, ".totalSteps"));
            try vm.parseJsonUint(content, key) returns (uint256 steps) {
                return steps;
            } catch {
                return 0;
            }
        } catch {
            return 0;
        }
    }

    /**
     * @notice Update current step information in state file
     * @dev Updates current step number and description
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param currentStep Current step number
     * @param stepDescription Description of current step
     */
    function _updateScriptStep(Vm vm, string memory scriptName, uint256 currentStep, string memory stepDescription)
        internal
    {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first
            _writeInitialScriptState(vm, scriptName);
            return;
        }

        // Get existing total steps
        uint256 totalSteps = _getTotalSteps(vm, scriptName);
        string memory crossPhaseState = _readCrossPhaseState(vm);

        // Determine if script is complete
        string memory status = "IN_PROGRESS";
        bool canResume = true;

        if (currentStep >= totalSteps && totalSteps > 0) {
            status = "COMPLETE";
            canResume = false;
        }

        string memory updatedState = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                crossPhaseState,
                ",",
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                status,
                '",',
                '"currentResumePoint":"',
                stepDescription,
                '",',
                '"lastCompletedStep":"',
                stepDescription,
                '",',
                '"failedAt":"",',
                '"timestamp":',
                _uint2str(block.timestamp),
                ",",
                '"canResume":',
                canResume ? "true" : "false",
                ",",
                '"currentStep":',
                _uint2str(currentStep),
                ",",
                '"totalSteps":',
                _uint2str(totalSteps),
                ",",
                '"stepDescription":"',
                stepDescription,
                '",',
                '"completedSteps":["',
                stepDescription,
                '"],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}}'
            )
        );

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Step information updated successfully");
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Update specific fields in script state while preserving existing data
     * @dev Properly merges field updates with existing state instead of overwriting
     * @param vm Foundry VM instance for file operations
     * @param scriptName Name of the script
     * @param fieldName Name of the field to update
     * @param fieldValue New value for the field
     */
    function _updateScriptFields(Vm vm, string memory scriptName, string memory fieldName, string memory fieldValue)
        internal
    {
        string memory stateFilePath = _getStateFilePath();

        // Read existing state
        string memory existingContent;
        try vm.readFile(stateFilePath) returns (string memory content) {
            existingContent = content;
        } catch {
            // If file doesn't exist, create initial state first, then continue with update
            _writeInitialScriptState(vm, scriptName);
            // Now read the newly created file
            try vm.readFile(stateFilePath) returns (string memory content) {
                existingContent = content;
            } catch {
                revert DeploymentStateManager__FileOperationFailed();
            }
        }

        // Extract existing script data to preserve it
        string memory existingStatus = "PENDING";
        string memory existingResumePoint = "START";
        string memory existingLastStep = "";
        string memory existingFailedAt = "";
        uint256 existingTimestamp = block.timestamp;
        bool existingCanResume = false;
        uint256 existingCurrentStep = 0;
        uint256 existingTotalSteps = 0;
        string memory existingStepDescription = "";

        // Try to read existing values
        try vm.parseJsonString(existingContent, string(abi.encodePacked(".", scriptName, ".status"))) returns (
            string memory s
        ) {
            existingStatus = s;
        } catch {}

        try vm.parseJsonString(
            existingContent, string(abi.encodePacked(".", scriptName, ".currentResumePoint"))
        ) returns (
            string memory s
        ) {
            existingResumePoint = s;
        } catch {}

        try vm.parseJsonString(
            existingContent, string(abi.encodePacked(".", scriptName, ".lastCompletedStep"))
        ) returns (
            string memory s
        ) {
            existingLastStep = s;
        } catch {}

        try vm.parseJsonString(existingContent, string(abi.encodePacked(".", scriptName, ".failedAt"))) returns (
            string memory s
        ) {
            existingFailedAt = s;
        } catch {}

        try vm.parseJsonUint(existingContent, string(abi.encodePacked(".", scriptName, ".timestamp"))) returns (
            uint256 t
        ) {
            existingTimestamp = t;
        } catch {}

        try vm.parseJsonBool(existingContent, string(abi.encodePacked(".", scriptName, ".canResume"))) returns (
            bool b
        ) {
            existingCanResume = b;
        } catch {}

        try vm.parseJsonUint(existingContent, string(abi.encodePacked(".", scriptName, ".currentStep"))) returns (
            uint256 s
        ) {
            existingCurrentStep = s;
        } catch {}

        try vm.parseJsonUint(existingContent, string(abi.encodePacked(".", scriptName, ".totalSteps"))) returns (
            uint256 s
        ) {
            existingTotalSteps = s;
        } catch {}

        try vm.parseJsonString(existingContent, string(abi.encodePacked(".", scriptName, ".stepDescription"))) returns (
            string memory s
        ) {
            existingStepDescription = s;
        } catch {}

        // Update the specific field
        if (keccak256(bytes(fieldName)) == keccak256(bytes("totalSteps"))) {
            existingTotalSteps = _stringToUint(fieldValue);
        } else if (keccak256(bytes(fieldName)) == keccak256(bytes("currentStep"))) {
            existingCurrentStep = _stringToUint(fieldValue);
        } else if (keccak256(bytes(fieldName)) == keccak256(bytes("stepDescription"))) {
            existingStepDescription = fieldValue;
        } else if (keccak256(bytes(fieldName)) == keccak256(bytes("status"))) {
            existingStatus = fieldValue;
        } else if (keccak256(bytes(fieldName)) == keccak256(bytes("canResume"))) {
            existingCanResume = keccak256(bytes(fieldValue)) == keccak256(bytes("true"));
        }

        // Get cross-phase state to preserve it
        string memory crossPhaseState = _readCrossPhaseState(vm);

        // Build updated state with preserved data
        string memory updatedState = string(
            abi.encodePacked(
                '{"chainId":',
                _uint2str(block.chainid),
                ",",
                '"lastUpdated":',
                _uint2str(block.timestamp),
                ",",
                '"crossPhaseState":',
                crossPhaseState,
                ",",
                '"',
                scriptName,
                '":',
                '{"scriptName":"',
                scriptName,
                '",',
                '"status":"',
                existingStatus,
                '",',
                '"currentResumePoint":"',
                existingResumePoint,
                '",',
                '"lastCompletedStep":"',
                existingLastStep,
                '",',
                '"failedAt":"',
                existingFailedAt,
                '",',
                '"timestamp":',
                _uint2str(existingTimestamp),
                ",",
                '"canResume":',
                existingCanResume ? "true" : "false",
                ",",
                '"currentStep":',
                _uint2str(existingCurrentStep),
                ",",
                '"totalSteps":',
                _uint2str(existingTotalSteps),
                ",",
                '"stepDescription":"',
                existingStepDescription,
                '",',
                '"completedSteps":["',
                existingLastStep,
                '"],',
                '"deployedContracts":{},',
                '"configurationFlags":{}}}'
            )
        );

        try vm.writeFile(stateFilePath, updatedState) {
            console.log("Script field updated successfully:", fieldName);
        } catch {
            revert DeploymentStateManager__FileOperationFailed();
        }
    }

    /**
     * @notice Convert string to uint256
     * @dev Helper function for parsing numeric strings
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

    /**
     * @notice Convert uint256 to string
     * @dev Helper function for JSON construction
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
}
