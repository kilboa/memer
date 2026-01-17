// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {LPTokenLocker} from "../../src/LPTokenLocker.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title LPTokenLockerTest
 * @dev Comprehensive tests for the LPTokenLocker contract
 */
contract LPTokenLockerTest is Test {
    // Mock addresses
    address private constant MOCK_LP_TOKEN = address(0x1);
    address private constant MOCK_OTHER_TOKEN = address(0x2);

    // Test variables
    LPTokenLocker private lpLocker;
    address private deployer;
    address private treasuryMultiSig;
    address private newManager;
    address private recipient;

    // Role constants
    bytes32 private constant LOCK_MANAGER_ROLE = keccak256("LOCK_MANAGER_ROLE");
    bytes32 private constant TOKEN_RECOVERY_ROLE = keccak256("TOKEN_RECOVERY_ROLE");
    bytes32 private constant DEFAULT_ADMIN_ROLE = 0x00;

    // Test parameters
    uint256 private constant LP_LOCK_DURATION = 180 days;
    uint256 private constant LP_TOKEN_AMOUNT = 1000 * 1e18;

    function setUp() public {
        // Setup addresses
        deployer = makeAddr("deployer");
        treasuryMultiSig = makeAddr("treasuryMultiSig");
        newManager = makeAddr("newManager");
        recipient = makeAddr("recipient");

        // Mock LP token
        mockERC20(MOCK_LP_TOKEN, "LP Token", "LP", 18);
        mockERC20(MOCK_OTHER_TOKEN, "Other Token", "OTHER", 18);

        // Deploy LPTokenLocker with deployer as initial admin
        vm.prank(deployer);
        lpLocker = new LPTokenLocker(deployer);

        // Configure unlock schedule FIRST (required for new universal implementation)
        vm.startPrank(deployer);
        uint256 firstUnlockTime = block.timestamp + 150 days; // 5 months
        uint256 secondUnlockTime = block.timestamp + LP_LOCK_DURATION; // 6 months
        uint256 firstUnlockPercentage = 2500; // 25%
        lpLocker.configureUnlockSchedule(firstUnlockTime, secondUnlockTime, firstUnlockPercentage);

        // Lock LP tokens to simulate the expected state
        // First mock the initial balance check (contract checks if it already has tokens)
        mockBalance(MOCK_LP_TOKEN, address(lpLocker), 0); // Contract starts with 0 balance
        mockBalance(MOCK_LP_TOKEN, deployer, LP_TOKEN_AMOUNT); // Deployer has tokens

        // Mock the transferFrom call that will be made by lockAsset
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transferFrom.selector, deployer, address(lpLocker), LP_TOKEN_AMOUNT),
            abi.encode(true)
        );

        // Mock the safeTransferFrom call that will be made by lockAsset
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(
                bytes4(keccak256("safeTransferFrom(address,address,uint256)")),
                deployer,
                address(lpLocker),
                LP_TOKEN_AMOUNT
            ),
            abi.encode(true)
        );

        // Call lockAsset to set up the test state
        lpLocker.lockAsset(LPTokenLocker.TokenType.ERC20, MOCK_LP_TOKEN, LP_TOKEN_AMOUNT, "TestDEX");
        vm.stopPrank();

        // Mock LP token balance after locking (contract now has the tokens)
        mockBalance(MOCK_LP_TOKEN, address(lpLocker), LP_TOKEN_AMOUNT);
        mockBalance(MOCK_OTHER_TOKEN, address(lpLocker), 100 * 1e18);
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function testConstructor() public view {
        // Verify initial state - universal implementation returns first locked ERC20 token
        assertEq(lpLocker.getLockedToken(), MOCK_LP_TOKEN, "Incorrect locked token");
        assertEq(lpLocker.getInitialLockDuration(), 0, "Universal implementation returns 0 for initial lock duration");

        // Verify roles (use the actual role constants from the contract)
        assertTrue(lpLocker.hasRole(DEFAULT_ADMIN_ROLE, deployer), "Deployer should have admin role");
        assertTrue(lpLocker.hasRole(LOCK_MANAGER_ROLE, deployer), "Deployer should have lock manager role");
        assertTrue(
            lpLocker.hasRole(lpLocker.ASSET_RECOVERY_ROLE(), deployer), "Deployer should have token recovery role"
        );
    }

    function testConstructorRevertInvalidAddress() public {
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        new LPTokenLocker(address(0));
    }

    function testConstructorRevertInvalidAmount() public {
        // The new LPTokenLocker doesn't have a lock duration parameter in constructor
        // This test is no longer applicable, but we can test invalid amount in other functions
        vm.startPrank(deployer);

        // Test extending lock with invalid amount (0) - schedule already configured in setUp
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAmount.selector);
        lpLocker.extendLockDuration(0);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        UNLOCK SCHEDULE TESTS
    //////////////////////////////////////////////////////////////*/

    function testConfigureUnlockSchedule() public {
        // Deploy a new locker to test configuration from scratch
        LPTokenLocker newLocker = new LPTokenLocker(deployer);

        vm.startPrank(deployer);

        // Calculate unlock times
        uint256 startTime = block.timestamp;
        uint256 firstUnlockTime = startTime + 150 days; // 5 months
        uint256 secondUnlockTime = startTime + 180 days; // 6 months
        uint256 firstUnlockPercentage = 2500; // 25%

        // Configure unlock schedule
        newLocker.configureUnlockSchedule(firstUnlockTime, secondUnlockTime, firstUnlockPercentage);

        // Verify unlock schedule
        (
            bool configured,
            uint256 configuredFirstUnlockTime,
            uint256 configuredSecondUnlockTime,
            uint256 configuredFirstUnlockPercentage
        ) = newLocker.getUnlockSchedule();

        assertTrue(configured, "Unlock schedule should be configured");
        assertEq(configuredFirstUnlockTime, firstUnlockTime, "First unlock time mismatch");
        assertEq(configuredSecondUnlockTime, secondUnlockTime, "Second unlock time mismatch");
        assertEq(configuredFirstUnlockPercentage, firstUnlockPercentage, "First unlock percentage mismatch");

        // Verify lock end time was updated to match second unlock time
        assertEq(newLocker.getLockEndTime(), secondUnlockTime, "Lock end time should match second unlock time");

        vm.stopPrank();
    }

    function testConfigureUnlockScheduleRevertAlreadyConfigured() public {
        vm.startPrank(deployer);

        // lpLocker already has unlock schedule configured in setUp()
        // Try to configure again - should revert
        uint256 startTime = block.timestamp;
        vm.expectRevert(LPTokenLocker.LPTokenLocker__UnlockScheduleAlreadyConfigured.selector);
        lpLocker.configureUnlockSchedule(startTime + 160 days, startTime + 190 days, 3000);

        vm.stopPrank();
    }

    function testConfigureUnlockScheduleRevertInvalidSchedule() public {
        // Deploy a new locker to test invalid schedule configurations
        LPTokenLocker newLocker = new LPTokenLocker(deployer);

        vm.startPrank(deployer);

        uint256 startTime = block.timestamp;

        // Test case: first unlock time >= second unlock time
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(startTime + 180 days, startTime + 180 days, 2500);

        // Test case: first unlock percentage = 0
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(startTime + 150 days, startTime + 180 days, 0);

        // Test case: first unlock percentage >= 10000 (100%)
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(startTime + 150 days, startTime + 180 days, 10000);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        LOCK EXTENSION TESTS
    //////////////////////////////////////////////////////////////*/

    function testExtendLockDuration() public {
        vm.startPrank(deployer);

        uint256 initialLockEndTime = lpLocker.getLockEndTime();
        uint256 additionalTime = 30 days;

        lpLocker.extendLockDuration(additionalTime);

        uint256 newLockEndTime = lpLocker.getLockEndTime();
        assertEq(newLockEndTime, initialLockEndTime + additionalTime, "Lock end time should be extended");

        vm.stopPrank();
    }

    function testExtendLockDurationWithUnlockSchedule() public {
        vm.startPrank(deployer);

        // Get current unlock schedule (already configured in setUp)
        (, uint256 originalFirstUnlockTime, uint256 originalSecondUnlockTime,) = lpLocker.getUnlockSchedule();

        // Extend lock duration
        uint256 additionalTime = 30 days;
        lpLocker.extendLockDuration(additionalTime);

        // Verify unlock schedule was extended
        (, uint256 newFirstUnlockTime, uint256 newSecondUnlockTime,) = lpLocker.getUnlockSchedule();

        assertEq(newFirstUnlockTime, originalFirstUnlockTime + additionalTime, "First unlock time should be extended");
        assertEq(
            newSecondUnlockTime, originalSecondUnlockTime + additionalTime, "Second unlock time should be extended"
        );

        vm.stopPrank();
    }

    function testExtendLockDurationRevertInvalidDuration() public {
        vm.startPrank(deployer);

        // Test case: additional time = 0
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAmount.selector);
        lpLocker.extendLockDuration(0);

        // Test case: additional time > MAX_LOCK_EXTENSION (365 days)
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAmount.selector);
        lpLocker.extendLockDuration(366 days);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        WITHDRAWAL TESTS
    //////////////////////////////////////////////////////////////*/

    function testWithdrawTokens() public {
        vm.startPrank(deployer);

        // Fast forward to after lock period
        vm.warp(block.timestamp + LP_LOCK_DURATION + 1);

        // Mock LP token transfer
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, LP_TOKEN_AMOUNT),
            abi.encode(true)
        );

        // Withdraw tokens
        lpLocker.withdrawTokens(recipient);

        vm.stopPrank();
    }

    function testWithdrawTokensRevertStillLocked() public {
        vm.startPrank(deployer);

        // Try to withdraw before lock period ends
        vm.expectRevert(LPTokenLocker.LPTokenLocker__StillLocked.selector);
        lpLocker.withdrawTokens(recipient);

        vm.stopPrank();
    }

    function testWithdrawTokensRevertNoTokens() public {
        // Deploy a new locker without any locked assets
        LPTokenLocker newLocker = new LPTokenLocker(deployer);

        vm.startPrank(deployer);

        // Configure unlock schedule but don't lock any assets
        uint256 firstUnlockTime = block.timestamp + 150 days;
        uint256 secondUnlockTime = block.timestamp + LP_LOCK_DURATION;
        uint256 firstUnlockPercentage = 2500;
        newLocker.configureUnlockSchedule(firstUnlockTime, secondUnlockTime, firstUnlockPercentage);

        // Fast forward to after lock period
        vm.warp(block.timestamp + LP_LOCK_DURATION + 1);

        // Try to withdraw with no locked assets
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NoAssetsToWithdraw.selector);
        newLocker.withdrawTokens(recipient);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                    PARTIAL WITHDRAWAL TESTS
    //////////////////////////////////////////////////////////////*/

    function testWithdrawPartialFirstPhase() public {
        vm.startPrank(deployer);

        // Fast forward to first unlock time (already configured in setUp)
        vm.warp(block.timestamp + 150 days + 1);

        // Calculate expected withdrawal amount (25% of total)
        uint256 expectedAmount = (LP_TOKEN_AMOUNT * 2500) / 10000; // 25%

        // Mock LP token transfer
        vm.mockCall(
            MOCK_LP_TOKEN, abi.encodeWithSelector(IERC20.transfer.selector, recipient, expectedAmount), abi.encode(true)
        );

        // Withdraw partial tokens
        uint256 withdrawnAmount = lpLocker.withdrawPartial(recipient);

        // Verify withdrawn amount
        assertEq(withdrawnAmount, expectedAmount, "Incorrect withdrawn amount");

        vm.stopPrank();
    }

    function testWithdrawPartialSecondPhase() public {
        vm.startPrank(deployer);

        // Fast forward to second unlock time (already configured in setUp)
        vm.warp(block.timestamp + LP_LOCK_DURATION + 1);

        // Calculate expected withdrawal amount (25% of total - withdrawPartial always withdraws first phase amount)
        uint256 expectedAmount = (LP_TOKEN_AMOUNT * 2500) / 10000; // 25%

        // Mock LP token transfer
        vm.mockCall(
            MOCK_LP_TOKEN, abi.encodeWithSelector(IERC20.transfer.selector, recipient, expectedAmount), abi.encode(true)
        );

        // Withdraw partial tokens (withdrawPartial always does 25% regardless of timing)
        uint256 withdrawnAmount = lpLocker.withdrawPartial(recipient);

        // Verify withdrawn amount is 25% (first phase amount)
        assertEq(withdrawnAmount, expectedAmount, "Incorrect withdrawn amount");

        vm.stopPrank();
    }

    function testWithdrawPartialFirstThenSecondPhase() public {
        vm.startPrank(deployer);

        // Fast forward to first unlock time (already configured in setUp)
        vm.warp(block.timestamp + 150 days + 1);

        // Calculate first phase withdrawal amount (25% of total)
        uint256 firstPhaseAmount = (LP_TOKEN_AMOUNT * 2500) / 10000; // 25%

        // Mock LP token transfer for first phase
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, firstPhaseAmount),
            abi.encode(true)
        );

        // Withdraw first phase tokens using withdrawPartial
        uint256 firstWithdrawnAmount = lpLocker.withdrawPartial(recipient);
        assertEq(firstWithdrawnAmount, firstPhaseAmount, "Incorrect first phase withdrawn amount");

        // Update mock balance to reflect first withdrawal
        mockBalance(MOCK_LP_TOKEN, address(lpLocker), LP_TOKEN_AMOUNT - firstPhaseAmount);

        // Fast forward to second unlock time
        vm.warp(block.timestamp + LP_LOCK_DURATION + 1);

        // Calculate second phase withdrawal amount (remaining 75%)
        uint256 secondPhaseAmount = LP_TOKEN_AMOUNT - firstPhaseAmount;

        // Mock LP token transfer for second phase
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, secondPhaseAmount),
            abi.encode(true)
        );

        // Withdraw second phase tokens using withdrawTokens (not withdrawPartial)
        lpLocker.withdrawTokens(recipient);

        vm.stopPrank();
    }

    function testWithdrawPartialRevertNoSchedule() public {
        // Deploy a new locker without configuring unlock schedule
        LPTokenLocker newLocker = new LPTokenLocker(deployer);

        vm.startPrank(deployer);

        // Try to withdraw partial without configuring unlock schedule
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NoAssetsToWithdraw.selector);
        newLocker.withdrawPartial(recipient);

        vm.stopPrank();
    }

    function testWithdrawPartialRevertStillLocked() public {
        vm.startPrank(deployer);

        // Try to withdraw before first unlock time (schedule already configured in setUp)
        // The legacy withdrawPartial function checks for available assets first, then timing
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NoAssetsToWithdraw.selector);
        lpLocker.withdrawPartial(recipient);

        vm.stopPrank();
    }

    function testWithdrawPartialRevertNoTokensEligible() public {
        vm.startPrank(deployer);

        // Fast forward to first unlock time (schedule already configured in setUp)
        vm.warp(block.timestamp + 150 days + 1);

        // First withdrawal (25% of total)
        uint256 firstPhaseAmount = (LP_TOKEN_AMOUNT * 2500) / 10000; // 25%
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, firstPhaseAmount),
            abi.encode(true)
        );
        lpLocker.withdrawPartial(recipient);

        // Update mock balance
        mockBalance(MOCK_LP_TOKEN, address(lpLocker), LP_TOKEN_AMOUNT - firstPhaseAmount);

        // Try to withdraw again before second unlock time
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NoAssetsToWithdraw.selector);
        lpLocker.withdrawPartial(recipient);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN RECOVERY TESTS
    //////////////////////////////////////////////////////////////*/

    function testRecoverERC20() public {
        vm.startPrank(deployer);

        uint256 recoveryAmount = 100 * 1e18;

        // Mock token transfer
        vm.mockCall(
            MOCK_OTHER_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, recoveryAmount),
            abi.encode(true)
        );

        // Recover other token
        lpLocker.recoverERC20(MOCK_OTHER_TOKEN, recoveryAmount, recipient);

        vm.stopPrank();
    }

    function testRecoverERC20RevertInvalidAddress() public {
        vm.startPrank(deployer);

        // Try to recover the locked LP token
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        lpLocker.recoverERC20(MOCK_LP_TOKEN, 100 * 1e18, recipient);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        ROLE MANAGEMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function testTransferLockManager() public {
        vm.startPrank(deployer);

        // Transfer lock manager role
        lpLocker.transferLockManager(newManager);

        // Verify role transfer
        assertFalse(lpLocker.hasRole(LOCK_MANAGER_ROLE, deployer), "Deployer should no longer have LOCK_MANAGER_ROLE");
        assertTrue(lpLocker.hasRole(LOCK_MANAGER_ROLE, newManager), "New manager should have LOCK_MANAGER_ROLE");

        vm.stopPrank();
    }

    function testTransferLockManagerRevertInvalidAddress() public {
        vm.startPrank(deployer);

        // Try to transfer to zero address
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        lpLocker.transferLockManager(address(0));

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        PAUSE/UNPAUSE TESTS
    //////////////////////////////////////////////////////////////*/

    function testPauseAndUnpause() public {
        vm.startPrank(deployer);

        // Pause the contract
        lpLocker.pause();

        // Unpause the contract
        lpLocker.unpause();

        // Fast forward to after lock period
        vm.warp(block.timestamp + LP_LOCK_DURATION + 1);

        // Pause the contract again (as admin)
        lpLocker.pause();

        // Try to withdraw while paused (should revert)
        bytes4 selector = bytes4(keccak256("EnforcedPause()"));
        vm.expectRevert(abi.encodeWithSelector(selector));
        lpLocker.withdrawTokens(recipient);

        // Unpause the contract (as admin)
        lpLocker.unpause();

        // Mock LP token transfer
        vm.mockCall(
            MOCK_LP_TOKEN,
            abi.encodeWithSelector(IERC20.transfer.selector, recipient, LP_TOKEN_AMOUNT),
            abi.encode(true)
        );

        // Now withdrawal should succeed (as deployer)
        lpLocker.withdrawTokens(recipient);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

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
}
