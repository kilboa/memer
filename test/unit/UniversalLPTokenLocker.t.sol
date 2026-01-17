// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {LPTokenLocker} from "../../src/LPTokenLocker.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";

// Simple ERC721 mock for testing
contract ERC721Mock is ERC721 {
    constructor() ERC721("MockNFT", "MNFT") {}

    function mint(address to, uint256 tokenId) public {
        _mint(to, tokenId);
    }
}

contract LPTokenLockerTest is Test {
    LPTokenLocker public locker;
    ERC20Mock public mockToken;
    ERC721Mock public mockNFT;

    address public admin = makeAddr("admin");
    address public manager = makeAddr("manager");
    address public user = makeAddr("user");
    address public recipient = makeAddr("recipient");

    uint256 public constant LOCK_DURATION = 180 days;
    uint256 public constant FIRST_UNLOCK_TIME = 150 days;
    uint256 public constant FIRST_UNLOCK_PERCENTAGE = 2500; // 25%

    event AssetLocked(
        LPTokenLocker.TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        string dexSource,
        uint256 assetIndex
    );

    event AssetWithdrawn(
        LPTokenLocker.TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        address indexed recipient,
        uint256 assetIndex
    );

    event PartialWithdrawal(uint256 indexed assetIndex, uint256 phase, uint256 amount, uint256 timestamp);

    function setUp() public {
        // Deploy contracts
        locker = new LPTokenLocker(admin);
        mockToken = new ERC20Mock();
        mockNFT = new ERC721Mock();

        // Setup roles
        vm.startPrank(admin);
        locker.grantRole(locker.LOCK_MANAGER_ROLE(), manager);
        vm.stopPrank();

        // Configure unlock schedule
        vm.startPrank(manager);
        locker.configureUnlockSchedule(
            block.timestamp + FIRST_UNLOCK_TIME, block.timestamp + LOCK_DURATION, FIRST_UNLOCK_PERCENTAGE
        );
        vm.stopPrank();
    }

    function testConstructor() public {
        // Test constructor with valid admin
        LPTokenLocker newLocker = new LPTokenLocker(admin);
        assertTrue(newLocker.hasRole(newLocker.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(newLocker.hasRole(newLocker.LOCK_MANAGER_ROLE(), admin));
        assertTrue(newLocker.hasRole(newLocker.ASSET_RECOVERY_ROLE(), admin));
    }

    function testConstructorRevertsWithZeroAddress() public {
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        new LPTokenLocker(address(0));
    }

    function testConfigureUnlockSchedule() public {
        // Deploy new locker to test configuration
        LPTokenLocker newLocker = new LPTokenLocker(admin);

        vm.startPrank(admin);

        uint256 firstUnlock = block.timestamp + 150 days;
        uint256 secondUnlock = block.timestamp + 180 days;
        uint256 percentage = 2500;

        vm.expectEmit(true, true, true, true);
        emit LPTokenLocker.UnlockScheduleConfigured(firstUnlock, secondUnlock, percentage);

        newLocker.configureUnlockSchedule(firstUnlock, secondUnlock, percentage);

        (bool configured, uint256 first, uint256 second, uint256 percent) = newLocker.getUnlockSchedule();
        assertTrue(configured);
        assertEq(first, firstUnlock);
        assertEq(second, secondUnlock);
        assertEq(percent, percentage);

        vm.stopPrank();
    }

    function testConfigureUnlockScheduleRevertsIfAlreadyConfigured() public {
        vm.startPrank(manager);
        vm.expectRevert(LPTokenLocker.LPTokenLocker__UnlockScheduleAlreadyConfigured.selector);
        locker.configureUnlockSchedule(
            block.timestamp + FIRST_UNLOCK_TIME, block.timestamp + LOCK_DURATION, FIRST_UNLOCK_PERCENTAGE
        );
        vm.stopPrank();
    }

    function testConfigureUnlockScheduleRevertsWithInvalidSchedule() public {
        LPTokenLocker newLocker = new LPTokenLocker(admin);

        vm.startPrank(admin);

        // Test first unlock time >= second unlock time
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(block.timestamp + 180 days, block.timestamp + 150 days, 2500);

        // Test invalid percentage (0)
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(block.timestamp + 150 days, block.timestamp + 180 days, 0);

        // Test invalid percentage (>= 10000)
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidUnlockSchedule.selector);
        newLocker.configureUnlockSchedule(block.timestamp + 150 days, block.timestamp + 180 days, 10000);

        vm.stopPrank();
    }

    function testLockERC20Token() public {
        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);

        vm.startPrank(manager);
        mockToken.approve(address(locker), amount);

        vm.expectEmit(true, true, true, true);
        emit AssetLocked(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome", 0);

        uint256 assetIndex = locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome");

        vm.stopPrank();

        // Verify token was locked
        assertEq(mockToken.balanceOf(address(locker)), amount);
        assertEq(assetIndex, 0);
        assertEq(locker.getLockedAssetsCount(), 1);

        // Verify asset record was created
        (
            LPTokenLocker.TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,
            uint256 lockEndTime,
            bool isWithdrawn,
            string memory dexSource
        ) = locker.getLockedAsset(0);

        assertEq(uint256(tokenType), uint256(LPTokenLocker.TokenType.ERC20));
        assertEq(tokenAddress, address(mockToken));
        assertEq(tokenIdOrAmount, amount);
        assertEq(lockEndTime, block.timestamp + LOCK_DURATION);
        assertEq(isWithdrawn, false);
        assertEq(dexSource, "Aerodrome");
        assertEq(locker.getOriginalAmount(0), amount);
    }

    function testLockERC721NFT() public {
        uint256 tokenId = 1;
        mockNFT.mint(manager, tokenId);

        vm.startPrank(manager);
        mockNFT.approve(address(locker), tokenId);

        vm.expectEmit(true, true, true, true);
        emit AssetLocked(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId, "Uniswap", 0);

        uint256 assetIndex = locker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId, "Uniswap");

        vm.stopPrank();

        // Verify NFT was locked
        assertEq(mockNFT.ownerOf(tokenId), address(locker));
        assertEq(assetIndex, 0);
        assertEq(locker.getLockedAssetsCount(), 1);

        // Verify asset record was created
        (
            LPTokenLocker.TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,
            uint256 lockEndTime,
            bool isWithdrawn,
            string memory dexSource
        ) = locker.getLockedAsset(0);

        assertEq(uint256(tokenType), uint256(LPTokenLocker.TokenType.ERC721));
        assertEq(tokenAddress, address(mockNFT));
        assertEq(tokenIdOrAmount, tokenId);
        assertEq(lockEndTime, block.timestamp + LOCK_DURATION);
        assertEq(isWithdrawn, false);
        assertEq(dexSource, "Uniswap");
    }

    function testLockAssetRevertsWithInvalidInputs() public {
        vm.startPrank(manager);

        // Test invalid address
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(0), 1000, "Test");

        // Test invalid amount for ERC20
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAmount.selector);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), 0, "Test");

        vm.stopPrank();
    }

    function testPartialWithdrawalERC20() public {
        // Setup locked ERC20
        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);

        vm.startPrank(manager);
        mockToken.approve(address(locker), amount);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome");
        vm.stopPrank();

        // Fast forward to first unlock time
        vm.warp(block.timestamp + FIRST_UNLOCK_TIME + 1);

        // Perform partial withdrawal
        uint256 expectedWithdrawal = (amount * FIRST_UNLOCK_PERCENTAGE) / 10000;

        vm.startPrank(manager);

        vm.expectEmit(true, true, true, true);
        emit PartialWithdrawal(0, 1, expectedWithdrawal, block.timestamp);

        vm.expectEmit(true, true, true, true);
        emit AssetWithdrawn(LPTokenLocker.TokenType.ERC20, address(mockToken), expectedWithdrawal, recipient, 0);

        bool success = locker.withdrawAsset(0, recipient, true);
        assertTrue(success);

        vm.stopPrank();

        // Verify 25% was withdrawn
        assertEq(mockToken.balanceOf(recipient), expectedWithdrawal);
        assertEq(mockToken.balanceOf(address(locker)), amount - expectedWithdrawal);
        assertTrue(locker.isPartiallyWithdrawn(0));

        // Verify asset record was updated
        (,, uint256 remainingAmount,, bool isWithdrawn,) = locker.getLockedAsset(0);
        assertEq(remainingAmount, amount - expectedWithdrawal);
        assertFalse(isWithdrawn);
    }

    function testFullWithdrawalERC20() public {
        // Setup locked ERC20
        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);

        vm.startPrank(manager);
        mockToken.approve(address(locker), amount);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome");
        vm.stopPrank();

        // Fast forward to full unlock time
        vm.warp(block.timestamp + LOCK_DURATION + 1);

        // Perform full withdrawal
        vm.startPrank(manager);

        vm.expectEmit(true, true, true, true);
        emit AssetWithdrawn(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, recipient, 0);

        bool success = locker.withdrawAsset(0, recipient, false);
        assertTrue(success);

        vm.stopPrank();

        // Verify full amount was withdrawn
        assertEq(mockToken.balanceOf(recipient), amount);
        assertEq(mockToken.balanceOf(address(locker)), 0);

        // Verify asset record was updated
        (,,,, bool isWithdrawn,) = locker.getLockedAsset(0);
        assertTrue(isWithdrawn);
    }

    function testFullWithdrawalERC721() public {
        // Setup locked NFT
        uint256 tokenId = 1;
        mockNFT.mint(manager, tokenId);

        vm.startPrank(manager);
        mockNFT.approve(address(locker), tokenId);
        locker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId, "Uniswap");
        vm.stopPrank();

        // Fast forward to full unlock time
        vm.warp(block.timestamp + LOCK_DURATION + 1);

        // Perform full withdrawal
        vm.startPrank(manager);

        vm.expectEmit(true, true, true, true);
        emit AssetWithdrawn(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId, recipient, 0);

        bool success = locker.withdrawAsset(0, recipient, false);
        assertTrue(success);

        vm.stopPrank();

        // Verify NFT was withdrawn
        assertEq(mockNFT.ownerOf(tokenId), recipient);

        // Verify asset record was updated
        (,,,, bool isWithdrawn,) = locker.getLockedAsset(0);
        assertTrue(isWithdrawn);
    }

    function testCannotPartiallyWithdrawNFT() public {
        // Setup locked NFT
        uint256 tokenId = 1;
        mockNFT.mint(manager, tokenId);

        vm.startPrank(manager);
        mockNFT.approve(address(locker), tokenId);
        locker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId, "Uniswap");
        vm.stopPrank();

        // Fast forward to first unlock time
        vm.warp(block.timestamp + FIRST_UNLOCK_TIME + 1);

        // Attempt partial withdrawal should fail
        vm.startPrank(manager);
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NFTCannotBePartiallyWithdrawn.selector);
        locker.withdrawAsset(0, recipient, true);
        vm.stopPrank();
    }

    function testWithdrawAssetRevertsWhenStillLocked() public {
        // Setup locked ERC20
        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);

        vm.startPrank(manager);
        mockToken.approve(address(locker), amount);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome");

        // Try to withdraw before unlock time
        vm.expectRevert(LPTokenLocker.LPTokenLocker__StillLocked.selector);
        locker.withdrawAsset(0, recipient, true);

        vm.expectRevert(LPTokenLocker.LPTokenLocker__StillLocked.selector);
        locker.withdrawAsset(0, recipient, false);

        vm.stopPrank();
    }

    function testWithdrawAssetRevertsWithInvalidInputs() public {
        vm.startPrank(manager);

        // Test invalid asset index
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAssetIndex.selector);
        locker.withdrawAsset(999, recipient, false);

        // Setup a locked asset first
        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);
        mockToken.approve(address(locker), amount);
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Aerodrome");

        // Fast forward to unlock time
        vm.warp(block.timestamp + LOCK_DURATION + 1);

        // Test invalid recipient
        vm.expectRevert(LPTokenLocker.LPTokenLocker__InvalidAddress.selector);
        locker.withdrawAsset(0, address(0), false);

        vm.stopPrank();
    }

    function testExtendLockDuration() public {
        uint256 extensionTime = 30 days;

        vm.startPrank(manager);

        (, uint256 originalFirstUnlock, uint256 originalSecondUnlock,) = locker.getUnlockSchedule();

        vm.expectEmit(true, true, true, true);
        emit LPTokenLocker.LockDurationExtended(
            originalSecondUnlock, originalSecondUnlock + extensionTime, extensionTime
        );

        locker.extendLockDuration(extensionTime);

        // Verify schedule was extended
        (, uint256 newFirstUnlock, uint256 newSecondUnlock,) = locker.getUnlockSchedule();
        assertEq(newFirstUnlock, originalFirstUnlock + extensionTime);
        assertEq(newSecondUnlock, originalSecondUnlock + extensionTime);

        vm.stopPrank();
    }

    function testOnERC721Received() public {
        uint256 tokenId = 123;

        // Test NFT receipt
        vm.prank(address(mockNFT));
        bytes4 result = locker.onERC721Received(address(this), user, tokenId, "");
        assertEq(result, locker.onERC721Received.selector);
    }

    function testGetRemainingTimeUntilUnlocks() public {
        // Test before first unlock
        uint256 remainingFirst = locker.getRemainingTimeUntilFirstUnlock();
        uint256 remainingSecond = locker.getRemainingTimeUntilSecondUnlock();

        assertGt(remainingFirst, 0);
        assertGt(remainingSecond, 0);
        assertGt(remainingSecond, remainingFirst);

        // Fast forward past first unlock
        vm.warp(block.timestamp + FIRST_UNLOCK_TIME + 1);

        remainingFirst = locker.getRemainingTimeUntilFirstUnlock();
        remainingSecond = locker.getRemainingTimeUntilSecondUnlock();

        assertEq(remainingFirst, 0);
        assertGt(remainingSecond, 0);

        // Fast forward past second unlock
        vm.warp(block.timestamp + LOCK_DURATION + 1);

        remainingFirst = locker.getRemainingTimeUntilFirstUnlock();
        remainingSecond = locker.getRemainingTimeUntilSecondUnlock();

        assertEq(remainingFirst, 0);
        assertEq(remainingSecond, 0);
    }

    function testAccessControl() public {
        // Test that only lock manager can lock assets
        vm.startPrank(user);
        vm.expectRevert();
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), 1000, "Test");
        vm.stopPrank();

        // Test that only lock manager can withdraw assets
        vm.startPrank(user);
        vm.expectRevert();
        locker.withdrawAsset(0, recipient, false);
        vm.stopPrank();

        // Test that only admin can pause
        vm.startPrank(user);
        vm.expectRevert();
        locker.pause();
        vm.stopPrank();
    }

    function testPauseUnpause() public {
        vm.startPrank(admin);

        // Pause the contract
        locker.pause();
        assertTrue(locker.paused());

        // Unpause the contract
        locker.unpause();
        assertFalse(locker.paused());

        vm.stopPrank();
    }

    function testCannotLockWhenPaused() public {
        vm.prank(admin);
        locker.pause();

        uint256 amount = 1000e18;
        mockToken.mint(manager, amount);

        vm.startPrank(manager);
        mockToken.approve(address(locker), amount);

        // Use the correct error selector for OpenZeppelin's Pausable
        bytes4 selector = bytes4(keccak256("EnforcedPause()"));
        vm.expectRevert(abi.encodeWithSelector(selector));
        locker.lockAsset(LPTokenLocker.TokenType.ERC20, address(mockToken), amount, "Test");

        vm.stopPrank();
    }
}
