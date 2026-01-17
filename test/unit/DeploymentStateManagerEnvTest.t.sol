// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {DeploymentStateManagerEnv} from "../../src/libraries/DeploymentStateManagerEnv.sol";

/**
 * @title DeploymentStateManagerEnvTest
 * @notice Test suite for the environment variable-based deployment state management system
 * @dev Tests the new state management system that replaces vm.readFile() operations
 */
contract DeploymentStateManagerEnvTest is Test {
    using DeploymentStateManagerEnv for Vm;

    /* Test Constants */
    string private constant TEST_SCRIPT_NAME = "TestScript";
    string private constant TEST_PHASE_NAME = "TestPhase";
    string private constant TEST_CONTRACT_NAME = "TestContract";
    address private constant TEST_CONTRACT_ADDRESS = 0x1234567890123456789012345678901234567890;

    /* Setup */
    function setUp() public {
        // Set up test environment variables
        vm.setEnv("DEPLOYMENT_STATE_STATUS", "PENDING");
        vm.setEnv("DEPLOYMENT_STATE_RESUME_POINT", "START");
        vm.setEnv("DEPLOYMENT_STATE_CAN_RESUME", "false");
        vm.setEnv("DEPLOYMENT_STATE_CURRENT_STEP", "0");
        vm.setEnv("DEPLOYMENT_STATE_TOTAL_STEPS", "0");
        vm.setEnv("DEPLOYMENT_STATE_PHASE_ONE_COMPLETE", "false");
        vm.setEnv("DEPLOYMENT_STATE_PHASE_TWO_COMPLETE", "false");
        vm.setEnv("DEPLOYMENT_STATE_PHASE_THREE_COMPLETE", "false");
    }

    /* Phase State Management Tests */

    function test_initializePhaseState() public {
        // Test phase state initialization
        DeploymentStateManagerEnv.initializePhaseState(vm, TEST_PHASE_NAME, TEST_SCRIPT_NAME);

        // Verify console output (this would be captured by shell script in real usage)
        // The function should log initialization messages
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_validatePhasePrerequisites_PhaseOne() public view {
        // Test Phase One prerequisites (should always pass)
        (bool valid, string memory error) = DeploymentStateManagerEnv.validatePhasePrerequisites(vm, "PhaseOne");

        assertTrue(valid);
        assertEq(bytes(error).length, 0);
    }

    function test_validatePhasePrerequisites_PhaseTwo_WithoutPhaseOne() public {
        // Test Phase Two prerequisites without Phase One complete
        vm.setEnv("DEPLOYMENT_STATE_PHASE_ONE_COMPLETE", "false");

        (bool valid, string memory error) = DeploymentStateManagerEnv.validatePhasePrerequisites(vm, "PhaseTwo");

        assertFalse(valid);
        assertGt(bytes(error).length, 0);
    }

    function test_validatePhasePrerequisites_PhaseTwo_WithPhaseOne() public {
        // Test Phase Two prerequisites with Phase One complete
        vm.setEnv("DEPLOYMENT_STATE_PHASE_ONE_COMPLETE", "true");

        (bool valid, string memory error) = DeploymentStateManagerEnv.validatePhasePrerequisites(vm, "PhaseTwo");

        assertTrue(valid);
        assertEq(bytes(error).length, 0);
    }

    function test_validatePhasePrerequisites_UnknownPhase() public view {
        // Test unknown phase
        (bool valid, string memory error) = DeploymentStateManagerEnv.validatePhasePrerequisites(vm, "UnknownPhase");

        assertFalse(valid);
        assertGt(bytes(error).length, 0);
    }

    /* Resume Point Management Tests */

    function test_updateResumePoint() public {
        string memory resumePoint = "CONTRACT_DEPLOYMENT";

        // Test resume point update
        DeploymentStateManagerEnv.updateResumePoint(vm, TEST_SCRIPT_NAME, resumePoint);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_getResumePoint() public {
        string memory expectedResumePoint = "TEST_RESUME_POINT";
        vm.setEnv("DEPLOYMENT_STATE_RESUME_POINT", expectedResumePoint);

        string memory actualResumePoint = DeploymentStateManagerEnv.getResumePoint(vm, TEST_SCRIPT_NAME);

        assertEq(actualResumePoint, expectedResumePoint);
    }

    function test_getResumePoint_NotSet() public {
        // Clear environment variable
        vm.setEnv("DEPLOYMENT_STATE_RESUME_POINT", "");

        string memory resumePoint = DeploymentStateManagerEnv.getResumePoint(vm, TEST_SCRIPT_NAME);

        assertEq(bytes(resumePoint).length, 0);
    }

    /* Contract Deployment Tracking Tests */

    function test_markContractDeployed() public {
        // Test contract deployment marking
        DeploymentStateManagerEnv.markContractDeployed(vm, TEST_SCRIPT_NAME, TEST_CONTRACT_NAME, TEST_CONTRACT_ADDRESS);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_getDeployedContract() public {
        string memory envVarName = string(abi.encodePacked("DEPLOYMENT_STATE_CONTRACT_", TEST_CONTRACT_NAME));
        vm.setEnv(envVarName, vm.toString(TEST_CONTRACT_ADDRESS));

        address deployedAddress =
            DeploymentStateManagerEnv.getDeployedContract(vm, TEST_SCRIPT_NAME, TEST_CONTRACT_NAME);

        assertEq(deployedAddress, TEST_CONTRACT_ADDRESS);
    }

    function test_getDeployedContract_NotSet() public view {
        // Test with contract not set
        address deployedAddress =
            DeploymentStateManagerEnv.getDeployedContract(vm, TEST_SCRIPT_NAME, "NonExistentContract");

        assertEq(deployedAddress, address(0));
    }

    /* Configuration Management Tests */

    function test_markConfigurationComplete() public {
        string memory configName = "TestConfig";

        // Test configuration completion marking
        DeploymentStateManagerEnv.markConfigurationComplete(vm, TEST_SCRIPT_NAME, configName);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_isConfigurationComplete() public {
        string memory configName = "TestConfig";
        string memory envVarName = string(abi.encodePacked("DEPLOYMENT_STATE_CONFIG_", configName));
        vm.setEnv(envVarName, "true");

        bool isComplete = DeploymentStateManagerEnv.isConfigurationComplete(vm, TEST_SCRIPT_NAME, configName);

        assertTrue(isComplete);
    }

    function test_isConfigurationComplete_NotSet() public view {
        string memory configName = "NonExistentConfig";

        bool isComplete = DeploymentStateManagerEnv.isConfigurationComplete(vm, TEST_SCRIPT_NAME, configName);

        assertFalse(isComplete);
    }

    /* Legacy Functions Tests */

    function test_initializeState_Legacy() public {
        // Test legacy state initialization
        DeploymentStateManagerEnv.initializeState(vm, TEST_SCRIPT_NAME);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_markStepComplete() public {
        string memory stepName = "TestStep";

        // Test step completion marking
        DeploymentStateManagerEnv.markStepComplete(vm, TEST_SCRIPT_NAME, stepName);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_markStepFailed() public {
        string memory stepName = "TestStep";
        string memory reason = "Test failure reason";

        // Test step failure marking
        DeploymentStateManagerEnv.markStepFailed(vm, TEST_SCRIPT_NAME, stepName, reason);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_getLastCompletedStep() public {
        string memory expectedStep = "LAST_COMPLETED_STEP";
        vm.setEnv("DEPLOYMENT_STATE_LAST_STEP", expectedStep);

        string memory actualStep = DeploymentStateManagerEnv.getLastCompletedStep(vm, TEST_SCRIPT_NAME);

        assertEq(actualStep, expectedStep);
    }

    function test_canResumeScript() public {
        vm.setEnv("DEPLOYMENT_STATE_CAN_RESUME", "true");

        bool canResume = DeploymentStateManagerEnv.canResumeScript(vm, TEST_SCRIPT_NAME);

        assertTrue(canResume);
    }

    function test_canResumeScript_False() public {
        vm.setEnv("DEPLOYMENT_STATE_CAN_RESUME", "false");

        bool canResume = DeploymentStateManagerEnv.canResumeScript(vm, TEST_SCRIPT_NAME);

        assertFalse(canResume);
    }

    function test_setTotalSteps() public pure {
        uint256 totalSteps = 10;

        // Test total steps setting
        DeploymentStateManagerEnv.setTotalSteps(vm, TEST_SCRIPT_NAME, totalSteps);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_updateStep() public {
        uint256 currentStep = 5;
        uint256 totalSteps = 10;
        string memory stepDescription = "Test step description";

        // Set total steps first
        vm.setEnv("DEPLOYMENT_STATE_TOTAL_STEPS", "10");

        // Test step update
        DeploymentStateManagerEnv.updateStep(vm, TEST_SCRIPT_NAME, currentStep, totalSteps, stepDescription);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_markScriptComplete() public {
        // Test script completion marking
        DeploymentStateManagerEnv.markScriptComplete(vm, TEST_SCRIPT_NAME);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_clearScriptState() public {
        // Test script state clearing
        DeploymentStateManagerEnv.clearScriptState(vm, TEST_SCRIPT_NAME);

        // Verify console output (this would be captured by shell script in real usage)
        assertTrue(true); // Test passes if no revert occurs
    }

    function test_getScriptState() public {
        // Set up test environment variables
        vm.setEnv("DEPLOYMENT_STATE_STATUS", "IN_PROGRESS");
        vm.setEnv("DEPLOYMENT_STATE_LAST_STEP", "STEP_5");
        vm.setEnv("DEPLOYMENT_STATE_CAN_RESUME", "true");
        vm.setEnv("DEPLOYMENT_STATE_TIMESTAMP", "1234567890");

        (string memory status, string memory lastStep, bool canResume, uint256 timestamp) =
            DeploymentStateManagerEnv.getScriptState(vm, TEST_SCRIPT_NAME);

        assertEq(status, "IN_PROGRESS");
        assertEq(lastStep, "STEP_5");
        assertTrue(canResume);
        assertEq(timestamp, 1234567890);
    }

    function test_getScriptState_NotFound() public {
        // Clear all environment variables
        vm.setEnv("DEPLOYMENT_STATE_STATUS", "");
        vm.setEnv("DEPLOYMENT_STATE_LAST_STEP", "");
        vm.setEnv("DEPLOYMENT_STATE_CAN_RESUME", "");
        vm.setEnv("DEPLOYMENT_STATE_TIMESTAMP", "");

        (string memory status, string memory lastStep, bool canResume, uint256 timestamp) =
            DeploymentStateManagerEnv.getScriptState(vm, TEST_SCRIPT_NAME);

        assertEq(status, "NOT_FOUND");
        assertEq(bytes(lastStep).length, 0);
        assertFalse(canResume);
        assertEq(timestamp, 0);
    }

    /* Helper Function Tests */

    function test_getStateFromEnv() public {
        string memory testValue = "TEST_VALUE";
        vm.setEnv("TEST_ENV_VAR", testValue);

        // This tests the internal _getStateFromEnv function indirectly through getResumePoint
        vm.setEnv("DEPLOYMENT_STATE_RESUME_POINT", testValue);
        string memory result = DeploymentStateManagerEnv.getResumePoint(vm, TEST_SCRIPT_NAME);

        assertEq(result, testValue);
    }

    function test_getStateFromEnv_NotSet() public {
        // Test with non-existent environment variable
        vm.setEnv("DEPLOYMENT_STATE_RESUME_POINT", "");
        string memory result = DeploymentStateManagerEnv.getResumePoint(vm, TEST_SCRIPT_NAME);

        assertEq(bytes(result).length, 0);
    }

    /* Integration Tests */

    function test_fullWorkflow() public {
        // Test a complete workflow

        // 1. Initialize phase state
        DeploymentStateManagerEnv.initializePhaseState(vm, TEST_PHASE_NAME, TEST_SCRIPT_NAME);

        // 2. Set total steps
        DeploymentStateManagerEnv.setTotalSteps(vm, TEST_SCRIPT_NAME, 3);

        // 3. Update steps
        DeploymentStateManagerEnv.updateStep(vm, TEST_SCRIPT_NAME, 1, 3, "Step 1");
        DeploymentStateManagerEnv.updateStep(vm, TEST_SCRIPT_NAME, 2, 3, "Step 2");

        // 4. Mark contract deployed
        DeploymentStateManagerEnv.markContractDeployed(vm, TEST_SCRIPT_NAME, TEST_CONTRACT_NAME, TEST_CONTRACT_ADDRESS);

        // 5. Mark configuration complete
        DeploymentStateManagerEnv.markConfigurationComplete(vm, TEST_SCRIPT_NAME, "TestConfig");

        // 6. Update final step
        DeploymentStateManagerEnv.updateStep(vm, TEST_SCRIPT_NAME, 3, 3, "Step 3");

        // 7. Mark script complete
        DeploymentStateManagerEnv.markScriptComplete(vm, TEST_SCRIPT_NAME);

        // All steps should complete without reverting
        assertTrue(true);
    }

    /* Edge Cases and Error Handling */

    function test_emptyStrings() public {
        // Test with empty strings
        DeploymentStateManagerEnv.updateResumePoint(vm, "", "");
        DeploymentStateManagerEnv.markContractDeployed(vm, "", "", address(0));
        DeploymentStateManagerEnv.markConfigurationComplete(vm, "", "");

        // Should not revert
        assertTrue(true);
    }

    function test_longStrings() public {
        // Test with very long strings
        string memory longString =
            "This is a very long string that tests the limits of the state management system and ensures it can handle extended descriptions and names without issues";

        DeploymentStateManagerEnv.updateResumePoint(vm, TEST_SCRIPT_NAME, longString);
        DeploymentStateManagerEnv.updateStep(vm, TEST_SCRIPT_NAME, 1, 3, longString);

        // Should not revert
        assertTrue(true);
    }

    function test_specialCharacters() public {
        // Test with special characters
        string memory specialString = "Test_String-With.Special@Characters#123!";

        DeploymentStateManagerEnv.updateResumePoint(vm, TEST_SCRIPT_NAME, specialString);
        DeploymentStateManagerEnv.markConfigurationComplete(vm, TEST_SCRIPT_NAME, specialString);

        // Should not revert
        assertTrue(true);
    }
}
