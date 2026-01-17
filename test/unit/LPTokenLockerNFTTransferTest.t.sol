// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {LPTokenLocker} from "../../src/LPTokenLocker.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";

/**
 * @title LPTokenLockerNFTTransferTest
 * @notice Tests the specific scenario where NFTs are pre-transferred to LPTokenLocker before lockAsset() is called
 * @dev This test validates the fix for the "ERC721: transfer of token that is not own" error
 */
contract LPTokenLockerNFTTransferTest is Test {
    /* Test Contracts */
    LPTokenLocker public lpTokenLocker;
    MockERC721 public mockNFT;

    /* Test Addresses */
    address public admin = makeAddr("admin");
    address public user = makeAddr("user");
    address public recipient = makeAddr("recipient");

    /* Test Constants */
    uint256 public constant TEST_TOKEN_ID = 12345;
    uint256 public constant FIRST_UNLOCK_PERCENTAGE = 2500; // 25%

    /* Test Variables */
    uint256 public firstUnlockTime;
    uint256 public secondUnlockTime;

    /* Events for Testing */
    event AssetLocked(
        LPTokenLocker.TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        string dexSource,
        uint256 assetIndex
    );

    event AssetReceived(
        LPTokenLocker.TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        address indexed from
    );

    function setUp() public {
        // Set unlock times
        firstUnlockTime = block.timestamp + 150 days; // 5 months
        secondUnlockTime = block.timestamp + 180 days; // 6 months

        // Deploy contracts
        vm.startPrank(admin);
        lpTokenLocker = new LPTokenLocker(admin);
        mockNFT = new MockERC721("Test NFT", "TNFT");

        // Configure unlock schedule
        lpTokenLocker.configureUnlockSchedule(firstUnlockTime, secondUnlockTime, FIRST_UNLOCK_PERCENTAGE);
        vm.stopPrank();

        // Mint NFT to user
        mockNFT.mint(user, TEST_TOKEN_ID);
    }

    /**
     * @notice Test the original working flow: user approves and lockAsset transfers
     */
    function test_lockAsset_NormalFlow() public {
        // User approves LPTokenLocker to transfer NFT
        vm.prank(user);
        mockNFT.approve(address(lpTokenLocker), TEST_TOKEN_ID);

        // Admin locks the asset (normal flow)
        vm.prank(admin);

        // In normal flow, only AssetLocked event is emitted
        // AssetReceived is only emitted when NFT is transferred TO the contract via onERC721Received
        // When lockAsset() calls safeTransferFrom, it doesn't trigger onERC721Received on the same contract
        vm.expectEmit(true, true, true, true);
        emit AssetLocked(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "TestDEX", 0);

        uint256 assetIndex =
            lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "TestDEX");

        // Verify NFT is now owned by LPTokenLocker
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), address(lpTokenLocker));
        assertEq(assetIndex, 0);

        // Verify asset is recorded correctly
        (
            LPTokenLocker.TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,
            uint256 lockEndTime,
            bool isWithdrawn,
            string memory dexSource
        ) = lpTokenLocker.getLockedAsset(0);

        assertEq(uint256(tokenType), uint256(LPTokenLocker.TokenType.ERC721));
        assertEq(tokenAddress, address(mockNFT));
        assertEq(tokenIdOrAmount, TEST_TOKEN_ID);
        assertEq(lockEndTime, secondUnlockTime);
        assertFalse(isWithdrawn);
        assertEq(dexSource, "TestDEX");
    }

    /**
     * @notice Test the problematic scenario: NFT is pre-transferred to LPTokenLocker
     * @dev This is the exact scenario that was failing before our fix
     */
    function test_lockAsset_WithPreTransferredNFT() public {
        // Step 1: User transfers NFT directly to LPTokenLocker (simulating atomic setup)
        vm.prank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), TEST_TOKEN_ID);

        // Verify NFT is now owned by LPTokenLocker
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), address(lpTokenLocker));

        // Step 2: Admin tries to lock the asset (this was failing before)
        vm.prank(admin);
        vm.expectEmit(true, true, true, true);
        emit AssetLocked(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "Uniswap", 0);

        uint256 assetIndex =
            lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "Uniswap");

        // Verify NFT is still owned by LPTokenLocker (no double transfer)
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), address(lpTokenLocker));
        assertEq(assetIndex, 0);

        // Verify asset is recorded correctly
        (
            LPTokenLocker.TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,
            uint256 lockEndTime,
            bool isWithdrawn,
            string memory dexSource
        ) = lpTokenLocker.getLockedAsset(0);

        assertEq(uint256(tokenType), uint256(LPTokenLocker.TokenType.ERC721));
        assertEq(tokenAddress, address(mockNFT));
        assertEq(tokenIdOrAmount, TEST_TOKEN_ID);
        assertEq(lockEndTime, secondUnlockTime);
        assertFalse(isWithdrawn);
        assertEq(dexSource, "Uniswap");
    }

    /**
     * @notice Test the onERC721Received callback is working
     */
    function test_onERC721Received_Callback() public {
        // Expect AssetReceived event when NFT is transferred
        vm.expectEmit(true, true, true, true);
        emit AssetReceived(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, user);

        // Transfer NFT to LPTokenLocker
        vm.prank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), TEST_TOKEN_ID);

        // Verify NFT was received
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), address(lpTokenLocker));
    }

    /**
     * @notice Test atomic setup simulation: transfer + lock in sequence
     * @dev This simulates the exact flow from AtomicUniswapSetup
     */
    function test_atomicSetupSimulation() public {
        console.log("=== ATOMIC SETUP SIMULATION ===");

        // Phase 1: Simulate UniswapLiquiditySetup transferring NFT to LPTokenLocker
        console.log("Phase 1: Transferring NFT to LPTokenLocker");
        vm.prank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), TEST_TOKEN_ID);

        address nftOwner = mockNFT.ownerOf(TEST_TOKEN_ID);
        console.log("NFT owner after transfer:", nftOwner);
        console.log("LPTokenLocker address:", address(lpTokenLocker));
        assertEq(nftOwner, address(lpTokenLocker));

        // Phase 2: Simulate AtomicUniswapSetup calling lockAsset
        console.log("Phase 2: Locking asset in LPTokenLocker");
        vm.prank(admin);
        uint256 assetIndex =
            lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "Uniswap");

        console.log("Asset locked with index:", assetIndex);

        // Phase 3: Verify final state
        console.log("Phase 3: Verifying final state");
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), address(lpTokenLocker));
        assertEq(lpTokenLocker.getLockedAssetsCount(), 1);

        (
            LPTokenLocker.TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,,
            bool isWithdrawn,
            string memory dexSource
        ) = lpTokenLocker.getLockedAsset(0);

        assertEq(uint256(tokenType), uint256(LPTokenLocker.TokenType.ERC721));
        assertEq(tokenAddress, address(mockNFT));
        assertEq(tokenIdOrAmount, TEST_TOKEN_ID);
        assertFalse(isWithdrawn);
        assertEq(dexSource, "Uniswap");

        console.log("=== ATOMIC SETUP SIMULATION SUCCESS ===");
    }

    /**
     * @notice Test withdrawal after lock period
     */
    function test_withdrawAfterLockPeriod() public {
        // First lock the asset (using pre-transfer method)
        vm.prank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), TEST_TOKEN_ID);

        vm.prank(admin);
        lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "Uniswap");

        // Fast forward past lock period
        vm.warp(secondUnlockTime + 1);

        // Withdraw the NFT
        vm.prank(admin);
        bool success = lpTokenLocker.withdrawAsset(0, recipient, false);

        assertTrue(success);
        assertEq(mockNFT.ownerOf(TEST_TOKEN_ID), recipient);

        // Verify asset is marked as withdrawn
        (,,,, bool isWithdrawn,) = lpTokenLocker.getLockedAsset(0);
        assertTrue(isWithdrawn);
    }

    /**
     * @notice Test that NFTs cannot be partially withdrawn
     */
    function test_nftCannotBePartiallyWithdrawn() public {
        // Lock the asset
        vm.prank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), TEST_TOKEN_ID);

        vm.prank(admin);
        lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), TEST_TOKEN_ID, "Uniswap");

        // Fast forward to first unlock time
        vm.warp(firstUnlockTime + 1);

        // Try to partially withdraw NFT (should fail)
        vm.prank(admin);
        vm.expectRevert(LPTokenLocker.LPTokenLocker__NFTCannotBePartiallyWithdrawn.selector);
        lpTokenLocker.withdrawAsset(0, recipient, true);
    }

    /**
     * @notice Test edge case: trying to lock NFT that doesn't exist
     */
    function test_lockNonExistentNFT() public {
        uint256 nonExistentTokenId = 99999;

        vm.prank(admin);
        vm.expectRevert(); // Should revert when trying to check owner of non-existent NFT
        lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), nonExistentTokenId, "TestDEX");
    }

    /**
     * @notice Test edge case: trying to lock NFT owned by someone else
     */
    function test_lockNFTOwnedByOther() public {
        address otherUser = makeAddr("otherUser");
        uint256 otherTokenId = 54321;

        // Mint NFT to other user
        mockNFT.mint(otherUser, otherTokenId);

        // Try to lock without approval or transfer
        vm.prank(admin);
        vm.expectRevert(); // Should revert when trying to transfer from other user
        lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), otherTokenId, "TestDEX");
    }

    /**
     * @notice Test multiple NFTs can be locked
     */
    function test_lockMultipleNFTs() public {
        uint256 tokenId1 = 1001;
        uint256 tokenId2 = 1002;

        // Mint and transfer multiple NFTs
        mockNFT.mint(user, tokenId1);
        mockNFT.mint(user, tokenId2);

        vm.startPrank(user);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), tokenId1);
        mockNFT.safeTransferFrom(user, address(lpTokenLocker), tokenId2);
        vm.stopPrank();

        // Lock both NFTs
        vm.startPrank(admin);
        uint256 assetIndex1 =
            lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId1, "Uniswap");

        uint256 assetIndex2 =
            lpTokenLocker.lockAsset(LPTokenLocker.TokenType.ERC721, address(mockNFT), tokenId2, "Aerodrome");
        vm.stopPrank();

        // Verify both are locked
        assertEq(assetIndex1, 0);
        assertEq(assetIndex2, 1);
        assertEq(lpTokenLocker.getLockedAssetsCount(), 2);

        // Verify ownership
        assertEq(mockNFT.ownerOf(tokenId1), address(lpTokenLocker));
        assertEq(mockNFT.ownerOf(tokenId2), address(lpTokenLocker));
    }
}

/**
 * @title MockERC721
 * @notice Simple ERC721 implementation for testing
 */
contract MockERC721 is ERC721 {
    constructor(string memory name, string memory symbol) ERC721(name, symbol) {}

    function mint(address to, uint256 tokenId) external {
        _mint(to, tokenId);
    }
}
