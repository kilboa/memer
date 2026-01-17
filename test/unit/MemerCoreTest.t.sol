// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {IMemerController} from "../../src/interfaces/IMemerController.sol";
// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title MemerCoreTest
 * @dev Comprehensive tests for the MemerCore ERC20 token contract
 */
contract MemerCoreTest is Test {
    /* Test Variables */
    MemerCore private memerCore;
    MockMemerController private mockController;
    address private owner;
    address private user1;
    address private user2;
    address private blacklistedUser;

    /* Constants */
    uint256 private constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 private constant MAX_BURN_AMOUNT = 1_000_000 * 1e18;
    uint256 private constant BURN_COOLDOWN = 1 days;
    uint256 private constant MAX_REASON_LENGTH = 100;

    /* Events */
    event BlacklistUpdated(address indexed account, bool isBlacklisted, string reason, uint256 timestamp);
    event BlacklistAttemptPrevented(address indexed targetAddress, address indexed attemptedBy, string reason);
    event BlacklistStatusChecked(address indexed account, bool isBlacklisted, address indexed requestedBy);
    event Paused(address indexed by, uint256 timestamp);
    event Unpaused(address indexed by, uint256 timestamp);
    event TransferAttempted(
        address indexed from,
        address indexed to,
        uint256 amount,
        uint256 charityFee,
        bool transferSuccessful,
        string failureReason
    );

    function setUp() public {
        // Setup test addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        blacklistedUser = makeAddr("blacklistedUser");

        // Deploy contracts
        vm.startPrank(owner);
        memerCore = new MemerCore(owner);
        mockController = new MockMemerController();
        memerCore.setController(address(mockController));
        vm.stopPrank();

        // Transfer some tokens to test users
        vm.startPrank(owner);
        require(memerCore.transfer(user1, 1_000_000 * 1e18), "Transfer to user1 failed");
        require(memerCore.transfer(user2, 1_000_000 * 1e18), "Transfer to user2 failed");
        vm.stopPrank();
    }

    /* Basic ERC20 Functionality Tests */

    function testInitialState() public view {
        assertEq(memerCore.name(), "Memer \u4E48\u4E48\u513F");
        assertEq(memerCore.symbol(), "MEMER");
        assertEq(memerCore.decimals(), 18);
        assertEq(memerCore.totalSupply(), INITIAL_SUPPLY);
        assertEq(memerCore.owner(), owner);
    }

    function testInitialSupplyMintedToDeployer() public view {
        // The deployer (owner) should have received the initial supply minus what was transferred
        uint256 expectedBalance = INITIAL_SUPPLY - 2_000_000 * 1e18; // Minus transfers to user1 and user2
        assertEq(memerCore.balanceOf(owner), expectedBalance);
    }

    function testTransferBasic() public {
        uint256 transferAmount = 1000 * 1e18;
        uint256 user1InitialBalance = memerCore.balanceOf(user1);
        uint256 user2InitialBalance = memerCore.balanceOf(user2);

        vm.prank(user1);
        bool success = memerCore.transfer(user2, transferAmount);

        assertTrue(success);
        assertEq(memerCore.balanceOf(user1), user1InitialBalance - transferAmount);
        assertEq(memerCore.balanceOf(user2), user2InitialBalance + transferAmount);
    }

    function testTransferWithCharityFee() public {
        uint256 transferAmount = 1000 * 1e18;
        uint256 charityFee = 50 * 1e18; // 5% fee

        // Set up mock controller to return charity fee
        mockController.setCharityFee(charityFee);

        uint256 user1InitialBalance = memerCore.balanceOf(user1);
        uint256 user2InitialBalance = memerCore.balanceOf(user2);
        uint256 controllerInitialBalance = memerCore.balanceOf(address(mockController));

        vm.prank(user1);
        bool success = memerCore.transfer(user2, transferAmount);

        assertTrue(success);
        assertEq(memerCore.balanceOf(user1), user1InitialBalance - transferAmount);
        assertEq(memerCore.balanceOf(user2), user2InitialBalance + transferAmount - charityFee);
        assertEq(memerCore.balanceOf(address(mockController)), controllerInitialBalance + charityFee);
    }

    function testApproveAndTransferFrom() public {
        uint256 approvalAmount = 1000 * 1e18;
        uint256 transferAmount = 500 * 1e18;

        // user1 approves user2 to spend tokens
        vm.prank(user1);
        bool approveSuccess = memerCore.approve(user2, approvalAmount);
        assertTrue(approveSuccess);
        assertEq(memerCore.allowance(user1, user2), approvalAmount);

        // user2 transfers from user1
        uint256 user1InitialBalance = memerCore.balanceOf(user1);
        uint256 ownerInitialBalance = memerCore.balanceOf(owner);

        vm.prank(user2);
        bool transferSuccess = memerCore.transferFrom(user1, owner, transferAmount);

        assertTrue(transferSuccess);
        assertEq(memerCore.balanceOf(user1), user1InitialBalance - transferAmount);
        assertEq(memerCore.balanceOf(owner), ownerInitialBalance + transferAmount);
        assertEq(memerCore.allowance(user1, user2), approvalAmount - transferAmount);
    }

    /* Error Cases Tests */

    function testRevertWhen_TransferToZeroAddress() public {
        vm.prank(user1);
        vm.expectRevert(MemerCore.MemerCore__TransferToZeroAddress.selector);
        memerCore.transfer(address(0), 1000 * 1e18);
    }

    function testRevertWhen_TransferInsufficientBalance() public {
        uint256 userBalance = memerCore.balanceOf(user1);
        uint256 excessiveAmount = userBalance + 1;

        vm.prank(user1);
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerCore.MemerCore__InsufficientBalance.selector, user1, excessiveAmount, userBalance
            )
        );
        memerCore.transfer(user2, excessiveAmount);
    }

    function testRevertWhen_ApproveToZeroAddress() public {
        vm.prank(user1);
        vm.expectRevert(MemerCore.MemerCore__ApproveToZeroAddress.selector);
        memerCore.approve(address(0), 1000 * 1e18);
    }

    function testRevertWhen_TransferFromZeroAddress() public {
        vm.prank(user1);
        vm.expectRevert(MemerCore.MemerCore__TransferFromZeroAddress.selector);
        memerCore.transferFrom(address(0), user2, 1000 * 1e18);
    }

    function testRevertWhen_TransferFromInsufficientAllowance() public {
        uint256 approvalAmount = 500 * 1e18;
        uint256 transferAmount = 1000 * 1e18;

        vm.prank(user1);
        memerCore.approve(user2, approvalAmount);

        vm.prank(user2);
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerCore.MemerCore__AllowanceExceeded.selector, user1, approvalAmount, transferAmount
            )
        );
        memerCore.transferFrom(user1, owner, transferAmount);
    }

    /* Blacklist Functionality Tests */

    function testUpdateBlacklist() public {
        string memory reason = "Test blacklist reason";

        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit BlacklistUpdated(blacklistedUser, true, reason, block.timestamp);
        memerCore.updateBlacklist(blacklistedUser, true, reason);

        assertTrue(memerCore.isBlacklisted(blacklistedUser));
    }

    function testRemoveFromBlacklist() public {
        string memory addReason = "Adding to blacklist";
        string memory removeReason = "Removing from blacklist";

        // Add to blacklist
        vm.prank(owner);
        memerCore.updateBlacklist(blacklistedUser, true, addReason);
        assertTrue(memerCore.isBlacklisted(blacklistedUser));

        // Remove from blacklist
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit BlacklistUpdated(blacklistedUser, false, removeReason, block.timestamp);
        memerCore.updateBlacklist(blacklistedUser, false, removeReason);

        assertFalse(memerCore.isBlacklisted(blacklistedUser));
    }

    function testRevertWhen_BlacklistZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__InvalidBlacklistTarget.selector);
        memerCore.updateBlacklist(address(0), true, "Invalid target");
    }

    function testRevertWhen_BlacklistOwner() public {
        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__InvalidBlacklistTarget.selector);
        memerCore.updateBlacklist(owner, true, "Cannot blacklist owner");
    }

    function testRevertWhen_EmptyBlacklistReason() public {
        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__EmptyReason.selector);
        memerCore.updateBlacklist(blacklistedUser, true, "");
    }

    function testRevertWhen_BlacklistReasonTooLong() public {
        string memory longReason =
            "This is a very long reason that exceeds the maximum allowed length for blacklist reasons in the contract";

        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__ReasonTooLong.selector);
        memerCore.updateBlacklist(blacklistedUser, true, longReason);
    }

    function testRevertWhen_TransferFromBlacklistedAddress() public {
        // Blacklist user1
        vm.prank(owner);
        memerCore.updateBlacklist(user1, true, "Test blacklist");

        // Try to transfer from blacklisted address
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(MemerCore.MemerCore__AddressBlacklisted.selector, user1));
        memerCore.transfer(user2, 1000 * 1e18);
    }

    function testRevertWhen_TransferToBlacklistedAddress() public {
        // Blacklist user2
        vm.prank(owner);
        memerCore.updateBlacklist(user2, true, "Test blacklist");

        // Try to transfer to blacklisted address
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(MemerCore.MemerCore__AddressBlacklisted.selector, user2));
        memerCore.transfer(user2, 1000 * 1e18);
    }

    function testCheckAndLogBlacklistStatus() public {
        // Test with non-blacklisted address
        vm.expectEmit(true, true, true, true);
        emit BlacklistStatusChecked(user1, false, address(this));
        bool status1 = memerCore.checkAndLogBlacklistStatus(user1);
        assertFalse(status1);

        // Blacklist user1
        vm.prank(owner);
        memerCore.updateBlacklist(user1, true, "Test blacklist");

        // Test with blacklisted address
        vm.expectEmit(true, true, true, true);
        emit BlacklistStatusChecked(user1, true, address(this));
        bool status2 = memerCore.checkAndLogBlacklistStatus(user1);
        assertTrue(status2);
    }

    /* Pause Functionality Tests */

    function testPause() public {
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit Paused(owner, block.timestamp);
        memerCore.pause();

        assertTrue(memerCore.paused());
    }

    function testUnpause() public {
        // First pause
        vm.prank(owner);
        memerCore.pause();
        assertTrue(memerCore.paused());

        // Then unpause
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit Unpaused(owner, block.timestamp);
        memerCore.unpause();

        assertFalse(memerCore.paused());
    }

    function testRevertWhen_TransferWhilePaused() public {
        vm.prank(owner);
        memerCore.pause();

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        memerCore.transfer(user2, 1000 * 1e18);
    }

    function testRevertWhen_ApproveWhilePaused() public {
        vm.prank(owner);
        memerCore.pause();

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        memerCore.approve(user2, 1000 * 1e18);
    }

    /* Controller Tests */

    function testSetController() public {
        MockMemerController newController = new MockMemerController();

        vm.prank(owner);
        memerCore.setController(address(newController));

        assertEq(address(memerCore.controller()), address(newController));
    }

    function testRevertWhen_SetControllerToZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__InvalidControllerAddress.selector);
        memerCore.setController(address(0));
    }

    function testRevertWhen_TransferWithoutController() public {
        // Deploy new MemerCore without setting controller
        vm.prank(owner);
        MemerCore newMemerCore = new MemerCore(owner);

        vm.prank(owner);
        vm.expectRevert(MemerCore.MemerCore__InvalidControllerAddress.selector);
        newMemerCore.transfer(user1, 1000 * 1e18);
    }

    /* Access Control Tests */

    function testRevertWhen_NonOwnerUpdateBlacklist() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user1));
        memerCore.updateBlacklist(user2, true, "Unauthorized attempt");
    }

    function testRevertWhen_NonOwnerPause() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user1));
        memerCore.pause();
    }

    function testRevertWhen_NonOwnerSetController() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user1));
        memerCore.setController(address(mockController));
    }

    /* Burning Tests */

    function testBurn() public {
        uint256 burnAmount = 1000 * 1e18;
        uint256 initialBalance = memerCore.balanceOf(user1);
        uint256 initialSupply = memerCore.totalSupply();

        vm.prank(user1);
        memerCore.burn(burnAmount);

        assertEq(memerCore.balanceOf(user1), initialBalance - burnAmount);
        assertEq(memerCore.totalSupply(), initialSupply - burnAmount);
    }

    function testBurnFrom() public {
        uint256 burnAmount = 1000 * 1e18;
        uint256 initialBalance = memerCore.balanceOf(user1);
        uint256 initialSupply = memerCore.totalSupply();

        // user1 approves user2 to burn tokens
        vm.prank(user1);
        memerCore.approve(user2, burnAmount);

        // user2 burns from user1
        vm.prank(user2);
        memerCore.burnFrom(user1, burnAmount);

        assertEq(memerCore.balanceOf(user1), initialBalance - burnAmount);
        assertEq(memerCore.totalSupply(), initialSupply - burnAmount);
        assertEq(memerCore.allowance(user1, user2), 0);
    }

    /* ERC20Votes Tests */

    function testDelegateVotes() public {
        uint256 user1Balance = memerCore.balanceOf(user1);

        // user1 delegates votes to user2
        vm.prank(user1);
        memerCore.delegate(user2);

        assertEq(memerCore.getVotes(user2), user1Balance);
        assertEq(memerCore.delegates(user1), user2);
    }

    /* ERC20Permit Tests */

    function testPermitFunctionality() public view {
        // Test that permit functionality is available
        assertEq(memerCore.nonces(user1), 0);
        assertTrue(bytes(memerCore.name()).length > 0);
    }
}

/**
 * @title MockMemerController
 * @dev Mock controller for testing MemerCore functionality
 */
contract MockMemerController is IMemerController {
    uint256 private charityFee;
    address private memerFeatures;

    function setCharityFee(uint256 _fee) external {
        charityFee = _fee;
    }

    function setMemerFeatures(address _memerFeatures) external {
        memerFeatures = _memerFeatures;
    }

    function validateTransfer(address, address, uint256) external view override returns (uint256) {
        return charityFee;
    }

    function getMemerFeatures() external view override returns (address) {
        return memerFeatures;
    }

    // Additional helper functions for testing (not part of interface)
    function addKnownDexAddress(address) external {}
    function removeKnownDexAddress(address) external {}

    function isKnownDexAddress(address) external pure returns (bool) {
        return false;
    }

    function getCharityFeeForAmount(uint256) external view returns (uint256) {
        return charityFee;
    }

    function updateCharityFee(uint256) external {}

    function getCharityFee() external view returns (uint256) {
        return charityFee;
    }
}
