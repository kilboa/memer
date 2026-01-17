// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Enum} from "@safe-contracts/contracts/libraries/Enum.sol";
import {Test} from "forge-std/Test.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {console} from "forge-std/console.sol";

contract MultiSigSystemTest is Test {
    MultiSigFactory public factory;
    MultiSigWallet public wallet;

    uint256 internal owner1PrivateKey;
    uint256 internal owner2PrivateKey;
    uint256 internal owner3PrivateKey;

    address public owner1;
    address public owner2;
    address public owner3;
    address public nonOwner;

    event LargeTransactionExecuted(
        address indexed executor, address indexed recipient, uint256 amount, bool isERC20, address tokenAddress
    );

    // Runs before each test function
    function setUp() public {
        // Generate known private keys
        owner1PrivateKey = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        owner2PrivateKey = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
        owner3PrivateKey = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a;

        // Create test addresses
        owner1 = vm.addr(owner1PrivateKey);
        owner2 = vm.addr(owner2PrivateKey);
        owner3 = vm.addr(owner3PrivateKey);
        nonOwner = makeAddr("nonOwner");

        // Fund the test addresses
        vm.deal(owner1, 1000 ether);
        vm.deal(owner2, 1000 ether);
        vm.deal(owner3, 1000 ether);

        // Deploy factory
        factory = new MultiSigFactory();

        // Create initial wallet configuration
        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;

        // Create wallet through factory
        vm.startPrank(owner1);
        address walletAddress = factory.createWallet(
            owners,
            2, // 2-of-3 threshold
            type(uint256).max, // daily limit
            0 days // timelock duration
        );
        vm.stopPrank();

        vm.deal(walletAddress, 10 ether);

        wallet = MultiSigWallet(payable(walletAddress));
    }

    // Wallet Creation Test
    function testWalletCreation() public view {
        // Verify owners
        assertTrue(wallet.isOwner(owner1));
        assertTrue(wallet.isOwner(owner2));
        assertTrue(wallet.isOwner(owner3));
        assertFalse(wallet.isOwner(nonOwner));

        // Log the wallet address prominently
        console.log("MultiSigWallet Address:", address(wallet));
    }

    // Signature and Threshold Test
    function testThresholdRequirement() public {
        // Prepare a transaction
        address recipient = nonOwner;
        uint256 amount = 1 ether;
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", recipient, amount);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            recipient,
            amount,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Sort owners to ensure ascending order
        address[] memory sortedOwners = new address[](3);
        sortedOwners[0] = owner1 < owner2 ? (owner1 < owner3 ? owner1 : owner3) : (owner2 < owner3 ? owner2 : owner3);
        sortedOwners[1] =
            owner1 == sortedOwners[0] ? (owner2 < owner3 ? owner2 : owner3) : (owner1 < owner3 ? owner1 : owner3);
        sortedOwners[2] = owner3;

        // Sign with sorted owners' private keys
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures
        bytes memory signatures;

        // Crucial part: Ensure signatures are in order of ascending addresses
        if (owner1 < owner2) {
            signatures = abi.encodePacked(abi.encodePacked(r1, s1, v1), abi.encodePacked(r2, s2, v2));
        } else {
            signatures = abi.encodePacked(abi.encodePacked(r2, s2, v2), abi.encodePacked(r1, s1, v1));
        }

        // Execute transaction with two signatures
        bool success = wallet.executeTransactionWithChecks(
            recipient, amount, transferData, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)), signatures
        );

        assertTrue(success, "Transaction should be successful with two signatures");
    }

    function testHandlePayment() public {
        // Setup initial balance for the wallet
        vm.deal(address(wallet), 10 ether);

        // Create transaction data
        bytes memory data = "";

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            address(0), // to
            0, // value
            data, // data
            Enum.Operation.Call,
            100000, // safeTxGas
            21000, // baseGas
            1 gwei, // gasPrice
            address(0), // gasToken
            payable(owner1), // refundReceiver
            wallet.nonce()
        );

        // Generate signatures from owner1 and owner2
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures (ensure they're sorted by signer address)
        bytes memory signatures =
            owner1 < owner2 ? abi.encodePacked(r1, s1, v1, r2, s2, v2) : abi.encodePacked(r2, s2, v2, r1, s1, v1);

        // Execute transaction with signatures
        vm.prank(address(wallet));
        bool success = wallet.executeTransactionWithChecks(
            address(0), 0, data, Enum.Operation.Call, 100000, 21000, 1 gwei, address(0), payable(owner1), signatures
        );

        assertTrue(success);
    }

    function testGasAvailabilityCheck() public {
        // Test with insufficient gas
        uint256 safeTxGas = 1000000; // High gas requirement
        vm.expectRevert("GS010"); // Expect insufficient gas error

        // Create a minimal transaction that would trigger gas check
        bytes memory data = abi.encodeWithSelector(
            wallet.executeTransactionWithChecks.selector,
            address(0),
            0,
            "",
            Enum.Operation.Call,
            safeTxGas,
            0,
            0,
            address(0),
            payable(address(0)),
            "" // Empty signatures
        );

        // Execute with limited gas
        vm.prank(address(wallet));
        (bool success,) = address(wallet).call{gas: safeTxGas}(data);
        assertFalse(success);
    }

    function testTokenTransferSecurity() public {
        // Deploy a test ERC20 token and mint tokens to the wallet
        MockERC20 testToken = new MockERC20();
        uint256 transferAmount = 1000;
        testToken.mint(address(wallet), transferAmount);

        // Prepare the transfer data for the ERC20 token
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", owner1, transferAmount);

        // Generate the transaction hash that will need to be signed
        bytes32 txHash = wallet.getTransactionHash(
            address(testToken), // to (token contract)
            0, // value (0 for token transfers)
            transferData, // function call data
            Enum.Operation.Call, // normal call
            0, // safeTxGas
            0, // baseGas
            0, // gasPrice
            address(0), // gasToken
            payable(address(0)), // refundReceiver
            wallet.nonce() // transaction nonce
        );

        // Generate signatures from two owners
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures in the correct order (sorted by signer address)
        bytes memory signatures;
        if (owner1 < owner2) {
            signatures = abi.encodePacked(r1, s1, v1, r2, s2, v2);
        } else {
            signatures = abi.encodePacked(r2, s2, v2, r1, s1, v1);
        }

        // Execute the token transfer through the multisig wallet
        vm.prank(address(wallet));
        bool success = wallet.executeTransactionWithChecks(
            address(testToken),
            0,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            signatures
        );

        // Verify the results
        assertTrue(success, "Transaction execution failed");
        assertEq(testToken.balanceOf(owner1), transferAmount, "Token transfer failed");
    }

    // Owner Management Tests
    function testRemoveOwner() public {
        vm.prank(address(wallet));
        wallet.removeOwner(owner3);

        assertFalse(wallet.isOwner(owner3), "Owner should be removed");
        assertTrue(wallet.isOwner(owner1), "Other owners should remain");
        assertTrue(wallet.isOwner(owner2), "Other owners should remain");
    }

    function testCannotRemoveLastOwner() public {
        vm.startPrank(address(wallet));

        // 1. Lower threshold to 1 before removing owners
        wallet.adjustThreshold(1);

        // 2. Remove first two owners
        wallet.removeOwner(owner2);
        assertEq(wallet.getOwners().length, 2);

        wallet.removeOwner(owner3);
        assertEq(wallet.getOwners().length, 1);

        // 3. Attempt to remove the last owner should fail
        vm.expectRevert(MultiSigWallet.MultiSigWallet__CannotRemoveLastOwner.selector);
        wallet.removeOwner(owner1);

        vm.stopPrank();
    }

    // This test verifies we can successfully move to a 2-of-2 configuration
    function testAllowTwoOfTwoConfiguration() public {
        vm.startPrank(address(wallet));

        // Initial state should be 2-of-3
        assertEq(wallet.getOwners().length, 3);
        assertEq(wallet.getThreshold(), 2);

        // Remove one owner to create 2-of-2 configuration
        wallet.removeOwner(owner3);

        // Verify new state
        assertEq(wallet.getOwners().length, 2);
        assertEq(wallet.getThreshold(), 2);

        // Verify remaining owners
        address[] memory remainingOwners = wallet.getOwners();
        assertTrue(
            (remainingOwners[0] == owner1 && remainingOwners[1] == owner2)
                || (remainingOwners[0] == owner2 && remainingOwners[1] == owner1)
        );

        vm.stopPrank();
    }

    // This test verifies we can replace an owner while maintaining the same configuration
    function testOwnerReplacement() public {
        vm.startPrank(address(wallet));

        // Create a new owner address for replacement
        address newOwner = address(0x999);

        // Remove one owner
        wallet.removeOwner(owner3);
        assertEq(wallet.getOwners().length, 2);

        // Add new owner (using Safe's addOwner function)
        wallet.addOwnerWithThreshold(newOwner, 2);

        // Verify final state
        assertEq(wallet.getOwners().length, 3);
        assertEq(wallet.getThreshold(), 2);
        assertTrue(wallet.isOwner(newOwner));

        vm.stopPrank();
    }

    // This test verifies that non-owners cannot remove owners
    function testOnlyOwnerCanRemoveOwner() public {
        // Try to remove an owner from a non-owner address
        vm.startPrank(nonOwner);

        // This should fail because the caller is not authorized
        vm.expectRevert(); // Safe contract will revert with an unauthorized error
        wallet.removeOwner(owner3);

        vm.stopPrank();
    }

    // This test verifies that we can't remove a non-existent owner
    function testCannotRemoveNonOwner() public {
        vm.startPrank(address(wallet));

        // Try to remove an address that isn't an owner
        vm.expectRevert(MultiSigWallet.MultiSigWallet__NotAnOwner.selector);
        wallet.removeOwner(nonOwner);

        vm.stopPrank();
    }

    function testProperOwnerRemovalSequence() public {
        vm.startPrank(address(wallet));

        // 1. Lower threshold
        wallet.adjustThreshold(1);

        // 2. Now we can remove an owner
        wallet.removeOwner(owner3);

        // Verify owner count and threshold
        assertEq(wallet.getOwners().length, 2);
        assertEq(wallet.getThreshold(), 1);

        // 3. Can raise threshold back if needed
        wallet.adjustThreshold(2);

        vm.stopPrank();
    }

    function testThresholdManagement() public {
        vm.startPrank(address(wallet));

        // Cannot set threshold to zero
        vm.expectRevert(MultiSigWallet.MultiSigWallet__ThresholdTooLow.selector);
        wallet.adjustThreshold(0);

        // Cannot set threshold higher than owner count
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigWallet.MultiSigWallet__ThresholdTooHigh.selector,
                4, // attempted threshold
                3 // owner count
            )
        );
        wallet.adjustThreshold(4);

        vm.stopPrank();
    }

    // Threshold Management Tests
    function testChangeThreshold() public {
        // Simulating changing threshold (would use Safe's method)
        vm.prank(address(wallet));
        wallet.changeThreshold(3); // Change to require all 3 signatures

        // Verify threshold changed
        assertEq(wallet.getThreshold(), 3, "Threshold should update");
    }

    function testChangeThresholdBeyondOwners() public {
        // Attempt to set threshold higher than number of owners
        vm.prank(address(wallet));
        vm.expectRevert(); // Expect a revert, exact error depends on Safe implementation
        wallet.changeThreshold(4); // More than 3 owners
    }

    // Signature Verification Tests
    function testSigningCapability() public view {
        bytes32 testHash = keccak256(abi.encodePacked("test"));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(owner1PrivateKey, testHash);

        // Verify signature
        address signer = ecrecover(testHash, v, r, s);
        assertEq(signer, owner1, "Signing failed");
    }

    // Helper function for manual signature generation
    function _sign(uint256 privateKey, bytes32 digest) internal pure returns (uint8, bytes32, bytes32) {
        try vm.sign(privateKey, digest) returns (uint8 v, bytes32 r, bytes32 s) {
            return (v, r, s);
        } catch Error(string memory reason) {
            console.log("Signature Error:", reason);
            assertTrue(false, "Signature generation failed");
            // This will never be reached due to the assertTrue, but satisfies the compiler
            return (0, bytes32(0), bytes32(0));
        }
    }

    // Large Transaction Test
    function testLargeTransactionEmitsEvent() public {
        // Prepare a large ETH transaction
        uint256 largeAmount = 2 ether; // Just over 1 ether threshold
        address recipient = makeAddr("largeTransactionRecipient");

        // Prepare transaction data
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", recipient, largeAmount);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            recipient,
            largeAmount,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Generate signatures
        (uint8 v1, bytes32 r1, bytes32 s1) = _sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = _sign(owner2PrivateKey, txHash);

        // Combine signatures
        bytes memory signatures = _combineSignatures(r1, s1, v1, r2, s2, v2);

        // Expect the LargeTransactionExecuted event
        vm.expectEmit(true, true, false, true);
        emit LargeTransactionExecuted(
            address(wallet),
            recipient,
            largeAmount,
            false, // Not an ERC20 transaction
            address(0) // No token address for ETH
        );

        // Execute the transaction
        wallet.executeTransactionWithChecks(
            recipient,
            largeAmount,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            signatures
        );
    }

    // Helper function to combine signatures in the correct order
    function _combineSignatures(bytes32 r1, bytes32 s1, uint8 v1, bytes32 r2, bytes32 s2, uint8 v2)
        internal
        view
        returns (bytes memory)
    {
        // Ensure signatures are sorted by address
        if (owner1 < owner2) {
            return abi.encodePacked(abi.encodePacked(r1, s1, v1), abi.encodePacked(r2, s2, v2));
        } else {
            return abi.encodePacked(abi.encodePacked(r2, s2, v2), abi.encodePacked(r1, s1, v1));
        }
    }

    // Getter Method Tests
    function testGetDailyLimit() public view {
        uint256 limit = wallet.getDailyLimit();
        assertEq(limit, type(uint256).max, "Daily limit should be maximum possible value");
    }

    function testGetSpentToday() public {
        // Deal funds to the wallet
        address walletAddress = address(wallet);
        vm.deal(walletAddress, 10 ether);

        // Create a transaction to spend
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", nonOwner, 6 ether);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            nonOwner,
            6 ether,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Generate signatures from owner1 and owner2
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures (ensure they're sorted by signer address)
        bytes memory signatures =
            owner1 < owner2 ? abi.encodePacked(r1, s1, v1, r2, s2, v2) : abi.encodePacked(r2, s2, v2, r1, s1, v1);

        // Execute transaction
        vm.startPrank(owner1);
        wallet.executeTransactionWithChecks(
            nonOwner, 6 ether, transferData, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)), signatures
        );
        vm.stopPrank();

        // Check spent today
        uint256 spentToday = wallet.getSpentToday();
        assertEq(spentToday, 6 ether, "Spent amount should match transaction");
    }

    function testDailyLimitReset() public {
        // Deal funds to the wallet
        address walletAddress = address(wallet);
        vm.deal(walletAddress, 10 ether);

        // Create a transaction to spend
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", nonOwner, 6 ether);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            nonOwner,
            6 ether,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Generate signatures from owner1 and owner2
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures (ensure they're sorted by signer address)
        bytes memory signatures =
            owner1 < owner2 ? abi.encodePacked(r1, s1, v1, r2, s2, v2) : abi.encodePacked(r2, s2, v2, r1, s1, v1);

        // Execute transaction
        vm.startPrank(owner1);
        wallet.executeTransactionWithChecks(
            nonOwner, 6 ether, transferData, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)), signatures
        );
        vm.stopPrank();

        // Advance time by 24 hours
        vm.warp(block.timestamp + 1 days);

        // Second transaction should start from 0 spent today
        uint256 spentToday = wallet.getSpentToday();
        assertEq(spentToday, 0, "Spent amount should reset after 24 hours");
    }

    function testGetTimelockDuration() public view {
        uint256 timelockDuration = wallet.getTimelockDuration();
        assertEq(timelockDuration, 0 days, "Timelock duration should match initialization");
    }

    // Owner Inquiry and Management Tests
    function testGetOwners() public view {
        address[] memory owners = wallet.getOwners();
        assertEq(owners.length, 3, "Should have 3 owners");
        assertTrue(owners[0] == owner1 || owners[0] == owner2 || owners[0] == owner3);
    }

    function testLargeTokenTransferWithinLimit() public {
        // Deploy and mint test token
        MockERC20 testToken = new MockERC20();
        uint256 largeTransferAmount = 500 * 10 ** 18; // Large but within daily limit
        testToken.mint(address(wallet), largeTransferAmount);

        // Prepare transfer data
        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", owner1, largeTransferAmount);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            address(testToken),
            0,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Sign with two owners
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures
        bytes memory signatures = _combineSignatures(r1, s1, v1, r2, s2, v2);

        // Execute transaction
        bool success = wallet.executeTransactionWithChecks(
            address(testToken),
            0,
            transferData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            signatures
        );

        assertTrue(success, "Large token transfer should succeed");
        assertEq(testToken.balanceOf(owner1), largeTransferAmount, "Token transfer amount incorrect");
    }

    function testAdjustThresholdToMaxOwnerCount() public {
        // Current setup is 2-of-3
        vm.startPrank(address(wallet));

        // Adjust threshold to match current owner count
        wallet.adjustThreshold(3);

        assertEq(wallet.getThreshold(), 3, "Threshold should match owner count");

        vm.stopPrank();
    }

    function test_RevertWhen_AdjustThresholdBeyondOwnerCount() public {
        vm.startPrank(address(wallet));

        // This should revert
        vm.expectRevert(
            abi.encodeWithSelector(
                MultiSigWallet.MultiSigWallet__ThresholdTooHigh.selector,
                4, // attempted threshold
                3 // owner count
            )
        );
        wallet.adjustThreshold(4);

        vm.stopPrank();
    }

    function testAddOwnerWithThreshold() public {
        vm.startPrank(address(wallet));

        address newOwner = address(0x1234);

        // Add new owner while maintaining current threshold
        wallet.addOwnerWithThreshold(newOwner, 2);

        // Verify new owner added
        assertTrue(wallet.isOwner(newOwner), "New owner should be added");
        assertEq(wallet.getOwners().length, 4, "Owner count should increase");
        assertEq(wallet.getThreshold(), 2, "Threshold should remain the same");

        vm.stopPrank();
    }

    function testAddOwnerDuplicateAddressFails() public {
        vm.startPrank(address(wallet));

        vm.expectRevert(); // Generic revert from Safe contract
        wallet.addOwnerWithThreshold(owner1, 2);

        vm.stopPrank();
    }

    function testRecoverTokensToOwner() public {
        // Deploy test token
        MockERC20 testToken = new MockERC20();
        uint256 recoveryAmount = 100 * 10 ** 18;
        testToken.mint(address(wallet), recoveryAmount);

        // Prepare recovery transaction
        bytes memory recoverData = abi.encodeWithSignature("transfer(address,uint256)", owner1, recoveryAmount);

        // Generate transaction hash
        bytes32 txHash = wallet.getTransactionHash(
            address(testToken),
            0,
            recoverData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            wallet.nonce()
        );

        // Sign with two owners
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(owner1PrivateKey, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(owner2PrivateKey, txHash);

        // Combine signatures
        bytes memory signatures = _combineSignatures(r1, s1, v1, r2, s2, v2);

        // Execute recovery transaction
        bool success = wallet.executeTransactionWithChecks(
            address(testToken),
            0,
            recoverData,
            Enum.Operation.Call,
            0,
            0,
            0,
            address(0),
            payable(address(0)),
            signatures
        );

        assertTrue(success, "Token recovery should succeed");
        assertEq(testToken.balanceOf(owner1), recoveryAmount, "Recovered amount incorrect");
    }
}
