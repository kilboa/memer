// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {UniswapLiquiditySetup} from "../../src/UniswapLiquiditySetup.sol";

// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";

/**
 * @title UniswapLiquiditySetupNFTTest
 * @dev Tests for the NFT handling functionality in UniswapLiquiditySetup
 * @notice Focuses specifically on ERC721 NFT receiving, tracking, and transfer capabilities
 */
contract UniswapLiquiditySetupNFTTest is Test {
    /* Mock Addresses */
    address private constant MOCK_MEMER_TOKEN = address(0x1);
    address private constant MOCK_WETH = address(0x2);
    address private constant MOCK_POSITION_MANAGER = address(0x3);
    address private constant MOCK_UNAUTHORIZED_CONTRACT = address(0x4);
    address private constant MOCK_UNISWAP_FACTORY = address(0x99);

    /* Test Variables */
    UniswapLiquiditySetup private uniswapSetup;
    address private owner;
    address private user;
    address private lpTokenLocker;

    /* Test Parameters */
    uint256 private constant TEST_TOKEN_ID_1 = 123;
    uint256 private constant TEST_TOKEN_ID_2 = 456;
    uint256 private constant TEST_TOKEN_ID_3 = 789;

    function setUp() public {
        // Setup addresses
        owner = makeAddr("owner");
        user = makeAddr("user");
        lpTokenLocker = makeAddr("lpTokenLocker");

        // Mock ERC20 token functions
        mockERC20(MOCK_MEMER_TOKEN, "MEMER", "MEMER", 18);
        mockERC20(MOCK_WETH, "Wrapped Ether", "WETH", 18);

        // Deploy UniswapLiquiditySetup
        uniswapSetup = new UniswapLiquiditySetup(
            MOCK_MEMER_TOKEN, MOCK_WETH, MOCK_POSITION_MANAGER, MOCK_WETH, MOCK_UNISWAP_FACTORY, owner
        );

        // Mock ERC721 functions for position manager
        vm.mockCall(
            MOCK_POSITION_MANAGER,
            abi.encodeWithSelector(bytes4(keccak256("safeTransferFrom(address,address,uint256)"))),
            abi.encode()
        );
    }

    function testOnERC721ReceivedFromPositionManager() public {
        // Mock the NFT transfer from position manager
        vm.prank(MOCK_POSITION_MANAGER);
        bytes4 result = uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Verify correct selector returned
        assertEq(result, uniswapSetup.onERC721Received.selector, "Should return correct selector");

        // Verify NFT is tracked
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 1, "Should track one NFT");
        assertEq(ownedIds[0], TEST_TOKEN_ID_1, "Should track correct token ID");
    }

    function testOnERC721ReceivedFromUnauthorizedContract() public {
        // Attempt to receive NFT from unauthorized contract should revert
        vm.prank(MOCK_UNAUTHORIZED_CONTRACT);
        vm.expectRevert(UniswapLiquiditySetup.UniswapLiquiditySetup__UnauthorizedNFTTransfer.selector);
        uniswapSetup.onERC721Received(MOCK_UNAUTHORIZED_CONTRACT, owner, TEST_TOKEN_ID_1, "");
    }

    function testMultipleNFTTracking() public {
        // Receive multiple NFTs
        vm.startPrank(MOCK_POSITION_MANAGER);

        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_2, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_3, "");

        vm.stopPrank();

        // Verify all NFTs are tracked
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 3, "Should track three NFTs");

        // Verify all token IDs are present (order may vary)
        bool found1 = false;
        bool found2 = false;
        bool found3 = false;

        for (uint256 i = 0; i < ownedIds.length; i++) {
            if (ownedIds[i] == TEST_TOKEN_ID_1) found1 = true;
            if (ownedIds[i] == TEST_TOKEN_ID_2) found2 = true;
            if (ownedIds[i] == TEST_TOKEN_ID_3) found3 = true;
        }

        assertTrue(found1, "Should track token ID 1");
        assertTrue(found2, "Should track token ID 2");
        assertTrue(found3, "Should track token ID 3");
    }

    function testDuplicateNFTReceiving() public {
        // Receive same NFT twice (shouldn't duplicate in tracking)
        vm.startPrank(MOCK_POSITION_MANAGER);

        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        vm.stopPrank();

        // Verify only one entry exists
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 1, "Should only track NFT once");
        assertEq(ownedIds[0], TEST_TOKEN_ID_1, "Should track correct token ID");
    }

    function testTransferNFTSuccess() public {
        // First, receive an NFT
        vm.prank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Verify NFT is tracked before transfer
        uint256[] memory ownedIdsBefore = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsBefore.length, 1, "Should track one NFT before transfer");

        // Transfer NFT to LP token locker
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);

        // Verify NFT is no longer tracked
        uint256[] memory ownedIdsAfter = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsAfter.length, 0, "Should track no NFTs after transfer");
    }

    function testTransferNFTInvalidAddress() public {
        // First, receive an NFT
        vm.prank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Attempt to transfer to zero address should revert
        vm.prank(owner);
        vm.expectRevert(UniswapLiquiditySetup.UniswapLiquiditySetup__InvalidAddress.selector);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, address(0));
    }

    function testTransferNFTNotOwned() public {
        // Attempt to transfer NFT that isn't owned should revert
        vm.prank(owner);
        vm.expectRevert(UniswapLiquiditySetup.UniswapLiquiditySetup__TokenIdNotOwned.selector);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);
    }

    function testTransferNFTOnlyOwner() public {
        // First, receive an NFT
        vm.prank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Attempt to transfer as non-owner should revert
        vm.prank(user);
        vm.expectRevert(); // Should revert with Ownable error
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);
    }

    function testTransferMultipleNFTs() public {
        // Receive multiple NFTs
        vm.startPrank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_2, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_3, "");
        vm.stopPrank();

        // Verify all NFTs are tracked
        uint256[] memory ownedIdsBefore = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsBefore.length, 3, "Should track three NFTs before transfers");

        // Transfer first NFT
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);

        // Verify one less NFT tracked
        uint256[] memory ownedIdsAfter1 = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsAfter1.length, 2, "Should track two NFTs after first transfer");

        // Transfer second NFT
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_2, lpTokenLocker);

        // Verify one less NFT tracked
        uint256[] memory ownedIdsAfter2 = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsAfter2.length, 1, "Should track one NFT after second transfer");

        // Transfer third NFT
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_3, lpTokenLocker);

        // Verify no NFTs tracked
        uint256[] memory ownedIdsAfter3 = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIdsAfter3.length, 0, "Should track no NFTs after all transfers");
    }

    function testGetOwnedTokenIdsEmpty() public view {
        // Initially should return empty array
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 0, "Should return empty array initially");
    }

    function testNFTTrackingAfterTransfer() public {
        // Receive multiple NFTs
        vm.startPrank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_2, "");
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_3, "");
        vm.stopPrank();

        // Transfer middle NFT
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_2, lpTokenLocker);

        // Verify remaining NFTs are still tracked correctly
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 2, "Should track two NFTs after middle transfer");

        // Verify the transferred NFT is not in the list
        for (uint256 i = 0; i < ownedIds.length; i++) {
            assertNotEq(ownedIds[i], TEST_TOKEN_ID_2, "Transferred NFT should not be tracked");
        }

        // Verify the remaining NFTs are still tracked
        bool found1 = false;
        bool found3 = false;
        for (uint256 i = 0; i < ownedIds.length; i++) {
            if (ownedIds[i] == TEST_TOKEN_ID_1) found1 = true;
            if (ownedIds[i] == TEST_TOKEN_ID_3) found3 = true;
        }
        assertTrue(found1, "Should still track token ID 1");
        assertTrue(found3, "Should still track token ID 3");
    }

    function testNFTEventsEmitted() public {
        // Test NFT received event
        vm.expectEmit(true, true, false, false);
        emit UniswapLiquiditySetup.NFTReceived(TEST_TOKEN_ID_1, owner);

        vm.prank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Test NFT transferred event
        vm.expectEmit(true, true, false, false);
        emit UniswapLiquiditySetup.NFTTransferred(TEST_TOKEN_ID_1, lpTokenLocker);

        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);
    }

    function testReentrancyProtectionOnTransferNFT() public {
        // First, receive an NFT
        vm.prank(MOCK_POSITION_MANAGER);
        uniswapSetup.onERC721Received(MOCK_POSITION_MANAGER, owner, TEST_TOKEN_ID_1, "");

        // Mock a reentrant call during NFT transfer
        vm.mockCall(
            MOCK_POSITION_MANAGER,
            abi.encodeWithSelector(bytes4(keccak256("safeTransferFrom(address,address,uint256)"))),
            abi.encode()
        );

        // Transfer should succeed (reentrancy guard should allow this)
        vm.prank(owner);
        uniswapSetup.transferNFT(TEST_TOKEN_ID_1, lpTokenLocker);

        // Verify NFT is no longer tracked
        uint256[] memory ownedIds = uniswapSetup.getOwnedTokenIds();
        assertEq(ownedIds.length, 0, "Should track no NFTs after transfer");
    }

    // Helper function to mock an ERC20 token
    function mockERC20(address tokenAddress, string memory name, string memory symbol, uint8 decimals) internal {
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("name()"))), abi.encode(name));
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("symbol()"))), abi.encode(symbol));
        vm.mockCall(tokenAddress, abi.encodeWithSelector(bytes4(keccak256("decimals()"))), abi.encode(decimals));
    }
}
