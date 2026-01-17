// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerVesting} from "../../src/MemerVesting.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IMultiSigTimelockController} from "../../src/interfaces/IMultiSigTimelockController.sol";

/**
 * @title MemerVestingTest
 * @dev Tests for the MemerVesting contract
 */
contract MemerVestingTest is Test {
    // Mock addresses
    address private constant MOCK_MEMER_TOKEN = address(0x1);
    address private constant MOCK_TIMELOCK = address(0x2);
    address private constant MOCK_ADMIN = address(0x3);
    address private constant MOCK_BENEFICIARY = address(0x4);

    // Test variables
    MemerVesting private vestingContract;
    address private deployer;

    // Role constants
    bytes32 private constant VESTING_MANAGER_ROLE = keccak256("VESTING_MANAGER_ROLE");
    bytes32 private constant TIMELOCK_ROLE = keccak256("TIMELOCK_ROLE");

    // Test parameters
    uint256 private constant VESTING_AMOUNT = 100_000_000 * 1e18; // 100M tokens
    uint256 private constant CLIFF_DURATION = 90 days; // 3 months
    uint256 private constant VESTING_DURATION = 180 days; // 6 months

    function setUp() public {
        // Setup addresses
        deployer = makeAddr("deployer");

        vm.startPrank(deployer);

        // Mock the timelock controller
        vm.mockCall(
            MOCK_TIMELOCK,
            abi.encodeWithSelector(IMultiSigTimelockController.hashOperation.selector),
            abi.encode(bytes32(uint256(1))) // Return a dummy hash
        );
        vm.mockCall(MOCK_TIMELOCK, abi.encodeWithSelector(IMultiSigTimelockController.schedule.selector), abi.encode());

        // Deploy the vesting contract
        vestingContract = new MemerVesting(MOCK_MEMER_TOKEN, MOCK_TIMELOCK, MOCK_ADMIN);

        // Mock token functions
        mockERC20(MOCK_MEMER_TOKEN, "MEMER", "MEMER", 18);

        vm.stopPrank();
    }

    function testConstructor() public view {
        // Verify roles
        assertTrue(vestingContract.hasRole(VESTING_MANAGER_ROLE, MOCK_ADMIN), "Admin should have VESTING_MANAGER_ROLE");
        assertTrue(vestingContract.hasRole(TIMELOCK_ROLE, MOCK_TIMELOCK), "Timelock should have TIMELOCK_ROLE");
    }

    function testCreateVestingSchedule() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Verify schedule was created
        assertEq(
            vestingContract.getVestingSchedulesCount(MOCK_BENEFICIARY), 1, "Beneficiary should have 1 vesting schedule"
        );

        // Get the schedule
        MemerVesting.VestingSchedule memory schedule = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 0);

        // Verify schedule details
        assertEq(schedule.start, startTime, "Incorrect start time");
        assertEq(schedule.cliff, startTime + CLIFF_DURATION, "Incorrect cliff time");
        assertEq(schedule.duration, VESTING_DURATION, "Incorrect duration");
        assertEq(schedule.amount, VESTING_AMOUNT, "Incorrect amount");
        assertEq(schedule.released, 0, "Incorrect released amount");
        assertEq(schedule.revoked, false, "Schedule should not be revoked");
        assertEq(schedule.revocable, true, "Schedule should be revocable");
        assertEq(schedule.beneficiary, MOCK_BENEFICIARY, "Incorrect beneficiary");

        vm.stopPrank();
    }

    function testReleaseTokensBeforeCliff() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Try to release tokens before cliff (should revert)
        vm.expectRevert(MemerVesting.MemerVesting__NoTokensDue.selector);
        vestingContract.releaseTokens(MOCK_BENEFICIARY, 0);

        vm.stopPrank();
    }

    function testReleaseTokensAfterCliff() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Fast forward to after cliff but before end
        vm.warp(startTime + CLIFF_DURATION + 1);

        // Mock token balance and transfer
        mockBalance(MOCK_MEMER_TOKEN, address(vestingContract), VESTING_AMOUNT);
        vm.mockCall(
            MOCK_MEMER_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, MOCK_BENEFICIARY, VESTING_AMOUNT / 2),
            abi.encode(true)
        );

        // Release tokens
        vestingContract.releaseTokens(MOCK_BENEFICIARY, 0);

        // Get the schedule
        MemerVesting.VestingSchedule memory schedule = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 0);

        // Verify released amount (should be approximately half, since we're halfway through the vesting period)
        assertApproxEqRel(
            schedule.released, VESTING_AMOUNT / 2, 0.01e18, "Released amount should be approximately half"
        );

        vm.stopPrank();
    }

    function testReleaseTokensAfterVestingPeriod() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Fast forward to after vesting period
        vm.warp(startTime + VESTING_DURATION + 1);

        // Mock token balance and transfer
        mockBalance(MOCK_MEMER_TOKEN, address(vestingContract), VESTING_AMOUNT);
        vm.mockCall(
            MOCK_MEMER_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, MOCK_BENEFICIARY, VESTING_AMOUNT),
            abi.encode(true)
        );

        // Release tokens
        vestingContract.releaseTokens(MOCK_BENEFICIARY, 0);

        // Get the schedule
        MemerVesting.VestingSchedule memory schedule = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 0);

        // Verify released amount (should be the full amount)
        assertEq(schedule.released, VESTING_AMOUNT, "Released amount should be the full amount");

        vm.stopPrank();
    }

    function testRevokeVestingSchedule() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        vm.stopPrank();

        // Switch to timelock
        vm.startPrank(MOCK_TIMELOCK);

        // Revoke the schedule
        vestingContract.revokeVestingSchedule(MOCK_BENEFICIARY, 0);

        // Get the schedule
        MemerVesting.VestingSchedule memory schedule = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 0);

        // Verify schedule is revoked
        assertTrue(schedule.revoked, "Schedule should be revoked");

        vm.stopPrank();
    }

    function testRevokeNonRevocableSchedule() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a non-revocable vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            false // not revocable
        );

        vm.stopPrank();

        // Switch to timelock
        vm.startPrank(MOCK_TIMELOCK);

        // Try to revoke the schedule (should revert)
        vm.expectRevert(MemerVesting.MemerVesting__NonRevocableSchedule.selector);
        vestingContract.revokeVestingSchedule(MOCK_BENEFICIARY, 0);

        vm.stopPrank();
    }

    function testQueueOwnershipTransfer() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Create a new beneficiary
        address newBeneficiary = makeAddr("newBeneficiary");

        // Queue ownership transfer
        vestingContract.queueOwnershipTransfer(MOCK_BENEFICIARY, newBeneficiary, 0, 1 days);

        // Verify operation is queued
        bytes32 operationHash = bytes32(uint256(1)); // This is the dummy hash we mocked

        assertTrue(vestingContract.isOperationQueued(operationHash), "Operation should be queued");

        vm.stopPrank();
    }

    function testExecuteOwnershipTransfer() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create a vesting schedule
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT,
            true // revocable
        );

        // Create a new beneficiary
        address newBeneficiary = makeAddr("newBeneficiary");

        // Queue ownership transfer
        vestingContract.queueOwnershipTransfer(MOCK_BENEFICIARY, newBeneficiary, 0, 1 days);

        vm.stopPrank();

        // Switch to timelock
        vm.startPrank(MOCK_TIMELOCK);

        // Mock the operation hash check
        bytes memory transferData = abi.encodeWithSignature(
            "executeOwnershipTransfer(addressaddressuint256)", MOCK_BENEFICIARY, newBeneficiary, 0
        );
        bytes32 salt = keccak256(abi.encodePacked(MOCK_BENEFICIARY, newBeneficiary, uint256(0), block.timestamp));
        vm.mockCall(
            MOCK_TIMELOCK,
            abi.encodeWithSelector(
                IMultiSigTimelockController.hashOperation.selector,
                address(vestingContract),
                0,
                transferData,
                bytes32(0),
                salt
            ),
            abi.encode(bytes32(uint256(1))) // Return the same dummy hash
        );

        // Execute ownership transfer
        vestingContract.executeOwnershipTransfer(MOCK_BENEFICIARY, newBeneficiary, 0);

        // Verify schedule was transferred
        assertEq(
            vestingContract.getVestingSchedulesCount(MOCK_BENEFICIARY),
            0,
            "Original beneficiary should have 0 schedules"
        );
        assertEq(vestingContract.getVestingSchedulesCount(newBeneficiary), 1, "New beneficiary should have 1 schedule");

        // Get the schedule
        MemerVesting.VestingSchedule memory schedule = vestingContract.getVestingSchedule(newBeneficiary, 0);

        // Verify schedule details
        assertEq(schedule.beneficiary, newBeneficiary, "Beneficiary should be updated");

        vm.stopPrank();
    }

    function testMultipleVestingSchedules() public {
        vm.startPrank(MOCK_ADMIN);

        // Get current timestamp
        uint256 startTime = block.timestamp;

        // Create multiple vesting schedules with different parameters
        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime,
            CLIFF_DURATION,
            VESTING_DURATION,
            VESTING_AMOUNT / 2,
            true // revocable
        );

        vestingContract.createVestingSchedule(
            MOCK_BENEFICIARY,
            startTime + 30 days,
            CLIFF_DURATION * 2,
            VESTING_DURATION * 2,
            VESTING_AMOUNT / 2,
            false // not revocable
        );

        // Verify schedules were created
        assertEq(
            vestingContract.getVestingSchedulesCount(MOCK_BENEFICIARY), 2, "Beneficiary should have 2 vesting schedules"
        );

        // Get the schedules
        MemerVesting.VestingSchedule memory schedule1 = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 0);
        MemerVesting.VestingSchedule memory schedule2 = vestingContract.getVestingSchedule(MOCK_BENEFICIARY, 1);

        // Verify schedule details
        assertEq(schedule1.start, startTime, "Incorrect start time for schedule 1");
        assertEq(schedule1.amount, VESTING_AMOUNT / 2, "Incorrect amount for schedule 1");
        assertEq(schedule1.revocable, true, "Schedule 1 should be revocable");

        assertEq(schedule2.start, startTime + 30 days, "Incorrect start time for schedule 2");
        assertEq(schedule2.amount, VESTING_AMOUNT / 2, "Incorrect amount for schedule 2");
        assertEq(schedule2.revocable, false, "Schedule 2 should not be revocable");

        vm.stopPrank();
    }

    function testRoleManagement() public {
        vm.startPrank(MOCK_ADMIN);

        // Create a new manager
        address newManager = makeAddr("newManager");

        // Grant vesting manager role
        vestingContract.grantRole(VESTING_MANAGER_ROLE, newManager);

        // Verify role was granted
        assertTrue(
            vestingContract.hasRole(VESTING_MANAGER_ROLE, newManager), "New manager should have VESTING_MANAGER_ROLE"
        );

        // Revoke vesting manager role
        vestingContract.revokeRole(VESTING_MANAGER_ROLE, newManager);

        // Verify role was revoked
        assertFalse(
            vestingContract.hasRole(VESTING_MANAGER_ROLE, newManager),
            "New manager should no longer have VESTING_MANAGER_ROLE"
        );

        vm.stopPrank();
    }

    // Helper function to mock an ERC20 token
    function mockERC20(address tokenAddress, string memory name, string memory symbol, uint8 decimals) internal {
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("name()"))), abi.encode(name));
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("symbol()"))), abi.encode(symbol));
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("decimals()"))), abi.encode(decimals));
    }

    // Helper function to mock token balance
    function mockBalance(address token, address account, uint256 balance) internal {
        vm.mockCall(token, abi.encodeWithSelector(IERC20.balanceOf.selector, account), abi.encode(balance));
    }

    // ========== NEW GETTER FUNCTION TESTS ==========

    function testGetAllBeneficiaries() public {
        vm.startPrank(MOCK_ADMIN);

        // Initially, no beneficiaries
        address[] memory beneficiaries = vestingContract.getAllBeneficiaries();
        assertEq(beneficiaries.length, 0, "Should have 0 beneficiaries initially");

        // Create vesting schedules for multiple beneficiaries
        address beneficiary1 = makeAddr("beneficiary1");
        address beneficiary2 = makeAddr("beneficiary2");
        address beneficiary3 = makeAddr("beneficiary3");

        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT, true
        );
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT, true
        );
        vestingContract.createVestingSchedule(
            beneficiary3, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT, true
        );

        // Get all beneficiaries
        beneficiaries = vestingContract.getAllBeneficiaries();

        // Verify count
        assertEq(beneficiaries.length, 3, "Should have 3 beneficiaries");

        // Verify addresses
        assertEq(beneficiaries[0], beneficiary1, "First beneficiary incorrect");
        assertEq(beneficiaries[1], beneficiary2, "Second beneficiary incorrect");
        assertEq(beneficiaries[2], beneficiary3, "Third beneficiary incorrect");

        vm.stopPrank();
    }

    function testGetAllBeneficiariesWithMultipleSchedules() public {
        vm.startPrank(MOCK_ADMIN);

        address beneficiary1 = makeAddr("beneficiary1");
        address beneficiary2 = makeAddr("beneficiary2");

        // Create multiple schedules for same beneficiary
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );

        // Create schedules for second beneficiary
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 2, true
        );
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 2, true
        );

        // Get all beneficiaries
        address[] memory beneficiaries = vestingContract.getAllBeneficiaries();

        // Should only have 2 unique beneficiaries even with multiple schedules each
        assertEq(beneficiaries.length, 2, "Should have 2 unique beneficiaries");
        assertEq(beneficiaries[0], beneficiary1, "First beneficiary incorrect");
        assertEq(beneficiaries[1], beneficiary2, "Second beneficiary incorrect");

        vm.stopPrank();
    }

    function testGetTotalSchedulesCount() public {
        vm.startPrank(MOCK_ADMIN);

        // Initially, no schedules
        assertEq(vestingContract.getTotalSchedulesCount(), 0, "Should have 0 schedules initially");

        address beneficiary1 = makeAddr("beneficiary1");
        address beneficiary2 = makeAddr("beneficiary2");
        address beneficiary3 = makeAddr("beneficiary3");

        // Create 3 schedules for beneficiary1
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 3, true
        );

        // Verify count after first beneficiary
        assertEq(vestingContract.getTotalSchedulesCount(), 3, "Should have 3 schedules after beneficiary1");

        // Create 2 schedules for beneficiary2
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 2, true
        );
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT / 2, true
        );

        // Verify count after second beneficiary
        assertEq(vestingContract.getTotalSchedulesCount(), 5, "Should have 5 schedules after beneficiary2");

        // Create 1 schedule for beneficiary3
        vestingContract.createVestingSchedule(
            beneficiary3, block.timestamp, CLIFF_DURATION, VESTING_DURATION, VESTING_AMOUNT, true
        );

        // Verify final count
        assertEq(vestingContract.getTotalSchedulesCount(), 6, "Should have 6 total schedules");

        vm.stopPrank();
    }

    function testGetTotalVestingAmounts() public {
        vm.startPrank(MOCK_ADMIN);

        // Initially, no amounts
        (uint256 totalVesting, uint256 totalReleased, uint256 totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, 0, "Should have 0 total vesting initially");
        assertEq(totalReleased, 0, "Should have 0 total released initially");
        assertEq(totalRemaining, 0, "Should have 0 total remaining initially");

        address beneficiary1 = makeAddr("beneficiary1");
        address beneficiary2 = makeAddr("beneficiary2");

        uint256 amount1 = 50_000_000 * 1e18; // 50M tokens
        uint256 amount2 = 30_000_000 * 1e18; // 30M tokens
        uint256 amount3 = 20_000_000 * 1e18; // 20M tokens

        // Create schedules
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount1, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount2, true
        );
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount3, true
        );

        // Verify totals before any release
        (totalVesting, totalReleased, totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, amount1 + amount2 + amount3, "Total vesting should equal sum of all amounts");
        assertEq(totalReleased, 0, "Total released should be 0 before any releases");
        assertEq(totalRemaining, amount1 + amount2 + amount3, "Total remaining should equal total vesting");

        vm.stopPrank();

        // Fast forward past cliff
        vm.warp(block.timestamp + CLIFF_DURATION + VESTING_DURATION / 2);

        // Mock token transfers for releases
        mockBalance(MOCK_MEMER_TOKEN, address(vestingContract), totalVesting);
        vm.mockCall(MOCK_MEMER_TOKEN, abi.encodeWithSelector(IERC20.transfer.selector), abi.encode(true));

        // Release tokens from one schedule
        vestingContract.releaseTokens(beneficiary1, 0);

        // Verify totals after partial release
        (totalVesting, totalReleased, totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, amount1 + amount2 + amount3, "Total vesting should remain constant");
        assertGt(totalReleased, 0, "Total released should be greater than 0");
        assertEq(totalRemaining, totalVesting - totalReleased, "Total remaining should equal vesting minus released");
    }

    function testGetTotalVestingAmountsWithRevokedSchedule() public {
        vm.startPrank(MOCK_ADMIN);

        address beneficiary1 = makeAddr("beneficiary1");
        uint256 amount1 = 50_000_000 * 1e18;
        uint256 amount2 = 30_000_000 * 1e18;

        // Create two schedules
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount1, true
        );
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount2, true
        );

        // Verify totals before revocation
        (uint256 totalVesting, uint256 totalReleased, uint256 totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, amount1 + amount2, "Total vesting should include both schedules");

        vm.stopPrank();

        // Revoke one schedule
        vm.prank(MOCK_TIMELOCK);
        vestingContract.revokeVestingSchedule(beneficiary1, 0);

        // Verify totals after revocation (revoked schedules should be excluded)
        (totalVesting, totalReleased, totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, amount2, "Total vesting should only include non-revoked schedule");
        assertEq(totalReleased, 0, "Total released should be 0");
        assertEq(totalRemaining, amount2, "Total remaining should only include non-revoked schedule");
    }

    function testGetTotalVestingAmountsWithMultipleBeneficiaries() public {
        vm.startPrank(MOCK_ADMIN);

        address beneficiary1 = makeAddr("beneficiary1");
        address beneficiary2 = makeAddr("beneficiary2");
        address beneficiary3 = makeAddr("beneficiary3");

        uint256 amount1 = 33_333_333 * 1e18;
        uint256 amount2 = 33_333_333 * 1e18;
        uint256 amount3 = 33_333_334 * 1e18;

        // Create schedules for different beneficiaries
        vestingContract.createVestingSchedule(
            beneficiary1, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount1, true
        );
        vestingContract.createVestingSchedule(
            beneficiary2, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount2, true
        );
        vestingContract.createVestingSchedule(
            beneficiary3, block.timestamp, CLIFF_DURATION, VESTING_DURATION, amount3, true
        );

        // Verify totals
        (uint256 totalVesting, uint256 totalReleased, uint256 totalRemaining) = vestingContract.getTotalVestingAmounts();
        assertEq(totalVesting, amount1 + amount2 + amount3, "Total should equal 100M tokens across all beneficiaries");
        assertEq(totalReleased, 0, "No tokens should be released yet");
        assertEq(totalRemaining, amount1 + amount2 + amount3, "All tokens should still be locked");

        vm.stopPrank();
    }
}
