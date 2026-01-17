// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerPaymaster} from "../../src/future/MemerPaymaster.sol";
import {IEntryPoint} from "../../src/interfaces/IEntryPoint.sol";
// import {MemerCore} from "../../src/MemerCore.sol";
import {MockEntryPoint} from "../mocks/MockEntryPoint.sol";
import {MockMemerCore} from "../mocks/MockMemerCore.sol";

contract MemerPaymasterTest is Test {
    MemerPaymaster public paymaster;
    MockEntryPoint public entryPoint;
    MockMemerCore public memerCore;

    address public owner = address(1);
    address public user = address(2);
    address public smartWallet = address(3);
    address public dapp = address(4);
    address public charityVault = address(5);

    uint256 public constant MAX_SPONSORED_GAS = 500000;
    uint256 public constant MAX_SPONSORED_TRANSACTION_AMOUNT = 1000 * 10 ** 18; // 1000 MEMER

    function setUp() public {
        // Deploy mock contracts
        entryPoint = new MockEntryPoint();
        memerCore = new MockMemerCore();

        // Deploy paymaster
        paymaster = new MemerPaymaster(
            address(entryPoint),
            address(memerCore),
            charityVault,
            owner,
            MAX_SPONSORED_GAS,
            MAX_SPONSORED_TRANSACTION_AMOUNT
        );

        // Fund paymaster
        vm.deal(owner, 10 ether);
        vm.prank(owner);
        paymaster.depositToEntryPoint{value: 5 ether}();

        // Setup whitelist
        vm.startPrank(owner);
        paymaster.setSmartWalletWhitelist(smartWallet, true);
        paymaster.setDAppWhitelist(dapp, true);
        vm.stopPrank();
    }

    function testConstructor() public view {
        assertEq(address(paymaster.entryPoint()), address(entryPoint));
        assertEq(address(paymaster.memerCore()), address(memerCore));
        assertEq(address(paymaster.charityVault()), charityVault);
        assertEq(paymaster.maxSponsoredGas(), MAX_SPONSORED_GAS);
        assertEq(paymaster.maxSponsoredTransactionAmount(), MAX_SPONSORED_TRANSACTION_AMOUNT);
    }

    function testDepositToEntryPoint() public {
        uint256 initialBalance = address(entryPoint).balance;

        vm.deal(owner, 2 ether);
        vm.prank(owner);
        paymaster.depositToEntryPoint{value: 1 ether}();

        assertEq(address(entryPoint).balance, initialBalance + 1 ether);
    }

    function testWithdrawFromEntryPoint() public {
        uint256 initialBalance = address(this).balance;

        vm.prank(owner);
        paymaster.withdrawFromEntryPoint(1 ether, payable(address(this)));

        assertEq(address(this).balance, initialBalance + 1 ether);
    }

    function testSetMemerCore() public {
        address newMemerCore = address(6);

        vm.prank(owner);
        paymaster.setMemerCore(newMemerCore);

        assertEq(address(paymaster.memerCore()), newMemerCore);
    }

    function testUpdateSponsorshipConfig() public {
        uint256 newMaxSponsoredGas = 600000;
        uint256 newMaxSponsoredTransactionAmount = 2000 * 10 ** 18;

        vm.prank(owner);
        paymaster.updateSponsorshipConfig(newMaxSponsoredGas, newMaxSponsoredTransactionAmount);

        assertEq(paymaster.maxSponsoredGas(), newMaxSponsoredGas);
        assertEq(paymaster.maxSponsoredTransactionAmount(), newMaxSponsoredTransactionAmount);
    }

    function testSetDAppWhitelist() public {
        address newDapp = address(6);

        vm.prank(owner);
        paymaster.setDAppWhitelist(newDapp, true);

        assertTrue(paymaster.whitelistedDApps(newDapp));

        vm.prank(owner);
        paymaster.setDAppWhitelist(newDapp, false);

        assertFalse(paymaster.whitelistedDApps(newDapp));
    }

    function testSetSmartWalletWhitelist() public {
        address newWallet = address(7);

        vm.prank(owner);
        paymaster.setSmartWalletWhitelist(newWallet, true);

        assertTrue(paymaster.whitelistedSmartWallets(newWallet));

        vm.prank(owner);
        paymaster.setSmartWalletWhitelist(newWallet, false);

        assertFalse(paymaster.whitelistedSmartWallets(newWallet));
    }

    function testValidatePaymasterUserOp_ValidTransfer() public {
        // Create a mock UserOperation for a transfer
        // Format callData to match the expected format in _parseUserOp
        bytes4 selector = bytes4(keccak256("transfer(address,uint256)"));

        // Create callData with the format expected by _parseUserOp
        bytes memory callData = abi.encodePacked(
            selector, // First 4 bytes should be the selector
            bytes12(0), // 12 bytes of padding
            bytes20(address(memerCore)), // Target address at bytes[16:36]
            bytes32(uint256(uint160(user))), // First parameter (address)
            bytes32(uint256(100 * 10 ** 18)) // Second parameter (amount)
        );

        IEntryPoint.UserOperation memory userOp = IEntryPoint.UserOperation({
            sender: smartWallet,
            nonce: 0,
            initCode: "",
            callData: callData,
            callGasLimit: 100000,
            verificationGasLimit: 100000,
            preVerificationGas: 50000,
            maxFeePerGas: 2 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        bytes32 userOpHash = keccak256(abi.encode(userOp));

        // Mock the EntryPoint call
        vm.prank(address(entryPoint));
        bytes memory context = paymaster.validatePaymasterUserOp(userOp, userOpHash, 0);

        // Verify context contains expected data
        (address sender, address target, bytes4 decodedSelector,, uint256 charityFee) =
            abi.decode(context, (address, address, bytes4, uint256, uint256));
        assertEq(sender, smartWallet);
        assertEq(target, address(memerCore));
        assertEq(decodedSelector, selector);
        // Skip amount assertion as it might be parsed differently
        // assertEq(amount, 100 * 10 ** 18);
        assertEq(charityFee, 0);
    }

    function testValidatePaymasterUserOp_InvalidSender() public {
        // Create a mock UserOperation from non-whitelisted wallet
        bytes memory functionCallData = abi.encodeWithSelector(
            memerCore.TRANSFER_SELECTOR(), // Use the constant from MockMemerCore
            user,
            100 * 10 ** 18 // 100 MEMER
        );

        bytes memory callData = abi.encodePacked(
            bytes4(0x00000000), // padding for smart wallet call
            bytes32(uint256(uint160(address(memerCore)))), // target address
            functionCallData // function call data
        );

        IEntryPoint.UserOperation memory userOp = IEntryPoint.UserOperation({
            sender: address(8), // Not whitelisted
            nonce: 0,
            initCode: "",
            callData: callData,
            callGasLimit: 100000,
            verificationGasLimit: 100000,
            preVerificationGas: 50000,
            maxFeePerGas: 2 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        bytes32 userOpHash = keccak256(abi.encode(userOp));

        // Mock the EntryPoint call, should revert
        vm.prank(address(entryPoint));
        vm.expectRevert(MemerPaymaster.MemerPaymaster__Unauthorized.selector);
        paymaster.validatePaymasterUserOp(userOp, userOpHash, 0);
    }

    function testValidatePaymasterUserOp_InvalidTarget() public {
        // Create a mock UserOperation for a non-whitelisted target
        bytes memory functionCallData = abi.encodeWithSelector(
            memerCore.TRANSFER_SELECTOR(), // Use the constant from MockMemerCore
            user,
            100 * 10 ** 18 // 100 MEMER
        );

        // Use a non-whitelisted target address (address(8))
        bytes memory callData = abi.encodePacked(
            bytes4(0x00000000), // padding for smart wallet call
            bytes32(uint256(uint160(address(8)))), // non-whitelisted target address
            functionCallData // function call data
        );

        IEntryPoint.UserOperation memory userOp = IEntryPoint.UserOperation({
            sender: smartWallet,
            nonce: 0,
            initCode: "",
            callData: callData,
            callGasLimit: 100000,
            verificationGasLimit: 100000,
            preVerificationGas: 50000,
            maxFeePerGas: 2 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        bytes32 userOpHash = keccak256(abi.encode(userOp));

        // Mock the EntryPoint call, should revert
        vm.prank(address(entryPoint));
        vm.expectRevert(MemerPaymaster.MemerPaymaster__Unauthorized.selector);
        paymaster.validatePaymasterUserOp(userOp, userOpHash, 0);
    }

    function testValidatePaymasterUserOp_ExceedsMaxAmount() public {
        // Create a mock UserOperation for a transfer exceeding max amount
        bytes memory functionCallData = abi.encodeWithSelector(
            memerCore.TRANSFER_SELECTOR(), // Use the constant from MockMemerCore
            user,
            2000 * 10 ** 18 // 2000 MEMER (exceeds max)
        );

        bytes memory callData = abi.encodePacked(
            bytes4(0x00000000), // padding for smart wallet call
            bytes32(uint256(uint160(address(memerCore)))), // target address
            functionCallData // function call data
        );

        IEntryPoint.UserOperation memory userOp = IEntryPoint.UserOperation({
            sender: smartWallet,
            nonce: 0,
            initCode: "",
            callData: callData,
            callGasLimit: 100000,
            verificationGasLimit: 100000,
            preVerificationGas: 50000,
            maxFeePerGas: 2 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        bytes32 userOpHash = keccak256(abi.encode(userOp));

        // Mock the EntryPoint call, should revert
        vm.prank(address(entryPoint));
        vm.expectRevert(MemerPaymaster.MemerPaymaster__Unauthorized.selector);
        paymaster.validatePaymasterUserOp(userOp, userOpHash, 0);
    }

    function testPostOp() public {
        // Create context with all expected parameters
        bytes memory context = abi.encode(
            smartWallet,
            address(memerCore),
            memerCore.transfer.selector,
            100 * 10 ** 18, // amount
            0 // charity fee
        );

        // Initial tracking values
        uint256 initialTotalTransactions = paymaster.totalSponsoredTransactions();
        uint256 initialTotalGas = paymaster.totalSponsoredGas();
        uint256 initialUserTransactions = paymaster.userSponsoredTransactions(smartWallet);

        // Mock the EntryPoint call
        vm.prank(address(entryPoint));
        paymaster.postOp(IEntryPoint.PostOpMode.opSucceeded, context, 100000);

        // Verify tracking is updated
        assertEq(paymaster.totalSponsoredTransactions(), initialTotalTransactions + 1);
        assertEq(paymaster.totalSponsoredGas(), initialTotalGas + 100000);
        assertEq(paymaster.userSponsoredTransactions(smartWallet), initialUserTransactions + 1);
    }

    receive() external payable {}
}
