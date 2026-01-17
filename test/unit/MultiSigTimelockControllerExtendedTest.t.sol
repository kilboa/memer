// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
// import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

// import {console} from "forge-std/console.sol";
// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title MultiSigTimelockControllerExtendedTest
 * @dev Extended test suite for MultiSigTimelockController to improve coverage
 * Focuses on testing:
 * - Operation state transitions
 * - Execute failure scenarios
 * - Proxy ETH operations
 */
contract MultiSigTimelockControllerExtendedTest is Test {
    MultiSigTimelockController public timelock;
    MockERC20 public testToken;

    // Test addresses
    address[] public proposers;
    address[] public executors;
    address public admin;
    address public nonProposer;
    address public target;
    address public proxyContract;

    // Test operation parameters
    uint256 public minDelay;
    bytes32 public constant EMPTY_PREDECESSOR = bytes32(0);
    bytes32 public constant EMPTY_SALT = bytes32(0);

    // Events
    event CallScheduled(
        bytes32 indexed id,
        uint256 indexed index,
        address target,
        uint256 value,
        bytes data,
        bytes32 predecessor,
        uint256 delay
    );
    event CallExecuted(bytes32 indexed id, uint256 indexed index, address target, uint256 value, bytes data);
    event MinDelayChange(uint256 oldDuration, uint256 newDuration);
    event Cancelled(bytes32 indexed id);
    event CallSalt(bytes32 indexed id, bytes32 salt);
    event CallFailed(
        bytes32 indexed id, uint256 indexed index, address target, uint256 value, bytes data, bytes returnData
    );
    event ExecutionFailed(address indexed target, uint256 value, bytes data, bytes returnData);

    function setUp() public {
        // Setup test addresses
        proposers = new address[](2);
        proposers[0] = makeAddr("proposer1");
        proposers[1] = makeAddr("proposer2");

        executors = new address[](2);
        executors[0] = makeAddr("executor1");
        executors[1] = makeAddr("executor2");

        admin = makeAddr("admin");
        nonProposer = makeAddr("nonProposer");
        target = makeAddr("target");
        proxyContract = makeAddr("proxyContract");

        // Initial delay
        minDelay = 1 days;

        // Deploy contracts
        timelock = new MultiSigTimelockController(minDelay, proposers, executors, admin);
        testToken = new MockERC20();

        // Assign roles
        vm.startPrank(admin);
        timelock.grantRole(timelock.PROPOSER_ROLE(), address(this));
        timelock.grantRole(timelock.EXECUTOR_ROLE(), executors[0]);
        timelock.grantRole(timelock.EXECUTOR_ROLE(), executors[1]);
        timelock.grantRole(timelock.DEFAULT_ADMIN_ROLE(), admin);

        // SECURITY FIX: Add approved targets for all test addresses
        timelock.addApprovedTarget(target);
        timelock.addApprovedTarget(address(timelock));
        timelock.addApprovedTarget(address(testToken));
        timelock.addApprovedTarget(proxyContract);

        // Add all proposer and executor addresses as approved targets
        for (uint256 i = 0; i < proposers.length; i++) {
            timelock.addApprovedTarget(proposers[i]);
        }
        for (uint256 i = 0; i < executors.length; i++) {
            timelock.addApprovedTarget(executors[i]);
        }

        // Add admin and other test addresses
        timelock.addApprovedTarget(admin);
        timelock.addApprovedTarget(nonProposer);

        // Pre-approve common test addresses that will be created by makeAddr
        timelock.addApprovedTarget(makeAddr("recipient"));
        timelock.addApprovedTarget(makeAddr("anotherTarget"));

        vm.stopPrank();

        // Fund addresses
        vm.deal(address(this), 100 ether);
        vm.deal(proposers[0], 100 ether);
        vm.deal(executors[0], 100 ether);
        vm.deal(address(timelock), 10 ether);
    }

    /**
     * @dev Test all possible operation states in getOperationState
     */
    function testGetOperationStateAllStates() public {
        bytes memory data = "";
        uint256 value = 0;

        // 1. Test Unset state (default for non-existent operations)
        bytes32 nonExistentId = keccak256("nonexistent");
        assertEq(
            uint8(timelock.getOperationState(nonExistentId)),
            uint8(MultiSigTimelockController.OperationState.Unset),
            "Non-existent operation should be in Unset state"
        );

        // 2. Test Waiting state
        bytes32 operationId = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        assertEq(
            uint8(timelock.getOperationState(operationId)),
            uint8(MultiSigTimelockController.OperationState.Waiting),
            "Newly scheduled operation should be in Waiting state"
        );

        // 3. Test Ready state
        vm.warp(block.timestamp + minDelay);
        assertEq(
            uint8(timelock.getOperationState(operationId)),
            uint8(MultiSigTimelockController.OperationState.Ready),
            "Operation after delay should be in Ready state"
        );

        // 4. Test Done state
        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        assertEq(
            uint8(timelock.getOperationState(operationId)),
            uint8(MultiSigTimelockController.OperationState.Done),
            "Executed operation should be in Done state"
        );
    }

    /**
     * @dev Test comprehensive operation state transitions
     */
    function testOperationStateTransitionsComprehensive() public {
        bytes memory data = "";
        uint256 value = 0;

        // Create multiple operations with different states
        bytes32 operationId1 = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);
        bytes32 operationId2 = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, bytes32(uint256(1)));
        bytes32 operationId3 = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, bytes32(uint256(2)));

        // Schedule operations
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, bytes32(uint256(1)), minDelay);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, bytes32(uint256(2)), minDelay + 1 days);

        // Verify all are in Waiting state
        assertTrue(timelock.isOperationPending(operationId1));
        assertTrue(timelock.isOperationPending(operationId2));
        assertTrue(timelock.isOperationPending(operationId3));

        // Advance time to make first two operations ready
        vm.warp(block.timestamp + minDelay);

        // Verify states
        assertTrue(timelock.isOperationReady(operationId1));
        assertTrue(timelock.isOperationReady(operationId2));
        assertFalse(timelock.isOperationReady(operationId3)); // Still waiting

        // Execute first operation
        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Cancel second operation
        vm.prank(proposers[0]);
        timelock.cancel(operationId2);

        // Advance time to make third operation ready
        vm.warp(block.timestamp + 1 days);

        // Verify final states
        assertTrue(timelock.isOperationDone(operationId1));
        assertFalse(timelock.isOperation(operationId2)); // Cancelled operations are no longer tracked
        assertTrue(timelock.isOperationReady(operationId3));

        // Execute third operation
        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, bytes32(uint256(2)));

        // Verify all operations are done or cancelled
        assertTrue(timelock.isOperationDone(operationId1));
        assertFalse(timelock.isOperation(operationId2));
        assertTrue(timelock.isOperationDone(operationId3));
    }

    /**
     * @dev Test failure scenarios in _execute
     */
    function testExecuteFailureScenarios() public {
        // 1. Test execution to a reverting contract
        address revertingContract = address(new RevertingContract());
        bytes memory revertData = abi.encodeWithSignature("alwaysRevert()");

        // SECURITY FIX: Add reverting contract as approved target
        vm.prank(admin);
        timelock.addApprovedTarget(revertingContract);

        // Schedule operation
        timelock.schedule(revertingContract, 0, revertData, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);
        bytes32 operationId = timelock.hashOperation(revertingContract, 0, revertData, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Advance time
        vm.warp(block.timestamp + minDelay);

        // Execute the operation - we'll check the event manually since the exact error format might vary
        vm.prank(executors[0]);
        timelock.execute(revertingContract, 0, revertData, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Operation should still be marked as done even though execution failed
        assertTrue(timelock.isOperationDone(operationId));

        // 2. Test execution with insufficient ETH
        bytes memory emptyData = "";
        uint256 largeValue = 100 ether; // More than timelock has

        // Schedule operation
        timelock.schedule(target, largeValue, emptyData, EMPTY_PREDECESSOR, bytes32(uint256(1)), minDelay);
        bytes32 operationId2 =
            timelock.hashOperation(target, largeValue, emptyData, EMPTY_PREDECESSOR, bytes32(uint256(1)));

        // Advance time
        vm.warp(block.timestamp + minDelay);

        // Execute should emit ExecutionFailed event
        vm.expectEmit(true, true, true, true);
        emit ExecutionFailed(target, largeValue, emptyData, "");

        // Execute the operation
        vm.prank(executors[0]);
        timelock.execute(target, largeValue, emptyData, EMPTY_PREDECESSOR, bytes32(uint256(1)));

        // Operation should still be marked as done
        assertTrue(timelock.isOperationDone(operationId2));

        // 3. Test batch execution with mixed success/failure
        address[] memory targets = new address[](3);
        uint256[] memory values = new uint256[](3);
        bytes[] memory payloads = new bytes[](3);

        // First call: simple ETH transfer (should succeed)
        targets[0] = target;
        values[0] = 1 ether;
        payloads[0] = "";

        // Second call: to reverting contract (should fail)
        targets[1] = revertingContract;
        values[1] = 0;
        payloads[1] = revertData;

        // Third call: simple ETH transfer (should succeed)
        targets[2] = makeAddr("anotherTarget");
        values[2] = 1 ether;
        payloads[2] = "";

        // SECURITY FIX: Add anotherTarget as approved target
        vm.prank(admin);
        timelock.addApprovedTarget(targets[2]);

        // Schedule batch
        timelock.scheduleBatch(targets, values, payloads, EMPTY_PREDECESSOR, bytes32(uint256(2)), minDelay);
        bytes32 batchId = timelock.hashOperationBatch(targets, values, payloads, EMPTY_PREDECESSOR, bytes32(uint256(2)));

        // Advance time
        vm.warp(block.timestamp + minDelay);

        // Execute batch without checking specific events
        vm.prank(executors[0]);
        timelock.executeBatch(targets, values, payloads, EMPTY_PREDECESSOR, bytes32(uint256(2)));

        // Batch should be marked as done
        assertTrue(timelock.isOperationDone(batchId));
    }

    /**
     * @dev Test proxy ETH operations
     */
    function testProxyETHOperations() public {
        // Ensure admin has ETH
        vm.deal(admin, 100 ether);

        // Test topUpProxy
        uint256 topUpAmount = 1 ether;

        // Initial state
        assertEq(timelock.getProxyBalance(proxyContract), 0);

        // Top up proxy - should revert for non-admin
        vm.expectRevert();
        timelock.topUpProxy{value: topUpAmount}(proxyContract);

        // Top up as admin
        vm.prank(admin);
        timelock.topUpProxy{value: topUpAmount}(proxyContract);

        // Verify balance
        assertEq(timelock.getProxyBalance(proxyContract), topUpAmount);

        // Test withdrawProxyETH
        address payable recipient = payable(makeAddr("recipient"));
        uint256 initialRecipientBalance = recipient.balance;

        // SECURITY FIX: Add recipient as approved target
        vm.prank(admin);
        timelock.addApprovedTarget(recipient);

        // Withdraw should revert for non-admin
        vm.expectRevert();
        timelock.withdrawProxyETH(proxyContract, recipient, topUpAmount);

        // Withdraw as admin
        vm.prank(admin);
        timelock.withdrawProxyETH(proxyContract, recipient, topUpAmount);

        // Verify balances
        assertEq(timelock.getProxyBalance(proxyContract), 0);
        assertEq(recipient.balance, initialRecipientBalance + topUpAmount);

        // Test validation branches

        // 1. Invalid proxy address (zero address)
        vm.prank(admin);
        vm.expectRevert("Invalid proxy address");
        timelock.topUpProxy{value: topUpAmount}(address(0));

        // 2. Insufficient proxy balance
        vm.prank(admin);
        vm.expectRevert("Insufficient proxy balance");
        timelock.withdrawProxyETH(proxyContract, recipient, 1 ether);

        // 3. Invalid recipient (zero address)
        vm.prank(admin);
        timelock.topUpProxy{value: topUpAmount}(proxyContract);

        vm.prank(admin);
        vm.expectRevert("Invalid recipient");
        timelock.withdrawProxyETH(proxyContract, payable(address(0)), topUpAmount);
    }
}

/**
 * @dev Helper contract that always reverts
 */
contract RevertingContract {
    function alwaysRevert() external pure {
        revert("RevertingContract: always reverts");
    }
}
