// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

// import {Enum} from "@safe-contracts/contracts/libraries/Enum.sol";
import {Test} from "forge-std/Test.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {console} from "forge-std/console.sol";

contract MultiSigInternalTest is Test {
    MultiSigFactory public factory;
    MultiSigWallet public wallet;

    uint256 internal owner1PrivateKey;
    uint256 internal owner2PrivateKey;
    uint256 internal owner3PrivateKey;

    MockERC20 public testToken;

    address public owner1;
    address public owner2;
    address public owner3;
    address public nonOwner;
    address public recipient;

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
        recipient = makeAddr("recipient");

        // Fund the test addresses
        vm.deal(owner1, 1000 ether);
        vm.deal(owner2, 1000 ether);
        vm.deal(owner3, 1000 ether);

        // Deploy test token
        testToken = new MockERC20();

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
            10 ether, // daily limit
            0 days // timelock duration
        );
        vm.stopPrank();

        vm.deal(walletAddress, 10 ether);

        wallet = MultiSigWallet(payable(walletAddress));
    }

    // 1. Custom Error Tests
    function test_RevertWhen_OnInsufficientGas() public {
        vm.expectRevert(MultiSigWallet.MultiSigWallet__GS010InsufficientGas.selector);

        // Use very low gas to force the revert
        vm.prank(address(wallet));
        (bool success,) = address(wallet).call{gas: 100000}(
            abi.encodeWithSignature("checkGasAvailability(uint256)", type(uint256).max)
        );

        require(!success, "Transaction should have failed");
    }

    // 2. ERC20 Payment Handling Test
    function testHandlePaymentWithERC20() public {
        // Mint tokens to wallet
        uint256 walletInitialBalance = 200 * 10 ** 18;

        // Mint tokens to wallet and set initial balance
        testToken.mint(address(wallet), walletInitialBalance);

        // Prepare payment parameters
        uint256 gasUsed = 21000;
        uint256 baseGas = 1000;
        uint256 gasPrice = 20 gwei;
        address gasToken = address(testToken);
        address payable refundReceiver = payable(recipient);

        // Calculate expected payment
        uint256 expectedPayment = (gasUsed + baseGas) * gasPrice;

        // Ensure the wallet has approval to spend tokens
        vm.prank(address(wallet));
        testToken.approve(address(wallet), expectedPayment);

        console.log("Wallet initial balance:", testToken.balanceOf(address(wallet)));
        console.log("Recipient initial balance:", testToken.balanceOf(recipient));
        console.log("Expected payment:", expectedPayment);

        // Use direct contract call with low-level method
        vm.prank(address(wallet));
        uint256 payment = wallet.handlePaymentWrapper(gasUsed, baseGas, gasPrice, gasToken, refundReceiver);

        console.log("Payment amount:", payment);
        console.log("Wallet balance after transfer:", testToken.balanceOf(address(wallet)));
        console.log("Recipient balance after transfer:", testToken.balanceOf(recipient));

        // Verify the call was successful
        assertTrue(payment > 0, "Payment handling failed");

        // Verify payment amount
        assertEq(payment, expectedPayment, "Payment amount incorrect");

        // Verify wallet balance reduction
        assertEq(
            testToken.balanceOf(address(wallet)),
            walletInitialBalance - expectedPayment,
            "Wallet token balance incorrect"
        );

        // Verify recipient balance
        assertEq(testToken.balanceOf(recipient), expectedPayment, "Recipient token balance incorrect");
    }

    // 4. Daily Spent Update Test
    function testUpdateDailySpent() public {
        // Initial setup
        uint256 initialAmount = 5 ether;

        // First transaction within same day
        vm.warp(block.timestamp);
        vm.prank(address(wallet));
        wallet.updateDailySpent(initialAmount);

        assertEq(wallet.getSpentToday(), initialAmount, "First daily spend incorrect");

        // Second transaction same day
        uint256 additionalAmount = 3 ether;
        vm.prank(address(wallet));
        wallet.updateDailySpent(additionalAmount);

        assertEq(wallet.getSpentToday(), initialAmount + additionalAmount, "Cumulative daily spend incorrect");

        // Move to next day
        vm.warp(block.timestamp + 1 days);
        vm.prank(address(wallet));
        wallet.updateDailySpent(additionalAmount);

        assertEq(wallet.getSpentToday(), additionalAmount, "Daily spend should reset on new day");
    }

    // 5. Daily Limit Validation Test
    function testValidateDailyLimit() public {
        // First verify the initial daily limit was set correctly
        uint256 dailyLimit = 10 ether;

        // Create a new wallet with this daily limit
        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;

        vm.prank(owner1);
        address walletAddress = factory.createWallet(
            owners,
            2,
            dailyLimit, // Set the daily limit here
            0 days
        );
        MultiSigWallet testWallet = MultiSigWallet(payable(walletAddress));

        // Test zero amount (always valid)
        assertTrue(testWallet.validateDailyLimit(0), "Zero amount should always be valid");

        // Test amount within limit
        assertTrue(testWallet.validateDailyLimit(5 ether), "Amount within limit should be valid");

        // Test amount exceeding limit
        assertFalse(testWallet.validateDailyLimit(11 ether), "Amount exceeding limit should be invalid");
    }
}
