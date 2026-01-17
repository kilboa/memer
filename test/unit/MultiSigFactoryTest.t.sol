// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
// import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
// import {console} from "forge-std/console.sol";

contract MultiSigFactoryTest is Test {
    MultiSigFactory public factory;

    // Test addresses
    address[] public owners;
    address public deployer;
    address public nonDeployer;

    event WalletCreated(address wallet, address[] owners, uint256 threshold, uint256 dailyLimit);

    function setUp() public {
        // Setup test addresses
        deployer = makeAddr("deployer");
        nonDeployer = makeAddr("nonDeployer");

        // Fund deployer
        vm.deal(deployer, 100 ether);

        // Deploy factory
        vm.prank(deployer);
        factory = new MultiSigFactory();

        // Setup default owners
        owners = new address[](3);
        owners[0] = makeAddr("owner1");
        owners[1] = makeAddr("owner2");
        owners[2] = makeAddr("owner3");
    }

    // Test basic wallet creation
    function testCreateWallet() public {
        vm.prank(deployer);
        address walletAddress = factory.createWallet(
            owners,
            2, // threshold
            10 ether, // daily limit
            1 days // timelock duration
        );

        assertTrue(walletAddress != address(0), "Wallet not created");
        assertEq(factory.getWalletCount(), 1, "Wallet count not incremented");
    }

    // Test wallet creation with ETH value
    function testCreateWalletWithValue() public {
        uint256 initialValue = 1 ether;

        vm.prank(deployer);
        address walletAddress = factory.createWallet{value: initialValue}(owners, 2, 10 ether, 1 days);

        assertEq(address(walletAddress).balance, initialValue, "Initial value not transferred");
    }

    // Test getting wallet by index
    function testGetWalletAtIndex() public {
        // Create multiple wallets
        vm.startPrank(deployer);
        address wallet1 = factory.createWallet(owners, 2, 10 ether, 1 days);
        address wallet2 = factory.createWallet(owners, 2, 20 ether, 2 days);
        vm.stopPrank();

        assertEq(factory.getWalletAtIndex(0), wallet1, "First wallet mismatch");
        assertEq(factory.getWalletAtIndex(1), wallet2, "Second wallet mismatch");
    }

    // Test invalid index retrieval
    function testGetWalletAtInvalidIndex() public {
        vm.prank(deployer);
        factory.createWallet(owners, 2, 10 ether, 1 days);

        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigFactory.MultiSigFactory__InvalidIndex.selector,
                1, // provided index
                0 // max index
            )
        );
        factory.getWalletAtIndex(1);
    }

    // Test getting all deployed wallets
    function testGetDeployedWallets() public {
        vm.startPrank(deployer);
        address wallet1 = factory.createWallet(owners, 2, 10 ether, 1 days);
        address wallet2 = factory.createWallet(owners, 2, 20 ether, 2 days);
        address wallet3 = factory.createWallet(owners, 2, 30 ether, 3 days);
        vm.stopPrank();

        address[] memory deployedWallets = factory.getDeployedWallets();

        assertEq(deployedWallets.length, 3, "Wrong number of wallets");
        assertEq(deployedWallets[0], wallet1, "First wallet mismatch");
        assertEq(deployedWallets[1], wallet2, "Second wallet mismatch");
        assertEq(deployedWallets[2], wallet3, "Third wallet mismatch");
    }

    // Test wallet creation with edge cases
    function testCreateWalletEdgeCases() public {
        vm.startPrank(deployer);

        // Test with minimum threshold (1)
        address wallet1 = factory.createWallet(owners, 1, 10 ether, 1 days);
        assertTrue(wallet1 != address(0), "Failed to create wallet with min threshold");

        // Test with maximum threshold (equal to owner count)
        address wallet2 = factory.createWallet(owners, 3, 10 ether, 1 days);
        assertTrue(wallet2 != address(0), "Failed to create wallet with max threshold");

        // Test with maximum possible daily limit
        address wallet3 = factory.createWallet(owners, 2, type(uint256).max, 1 days);
        assertTrue(wallet3 != address(0), "Failed to create wallet with max daily limit");

        // Test with zero timelock duration
        address wallet4 = factory.createWallet(owners, 2, 10 ether, 0);
        assertTrue(wallet4 != address(0), "Failed to create wallet with zero timelock");

        vm.stopPrank();
    }

    // Test wallet creation validation
    function testCreateWalletValidation() public {
        vm.startPrank(deployer);

        // Test with empty owners array
        address[] memory emptyOwners = new address[](0);
        vm.expectRevert(); // Expected revert from wallet initialization
        factory.createWallet(emptyOwners, 1, 10 ether, 1 days);

        // Test with threshold > owners count
        vm.expectRevert(); // Expected revert from wallet initialization
        factory.createWallet(owners, 4, 10 ether, 1 days);

        // Test with threshold = 0
        vm.expectRevert(); // Expected revert from wallet initialization
        factory.createWallet(owners, 0, 10 ether, 1 days);

        vm.stopPrank();
    }

    // Test wallet count tracking
    function testWalletCountTracking() public {
        assertEq(factory.getWalletCount(), 0, "Initial count should be 0");

        vm.startPrank(deployer);
        factory.createWallet(owners, 2, 10 ether, 1 days);
        assertEq(factory.getWalletCount(), 1, "Count after first wallet");

        factory.createWallet(owners, 2, 20 ether, 2 days);
        assertEq(factory.getWalletCount(), 2, "Count after second wallet");
        vm.stopPrank();
    }

    // Test events
    function testWalletCreationEvent() public {
        vm.prank(deployer);

        // Use expectEmit to check event parameters
        vm.expectEmit(true, true, true, true);

        // Actually create the wallet
        factory.createWallet(owners, 2, 10 ether, 1 days);

        // Predict the address of the wallet that was created
        address predictedWalletAddress = factory.getWalletAtIndex(factory.getWalletCount() - 1);

        // Emit the expected event with predicted wallet address
        emit WalletCreated(predictedWalletAddress, owners, 2, 10 ether);
    }
}
