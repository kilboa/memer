// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {console} from "forge-std/console.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract MultiSigTimelockControllerTest is Test {
    MultiSigTimelockController public timelock;
    MockERC20 public testToken;

    // Test addresses
    address[] public proposers;
    address[] public executors;
    address public admin;
    address public nonProposer;
    address public target;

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

        // Initial delay
        minDelay = 1 days;

        // Deploy contracts
        timelock = new MultiSigTimelockController(minDelay, proposers, executors, admin);
        testToken = new MockERC20();

        // Assign roles
        vm.startPrank(admin);

        //timelock.grantRole(timelock.PROPOSER_ROLE(), proposers[0]);
        timelock.grantRole(timelock.PROPOSER_ROLE(), address(this));
        timelock.grantRole(timelock.EXECUTOR_ROLE(), executors[0]);
        timelock.grantRole(timelock.EXECUTOR_ROLE(), executors[1]);
        timelock.grantRole(timelock.DEFAULT_ADMIN_ROLE(), admin);

        // SECURITY FIX: Add approved targets for all test addresses
        timelock.addApprovedTarget(target);
        timelock.addApprovedTarget(address(timelock));
        timelock.addApprovedTarget(address(testToken));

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
        timelock.addApprovedTarget(makeAddr("newProposer"));
        timelock.addApprovedTarget(makeAddr("recipient1"));
        timelock.addApprovedTarget(makeAddr("recipient2"));

        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]), "Proposer1 should have PROPOSER_ROLE");
        assertTrue(timelock.hasRole(timelock.EXECUTOR_ROLE(), executors[0]), "Executor1 should have EXECUTOR_ROLE");

        vm.stopPrank();

        // Fund addresses
        vm.deal(address(this), 100 ether);
        vm.deal(proposers[0], 100 ether);
        vm.deal(executors[0], 100 ether);

        // Verify roles
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]), "Proposer role not assigned to proposer1");
        assertTrue(timelock.hasRole(timelock.EXECUTOR_ROLE(), executors[0]), "Executor role not assigned to executor1");
        assertTrue(timelock.hasRole(timelock.DEFAULT_ADMIN_ROLE(), admin), "Admin role not assigned to admin");
    }

    // Test basic setup
    function testInitialSetup() public view {
        assertEq(timelock.getMinDelay(), minDelay);
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]));
        assertTrue(timelock.hasRole(timelock.EXECUTOR_ROLE(), executors[0]));
        assertTrue(timelock.hasRole(timelock.DEFAULT_ADMIN_ROLE(), admin));
    }

    // Test delay update restrictions
    function test_RevertWhen_UnauthorizedDelayUpdate() public {
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSignature("MultiSigTimelockController__TimelockUnauthorizedCaller(address)", admin)
        );
        timelock.updateDelay(2 days);
    }

    function testProposerRole() public view {
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]), "Proposer1 should have PROPOSER_ROLE");
    }

    function testRoleCheck() public {
        vm.startPrank(proposers[0]);
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]), "Proposer role not set correctly");
        vm.stopPrank();
    }

    function testScheduleMinimal() public {
        vm.startPrank(proposers[0]);
        bytes memory data = "";
        timelock.schedule(target, 0, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);
        vm.stopPrank();

        // Validate state changes
        bytes32 operationId = timelock.hashOperation(target, 0, data, EMPTY_PREDECESSOR, EMPTY_SALT);
        assertTrue(timelock.isOperationPending(operationId), "Operation should be pending");
    }

    // Test scheduling
    function testScheduleOperation() public {
        // Use the first proposer from setUp
        vm.startPrank(proposers[0]);

        bytes memory data = "";
        uint256 value = 0;

        bytes32 operationId = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        vm.expectEmit(true, true, true, true);

        emit CallScheduled(operationId, 0, target, value, data, EMPTY_PREDECESSOR, minDelay);

        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        assertTrue(timelock.isOperationPending(operationId));

        vm.stopPrank();
    }

    // Test scheduling with non-proposer should revert
    function test_RevertWhen_NonProposerSchedules() public {
        bytes memory data = "";
        uint256 value = 0;

        vm.startPrank(nonProposer);
        vm.expectRevert(
            abi.encodeWithSignature(
                "AccessControlUnauthorizedAccount(address,bytes32)", nonProposer, timelock.PROPOSER_ROLE()
            )
        );
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.stopPrank();
    }

    // Test operation state transitions
    function testOperationStateTransitions() public {
        bytes memory data = "";
        uint256 value = 0;

        // Debug: Log the role of proposers[0]
        console.log("Proposer1 Address:", proposers[0]);
        console.log("Proposer1 Has Role:", timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]));

        // Debug: Ensure proposer has PROPOSER_ROLE
        require(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]), "Proposer1 does not have PROPOSER_ROLE");

        // Schedule operation
        vm.prank(proposers[0]);
        bytes32 operationId = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        console.logBytes32(operationId);

        // Attempt to schedule the operation
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        // Check initial state
        assertTrue(timelock.isOperationPending(operationId));
        assertFalse(timelock.isOperationReady(operationId));

        // Advance time
        vm.warp(block.timestamp + minDelay);

        // Check ready state
        assertTrue(timelock.isOperationReady(operationId));

        // Debug: Log executor1 address and role
        console.log("Executor1 Address:", executors[0]);
        console.log("Executor1 Has Role:", timelock.hasRole(timelock.EXECUTOR_ROLE(), executors[0]));

        // Execute
        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Check done state
        assertTrue(timelock.isOperationDone(operationId));
    }

    // Test batch operations
    function testBatchOperations() public {
        address[] memory targets = new address[](2);
        targets[0] = target;
        targets[1] = target;

        uint256[] memory values = new uint256[](2);
        values[0] = 0;
        values[1] = 0;

        bytes[] memory payloads = new bytes[](2);
        payloads[0] = "";
        payloads[1] = "";

        vm.prank(proposers[0]);
        timelock.scheduleBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        bytes32 operationId = timelock.hashOperationBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT);

        vm.warp(block.timestamp + minDelay);

        vm.prank(executors[0]);
        timelock.executeBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT);

        assertTrue(timelock.isOperationDone(operationId));
    }

    // Test cancellation
    function testCancelOperation() public {
        bytes memory data = "";
        uint256 value = 0;

        vm.prank(proposers[0]);
        bytes32 operationId = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.prank(proposers[0]);
        timelock.cancel(operationId);

        assertFalse(timelock.isOperationPending(operationId));
    }

    // Test predecessor dependency
    function test_RevertWhen_PredecessorNotExecuted() public {
        bytes memory data = "";
        uint256 value = 0;

        // Schedule first operation
        vm.prank(proposers[0]);
        bytes32 operation1Id = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        // Schedule second operation with the first operation as predecessor
        timelock.hashOperation(target, value, data, operation1Id, EMPTY_SALT);
        vm.prank(proposers[0]);
        timelock.schedule(target, value, data, operation1Id, EMPTY_SALT, minDelay);

        // Advance time to make operations ready
        vm.warp(block.timestamp + minDelay);

        // Try to execute second operation with unexecuted predecessor
        vm.prank(executors[0]);
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigTimelockController.MultiSigTimelockController__TimelockUnexecutedPredecessor.selector,
                operation1Id
            )
        );
        timelock.execute(target, value, data, operation1Id, EMPTY_SALT);
    }

    // Test minimum delay enforcement
    function test_RevertWhen_InsufficientDelay() public {
        bytes memory data = "";
        uint256 value = 0;

        vm.prank(proposers[0]);
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigTimelockController.MultiSigTimelockController__TimelockInsufficientDelay.selector,
                minDelay - 1 hours,
                minDelay
            )
        );

        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay - 1 hours);
    }

    // Test receive function
    function testReceiveEther() public {
        payable(address(timelock)).transfer(1 ether);
        assertEq(address(timelock).balance, 1 ether);
    }

    // Test revoking roles
    function testRevokeRoles() public {
        vm.startPrank(admin);
        timelock.revokeRole(timelock.PROPOSER_ROLE(), proposers[0]);
        assertFalse(timelock.hasRole(timelock.PROPOSER_ROLE(), proposers[0]));
        vm.stopPrank();
    }

    // Test granting roles through timelock itself
    function testTimelockGrantRole() public {
        address newProposer = makeAddr("newProposer");

        // Create call data for granting role
        bytes memory data = abi.encodeCall(AccessControl.grantRole, (timelock.PROPOSER_ROLE(), newProposer));

        vm.prank(proposers[0]);
        timelock.schedule(address(timelock), 0, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        vm.prank(executors[0]);
        timelock.execute(address(timelock), 0, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), newProposer));
    }

    function test_RevertWhen_ExecutingNotReadyOperation() public {
        bytes memory data = "";
        uint256 value = 0;

        vm.prank(proposers[0]);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        bytes32 operationId = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Try to execute before delay has passed
        vm.prank(executors[0]);
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigTimelockController.MultiSigTimelockController__TimelockUnexpectedOperationState.selector,
                operationId,
                uint256(uint256(1) << uint256(MultiSigTimelockController.OperationState.Ready))
            )
        );
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);
    }

    function test_RevertWhen_ExecutingDoneOperation() public {
        bytes memory data = "";
        uint256 value = 0;

        vm.prank(proposers[0]);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Try to execute again
        vm.prank(executors[0]);
        vm.expectRevert();
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);
    }

    function test_RevertWhen_BatchOperationWithInvalidLength() public {
        address[] memory targets = new address[](2);
        targets[0] = target;
        targets[1] = target;

        uint256[] memory values = new uint256[](1); // Mismatched length
        values[0] = 0;

        bytes[] memory payloads = new bytes[](2);
        payloads[0] = "";
        payloads[1] = "";

        vm.prank(proposers[0]);
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigTimelockController.MultiSigTimelockController__TimelockInvalidOperationLength.selector, 2, 2, 1
            )
        );
        timelock.scheduleBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);
    }

    function testBatchOperationWithPredecessor() public {
        // First batch
        address[] memory targets1 = new address[](1);
        targets1[0] = target;
        uint256[] memory values1 = new uint256[](1);
        values1[0] = 0;
        bytes[] memory payloads1 = new bytes[](1);
        payloads1[0] = "";

        // Second batch
        address[] memory targets2 = new address[](1);
        targets2[0] = target;
        uint256[] memory values2 = new uint256[](1);
        values2[0] = 0;
        bytes[] memory payloads2 = new bytes[](1);
        payloads2[0] = "";

        // Schedule first batch
        vm.prank(proposers[0]);
        timelock.scheduleBatch(targets1, values1, payloads1, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);
        bytes32 batch1Id = timelock.hashOperationBatch(targets1, values1, payloads1, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Schedule second batch with first as predecessor
        vm.prank(proposers[0]);
        timelock.scheduleBatch(targets2, values2, payloads2, batch1Id, EMPTY_SALT, minDelay);

        // Execute first batch
        vm.warp(block.timestamp + minDelay);
        vm.prank(executors[0]);
        timelock.executeBatch(targets1, values1, payloads1, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Execute second batch
        vm.prank(executors[0]);
        timelock.executeBatch(targets2, values2, payloads2, batch1Id, EMPTY_SALT);
    }

    function testOperationWithSalt() public {
        bytes memory data = "";
        uint256 value = 0;
        bytes32 salt = keccak256("SALT");

        vm.prank(proposers[0]);

        vm.expectEmit(true, true, true, true);
        emit CallSalt(timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, salt), salt);

        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, salt, minDelay);
    }

    function testDifferentSaltsCreateDifferentOperations() public view {
        bytes memory data = "";
        uint256 value = 0;
        bytes32 salt1 = keccak256("SALT1");
        bytes32 salt2 = keccak256("SALT2");

        bytes32 op1 = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, salt1);
        bytes32 op2 = timelock.hashOperation(target, value, data, EMPTY_PREDECESSOR, salt2);

        assertFalse(op1 == op2, "Operations should be different with different salts");
    }

    function testExecuteWithValue() public {
        uint256 value = 1 ether;
        bytes memory data = "";

        // Fund the timelock contract
        vm.deal(address(timelock), value);

        vm.prank(proposers[0]);
        timelock.schedule(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        uint256 targetInitialBalance = address(target).balance;

        vm.warp(block.timestamp + minDelay);
        vm.prank(executors[0]);
        timelock.execute(target, value, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        assertEq(address(target).balance, targetInitialBalance + value);
    }

    function testTimelockTokenTransfer() public {
        // First, let's set up the test token with some initial balance
        uint256 transferAmount = 1000 * 10 ** 18; // 1000 tokens
        testToken.mint(address(timelock), transferAmount);

        // Prepare the token transfer call data
        bytes memory data = abi.encodeCall(IERC20.transfer, (target, transferAmount));

        // Schedule the token transfer through timelock
        vm.prank(proposers[0]);
        timelock.schedule(
            address(testToken), // target is the token contract
            0, // no ETH value
            data,
            EMPTY_PREDECESSOR,
            EMPTY_SALT,
            minDelay
        );

        // Fast forward time to when the operation becomes executable
        vm.warp(block.timestamp + minDelay);

        // Execute the transfer
        vm.prank(executors[0]);
        timelock.execute(address(testToken), 0, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Verify the transfer occurred
        assertEq(testToken.balanceOf(target), transferAmount, "Target should receive tokens");
        assertEq(testToken.balanceOf(address(timelock)), 0, "Timelock should have no tokens left");
    }

    function testTimelockTokenApproval() public {
        // Test approving a spender to use tokens held by the timelock
        uint256 approvalAmount = 500 * 10 ** 18; // 500 tokens

        // Prepare the approval call data
        bytes memory data = abi.encodeCall(IERC20.approve, (target, approvalAmount));

        // Schedule the approval
        vm.prank(proposers[0]);
        timelock.schedule(address(testToken), 0, data, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        // Execute the approval
        vm.prank(executors[0]);
        timelock.execute(address(testToken), 0, data, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Verify the approval
        assertEq(testToken.allowance(address(timelock), target), approvalAmount, "Allowance should be set correctly");
    }

    function testTimelockTokenBatchTransfers() public {
        // Test multiple token transfers in a single batch
        uint256 transferAmount1 = 300 * 10 ** 18; // 300 tokens
        uint256 transferAmount2 = 700 * 10 ** 18; // 700 tokens
        testToken.mint(address(timelock), transferAmount1 + transferAmount2);

        // Create arrays for batch operation
        address[] memory targets = new address[](2);
        targets[0] = address(testToken);
        targets[1] = address(testToken);

        uint256[] memory values = new uint256[](2);
        values[0] = 0;
        values[1] = 0;

        // Prepare transfer data for two different recipients
        address recipient1 = makeAddr("recipient1");
        address recipient2 = makeAddr("recipient2");

        bytes[] memory payloads = new bytes[](2);
        payloads[0] = abi.encodeCall(IERC20.transfer, (recipient1, transferAmount1));
        payloads[1] = abi.encodeCall(IERC20.transfer, (recipient2, transferAmount2));

        // Schedule batch transfers
        vm.prank(proposers[0]);
        timelock.scheduleBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        // Execute batch transfers
        vm.prank(executors[0]);
        timelock.executeBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Verify transfers
        assertEq(testToken.balanceOf(recipient1), transferAmount1, "Recipient1 should receive correct amount");
        assertEq(testToken.balanceOf(recipient2), transferAmount2, "Recipient2 should receive correct amount");
        assertEq(testToken.balanceOf(address(timelock)), 0, "Timelock should have no tokens left");
    }

    function testInsufficientTokenBalance() public {
        // Skip minting any tokens to timelock
        bytes memory transferData = abi.encodeWithSignature(
            "transfer(address,uint256)",
            target,
            1000000000000000000000 // 1000 tokens
        );

        vm.prank(proposers[0]);
        timelock.schedule(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        // Execute and verify
        vm.prank(executors[0]);
        timelock.execute(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Verify no tokens were transferred
        assertEq(testToken.balanceOf(target), 0);
        assertEq(testToken.balanceOf(address(timelock)), 0);
    }

    function testTokenTransferWithPredecessor() public {
        uint256 transferAmount1 = 400 * 10 ** 18; // 400 tokens
        uint256 transferAmount2 = 600 * 10 ** 18; // 600 tokens
        testToken.mint(address(timelock), transferAmount1 + transferAmount2);

        // First transfer
        bytes memory data1 = abi.encodeCall(IERC20.transfer, (target, transferAmount1));

        vm.prank(proposers[0]);
        timelock.schedule(address(testToken), 0, data1, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        bytes32 firstOperationId = timelock.hashOperation(address(testToken), 0, data1, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Second transfer with first transfer as predecessor
        bytes memory data2 = abi.encodeCall(IERC20.transfer, (target, transferAmount2));

        vm.prank(proposers[0]);
        timelock.schedule(
            address(testToken),
            0,
            data2,
            firstOperationId, // Using first operation as predecessor
            EMPTY_SALT,
            minDelay
        );

        vm.warp(block.timestamp + minDelay);

        // Execute first transfer
        vm.prank(executors[0]);
        timelock.execute(address(testToken), 0, data1, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Execute second transfer
        vm.prank(executors[0]);
        timelock.execute(address(testToken), 0, data2, firstOperationId, EMPTY_SALT);

        // Verify final state
        assertEq(testToken.balanceOf(target), transferAmount1 + transferAmount2, "Target should receive all tokens");
        assertEq(testToken.balanceOf(address(timelock)), 0, "Timelock should have no tokens left");
    }
}
