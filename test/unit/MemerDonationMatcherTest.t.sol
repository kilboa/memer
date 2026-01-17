// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerDonationMatcher} from "../../src/MemerDonationMatcher.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerCharityVault} from "../../src/MemerCharityVault.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {Enum} from "@safe-contracts/contracts/libraries/Enum.sol";
// import {console} from "forge-std/console.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";

contract MemerDonationMatcherTest is Test {
    // Contract Instances
    MemerDonationMatcher public donationMatcherImpl;
    MemerDonationMatcher public donationMatcher;
    MemerCore public memerToken;
    MemerController public memerController;
    MemerFeatures public memerFeatures;
    MemerCharityVault public charityVault;
    MultiSigWallet public charityMultiSig;
    TransparentUpgradeableProxy public donationMatcherProxy;
    TransparentUpgradeableProxy public featuresProxy;
    TransparentUpgradeableProxy public controllerProxy;

    // Test addresses
    address public owner;
    address public user1;
    address public user2;
    address public charity1;
    address public proxyAdmin;
    address public multiSigOwner1;
    address public multiSigOwner2;

    // Constants for testing
    uint256 public constant INITIAL_MATCHING_CAP = 10_000 * 1e18;
    uint256 public constant RESET_PERIOD = 7 days;

    // Events to test
    event DonationReceived(address indexed donor, uint256 donationAmount, uint256 matchedAmount, uint256 timestamp);
    event DonationForwarded(uint256 amount, uint256 matchedAmount, uint256 timestamp);
    event MatchingConfigUpdated(uint256 newCap, uint256 newResetPeriod, address newTreasuryWallet, bool autoForward);
    event MatchingCapReset(uint256 newTotalMatched, uint256 timestamp);
    event DonationProcessed(
        address indexed donor, uint256 originalAmount, uint256 matchedAmount, uint256 totalForwarded, uint256 timestamp
    );
    event DonationMatched(address indexed donor, uint256 donationAmount, uint256 matchedAmount);
    event MatchingFundsTransferred(address indexed charityVault, uint256 amount);

    // Setup function runs before each test
    function setUp() public {
        // Create test addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        charity1 = makeAddr("charity1");
        proxyAdmin = makeAddr("proxyAdmin");
        multiSigOwner1 = makeAddr("multiSigOwner1");
        multiSigOwner2 = makeAddr("multiSigOwner2");

        vm.startPrank(owner);

        // Deploy token
        memerToken = new MemerCore(owner);

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerToken), owner);

        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), proxyAdmin, featuresInitData);

        // Cast features proxy to features
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy controller implementation
        MemerController controllerImpl = new MemerController();

        // Setup controller proxy with initialization
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerToken), address(memerFeatures), owner
        );

        controllerProxy = new TransparentUpgradeableProxy(address(controllerImpl), proxyAdmin, controllerInitData);

        // Cast controller proxy to controller
        memerController = MemerController(payable(address(controllerProxy)));

        // Set controller on token
        memerToken.setController(address(memerController));

        // Enable trading
        memerFeatures.enableTrading();

        // Whitelist owner for large token transfers during setup
        memerFeatures.updateWhitelist(owner, true);

        // Override transfer limits for testing
        uint256 totalSupply = memerToken.totalSupply();
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: totalSupply, // Allow full supply transfers for testing
            maxWalletAmount: totalSupply, // Allow full supply wallet amounts for testing
            maxTransferAmountInitial: totalSupply,
            maxTransferAmountFinal: totalSupply,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });
        memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Deploy charity vault
        charityVault = new MemerCharityVault(
            address(memerToken),
            owner,
            owner, // donation manager
            owner // charity approver
        );

        // Create addresses from private keys that we'll use for signing
        uint256 privateKey1 = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        uint256 privateKey2 = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
        address owner1 = vm.addr(privateKey1);
        address owner2 = vm.addr(privateKey2);

        // Deploy real MultiSigWallet
        address[] memory owners = new address[](2);
        owners[0] = owner1;
        owners[1] = owner2;
        charityMultiSig = new MultiSigWallet();

        // Initialize the MultiSigWallet
        charityMultiSig.initialize(owners, 2, type(uint256).max, 0);

        // Enable charity system
        memerFeatures.toggleCharity(true);
        memerFeatures.setCharityVault(address(charityVault));
        memerFeatures.setCharityFee(500); // 5%

        // Deploy donation matcher implementation
        donationMatcherImpl = new MemerDonationMatcher();

        // Setup donation matcher proxy with initialization
        bytes memory donationMatcherInitData = abi.encodeWithSelector(
            MemerDonationMatcher.initialize.selector,
            address(memerToken),
            address(memerFeatures),
            address(charityVault),
            address(charityMultiSig),
            INITIAL_MATCHING_CAP,
            RESET_PERIOD
        );

        donationMatcherProxy =
            new TransparentUpgradeableProxy(address(donationMatcherImpl), proxyAdmin, donationMatcherInitData);

        // Cast donation matcher proxy to donation matcher
        donationMatcher = MemerDonationMatcher(payable(address(donationMatcherProxy)));

        // Transfer tokens to test users and charity multi-sig
        require(memerToken.transfer(user1, 100_000 * 1e18), "Transfer to user1 failed");
        require(memerToken.transfer(user2, 100_000 * 1e18), "Transfer to user2 failed");
        require(memerToken.transfer(address(charityMultiSig), 500_000_000 * 1e18), "Transfer to charityMultiSig failed"); // Use half of the initial supply

        vm.stopPrank();

        // Approve token transfers from MultiSigWallet to charityVault
        vm.startPrank(multiSigOwner1);

        // Approve charityVault to spend tokens from the MultiSigWallet
        bytes memory approveData =
            abi.encodeWithSelector(IERC20.approve.selector, address(charityVault), type(uint256).max);
        _executeMultiSigTransaction(address(memerToken), 0, approveData);

        // Also approve the donation matcher to spend tokens from the MultiSigWallet
        bytes memory approveDonationMatcherData =
            abi.encodeWithSelector(IERC20.approve.selector, address(donationMatcherProxy), type(uint256).max);
        _executeMultiSigTransaction(address(memerToken), 0, approveDonationMatcherData);
        vm.stopPrank();
    }

    /* Basic Donation Matcher Functionality Tests */

    function test_InitialSetup() public view {
        MemerDonationMatcher.MatchingConfig memory config = donationMatcher.getMatchingConfig();
        assertEq(config.matchingCap, INITIAL_MATCHING_CAP, "Matching cap mismatch");
        assertEq(config.resetPeriod, RESET_PERIOD, "Reset period mismatch");
        assertEq(config.matchPercentage, 100, "Match percentage mismatch");
        assertTrue(config.autoForwardToVault, "Auto forward should be enabled");
        assertEq(donationMatcher.getCharityMultiSigWallet(), address(charityMultiSig), "Charity multi-sig mismatch");
    }

    function test_PauseAndUnpause() public {
        // Initially not paused
        assertFalse(donationMatcher.paused(), "Donation matcher should not be paused initially");

        // Pause the donation matcher
        vm.prank(owner);
        donationMatcher.pause();

        // Check paused status
        assertTrue(donationMatcher.paused(), "Donation matcher should be paused");

        // Unpause the donation matcher
        vm.prank(owner);
        donationMatcher.unpause();

        // Check unpaused status
        assertFalse(donationMatcher.paused(), "Donation matcher should be unpaused");
    }

    function test_RevertWhen_NonOwnerPauses() public {
        vm.prank(user1);
        vm.expectRevert();
        donationMatcher.pause();
    }

    /* Donation Tests */

    function test_Donate() public {
        uint256 donationAmount = 1000 * 1e18;
        uint256 expectedMatchAmount = 1000 * 1e18; // 100% match

        // Approve tokens for donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // Expect DonationProcessed event
        vm.expectEmit(true, true, true, true);
        emit DonationProcessed(
            user1, donationAmount, expectedMatchAmount, donationAmount + expectedMatchAmount, block.timestamp
        );

        // Donate
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify donation was processed
        assertEq(donationMatcher.getUserDonations(user1), donationAmount, "User donation amount mismatch");
        assertEq(
            donationMatcher.getTotalDonationsForwarded(),
            donationAmount + expectedMatchAmount,
            "Total donations forwarded mismatch"
        );
    }

    function test_RevertWhen_ZeroDonationAmount() public {
        vm.prank(user1);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__InvalidDonationAmount.selector);
        donationMatcher.donate(0);
    }

    function test_RevertWhen_CharitySystemInactive() public {
        // Disable charity system
        vm.prank(owner);
        memerFeatures.toggleCharity(false);

        // Try to donate
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), 1000 * 1e18);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__CharitySystemInactive.selector);
        donationMatcher.donate(1000 * 1e18);
        vm.stopPrank();
    }

    function test_RevertWhen_CharityVaultPaused() public {
        // Pause charity vault
        vm.prank(owner);
        charityVault.pause();

        // Try to donate
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), 1000 * 1e18);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__CharityVaultPaused.selector);
        donationMatcher.donate(1000 * 1e18);
        vm.stopPrank();
    }

    function test_RevertWhen_TransferFailed() public {
        uint256 donationAmount = 1000 * 1e18;

        // Approve tokens for donation, but with insufficient balance
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);
        require(memerToken.transfer(user2, memerToken.balanceOf(user1) - 100 * 1e18), "Transfer to user2 failed"); // Leave only 100 tokens

        // Try to donate more than available
        // Update the expected error to match what actually happens
        // The MemerCore contract will revert with InsufficientBalance before the MemerDonationMatcher can revert
        vm.expectRevert(
            abi.encodeWithSelector(MemerCore.MemerCore__InsufficientBalance.selector, user1, donationAmount, 100 * 1e18)
        );
        donationMatcher.donate(donationAmount);
        vm.stopPrank();
    }

    // Helper function to execute a transaction through the multisig wallet
    function _executeMultiSigTransaction(address target, uint256 value, bytes memory data) private {
        // Create a transaction hash that we'll sign
        bytes32 txHash = charityMultiSig.getTransactionHash(
            target, value, data, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)), charityMultiSig.nonce()
        );

        // Private keys for signing
        uint256 privateKey1 = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        uint256 privateKey2 = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;

        // Generate signatures
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(privateKey1, txHash);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(privateKey2, txHash);

        // Combine signatures (sorted by owner address)
        bytes memory signatures = abi.encodePacked(r2, s2, v2, r1, s1, v1);

        // Execute the transaction
        charityMultiSig.execTransaction(
            target, value, data, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)), signatures
        );
    }

    function test_RevertWhen_MatchingFailed() public {
        uint256 donationAmount = 1000 * 1e18;

        // Empty the MultiSigWallet almost completely to make matching transfers fail
        vm.startPrank(multiSigOwner1);

        // Calculate how much to transfer out, leaving just 1 wei
        uint256 balance = memerToken.balanceOf(address(charityMultiSig));
        uint256 transferAmount = balance - 1; // Leave only 1 wei

        // Create transfer data
        bytes memory transferData = abi.encodeWithSelector(IERC20.transfer.selector, user2, transferAmount);

        // Execute the transfer through multisig
        _executeMultiSigTransaction(address(memerToken), 0, transferData);

        vm.stopPrank();

        // Try to donate
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // SECURITY FIX: Our improved validation now catches insufficient matching funds before transferFrom
        // This provides more specific error handling than the generic MemerCore__InsufficientBalance
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__InsufficientMatchingFunds.selector);
        donationMatcher.donate(donationAmount);
        vm.stopPrank();
    }

    /* Matching Configuration Tests */

    function test_UpdateMatchingConfig() public {
        uint256 newCap = 20_000 * 1e18;
        uint256 newResetPeriod = 14 days;
        address newCharityMultiSig = makeAddr("newCharityMultiSig");
        bool newAutoForward = false;

        vm.prank(owner);

        // Expect MatchingConfigUpdated event
        vm.expectEmit(true, true, true, true);
        emit MatchingConfigUpdated(newCap, newResetPeriod, newCharityMultiSig, newAutoForward);

        // Update matching config
        donationMatcher.updateMatchingConfig(newCap, newResetPeriod, newCharityMultiSig, newAutoForward);

        // Verify config was updated
        MemerDonationMatcher.MatchingConfig memory config = donationMatcher.getMatchingConfig();
        assertEq(config.matchingCap, newCap, "Matching cap not updated");
        assertEq(config.resetPeriod, newResetPeriod, "Reset period not updated");
        assertEq(config.autoForwardToVault, newAutoForward, "Auto forward not updated");
        assertEq(donationMatcher.getCharityMultiSigWallet(), newCharityMultiSig, "Charity multi-sig not updated");
    }

    function test_RevertWhen_InvalidMatchingCap() public {
        vm.prank(owner);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__InvalidMatchingCap.selector);
        donationMatcher.updateMatchingConfig(0, RESET_PERIOD, address(charityMultiSig), true);
    }

    function test_RevertWhen_InvalidResetPeriod() public {
        vm.prank(owner);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__InvalidResetPeriod.selector);
        donationMatcher.updateMatchingConfig(INITIAL_MATCHING_CAP, 0, address(charityMultiSig), true);
    }

    function test_RevertWhen_InvalidCharityMultiSigWallet() public {
        vm.prank(owner);
        vm.expectRevert(MemerDonationMatcher.MemerDonationMatcher__InvalidCharityMultiSigWallet.selector);
        donationMatcher.updateMatchingConfig(INITIAL_MATCHING_CAP, RESET_PERIOD, address(0), true);
    }

    /* Matching Cap Reset Tests */

    function test_ResetMatchingCapIfNeeded() public {
        uint256 donationAmount = 1000 * 1e18;

        // Make a donation to increase total matched
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify total matched increased
        MemerDonationMatcher.MatchingConfig memory configBefore = donationMatcher.getMatchingConfig();
        assertEq(configBefore.totalMatched, donationAmount, "Total matched should be equal to donation amount");

        // Warp time to after reset period
        vm.warp(block.timestamp + RESET_PERIOD + 1);

        // Expect MatchingCapReset event
        vm.expectEmit(true, true, true, true);
        emit MatchingCapReset(0, block.timestamp);

        // Reset matching cap
        donationMatcher.resetMatchingCapIfNeeded();

        // Verify total matched was reset
        MemerDonationMatcher.MatchingConfig memory configAfter = donationMatcher.getMatchingConfig();
        assertEq(configAfter.totalMatched, 0, "Total matched should be reset to zero");
        assertEq(configAfter.lastResetTime, block.timestamp, "Last reset time should be updated");
    }

    function test_NoResetBeforePeriod() public {
        uint256 donationAmount = 1000 * 1e18;

        // Make a donation to increase total matched
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify total matched increased
        MemerDonationMatcher.MatchingConfig memory configBefore = donationMatcher.getMatchingConfig();
        assertEq(configBefore.totalMatched, donationAmount, "Total matched should be equal to donation amount");

        // Warp time, but not enough to trigger reset
        vm.warp(block.timestamp + RESET_PERIOD - 1 hours);

        // Reset matching cap (should not reset)
        donationMatcher.resetMatchingCapIfNeeded();

        // Verify total matched was not reset
        MemerDonationMatcher.MatchingConfig memory configAfter = donationMatcher.getMatchingConfig();
        assertEq(configAfter.totalMatched, donationAmount, "Total matched should not be reset");
        assertEq(configAfter.lastResetTime, configBefore.lastResetTime, "Last reset time should not change");
    }

    /* Auto-Forward Tests */

    function test_AutoForwardEnabled() public {
        uint256 donationAmount = 1000 * 1e18;

        // Approve tokens for donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // Donate with auto-forward enabled
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify pending donations is zero (all forwarded)
        assertEq(donationMatcher.getPendingDonations(), 0, "Pending donations should be zero with auto-forward");
        assertEq(donationMatcher.getTotalDonationsForwarded(), donationAmount * 2, "Total donations forwarded mismatch");
    }

    function test_AutoForwardDisabled() public {
        uint256 donationAmount = 1000 * 1e18;

        // Disable auto-forward
        vm.prank(owner);
        donationMatcher.updateMatchingConfig(
            INITIAL_MATCHING_CAP,
            RESET_PERIOD,
            address(charityMultiSig),
            false // disable auto-forward
        );

        // Approve tokens for donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // Donate with auto-forward disabled
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify pending donations is not zero (not forwarded)
        assertEq(
            donationMatcher.getPendingDonations(),
            donationAmount * 2,
            "Pending donations should not be zero with auto-forward disabled"
        );
        assertEq(donationMatcher.getTotalDonationsForwarded(), 0, "Total donations forwarded should be zero");
    }

    function test_ForwardPendingDonations() public {
        uint256 donationAmount = 1000 * 1e18;

        // Disable auto-forward
        vm.prank(owner);
        donationMatcher.updateMatchingConfig(
            INITIAL_MATCHING_CAP,
            RESET_PERIOD,
            address(charityMultiSig),
            false // disable auto-forward
        );

        // Approve tokens for donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // Donate with auto-forward disabled
        donationMatcher.donate(donationAmount);

        // Verify pending donations is not zero (not forwarded)
        assertEq(
            donationMatcher.getPendingDonations(),
            donationAmount * 2,
            "Pending donations should not be zero with auto-forward disabled"
        );

        // Forward pending donations
        donationMatcher.forwardPendingDonations();
        vm.stopPrank();

        // Verify pending donations is now zero (manually forwarded)
        assertEq(donationMatcher.getPendingDonations(), 0, "Pending donations should be zero after manual forward");
        assertEq(donationMatcher.getTotalDonationsForwarded(), donationAmount * 2, "Total donations forwarded mismatch");
    }

    /* Matching Cap Tests */

    function test_MatchingCapLimit() public {
        uint256 smallCap = 500 * 1e18;
        uint256 donationAmount = 1000 * 1e18;

        // Set a small matching cap
        vm.prank(owner);
        donationMatcher.updateMatchingConfig(smallCap, RESET_PERIOD, address(charityMultiSig), true);

        // Approve tokens for donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);

        // Donate with a small matching cap
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify matching was limited by cap
        assertEq(
            donationMatcher.getTotalDonationsForwarded(),
            donationAmount + smallCap,
            "Total donations forwarded mismatch"
        );
    }

    /* Getter Functions Tests */

    function test_GetUserDonations() public {
        uint256 donationAmount1 = 1000 * 1e18;
        uint256 donationAmount2 = 2000 * 1e18;

        // Make donations from different users
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount1);
        donationMatcher.donate(donationAmount1);
        vm.stopPrank();

        vm.startPrank(user2);
        memerToken.approve(address(donationMatcher), donationAmount2);
        donationMatcher.donate(donationAmount2);
        vm.stopPrank();

        // Verify user donations
        assertEq(donationMatcher.getUserDonations(user1), donationAmount1, "User1 donations mismatch");
        assertEq(donationMatcher.getUserDonations(user2), donationAmount2, "User2 donations mismatch");
    }

    function test_GetMatchingConfig() public view {
        MemerDonationMatcher.MatchingConfig memory config = donationMatcher.getMatchingConfig();
        assertEq(config.matchingCap, INITIAL_MATCHING_CAP, "Matching cap mismatch");
        assertEq(config.resetPeriod, RESET_PERIOD, "Reset period mismatch");
        assertEq(config.matchPercentage, 100, "Match percentage mismatch");
        assertTrue(config.autoForwardToVault, "Auto forward should be enabled");
    }

    function test_GetCharityMultiSigWallet() public view {
        assertEq(donationMatcher.getCharityMultiSigWallet(), address(charityMultiSig), "Charity multi-sig mismatch");
    }

    function test_GetTotalDonationsForwarded() public {
        uint256 donationAmount1 = 1000 * 1e18;
        uint256 donationAmount2 = 2000 * 1e18;

        // Make donations from different users
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount1);
        donationMatcher.donate(donationAmount1);
        vm.stopPrank();

        vm.startPrank(user2);
        memerToken.approve(address(donationMatcher), donationAmount2);
        donationMatcher.donate(donationAmount2);
        vm.stopPrank();

        // Verify total donations forwarded
        assertEq(
            donationMatcher.getTotalDonationsForwarded(),
            (donationAmount1 + donationAmount2) * 2, // Original + matched
            "Total donations forwarded mismatch"
        );
    }

    function test_GetPendingDonations() public {
        uint256 donationAmount = 1000 * 1e18;

        // Disable auto-forward
        vm.prank(owner);
        donationMatcher.updateMatchingConfig(
            INITIAL_MATCHING_CAP,
            RESET_PERIOD,
            address(charityMultiSig),
            false // disable auto-forward
        );

        // Make donation
        vm.startPrank(user1);
        memerToken.approve(address(donationMatcher), donationAmount);
        donationMatcher.donate(donationAmount);
        vm.stopPrank();

        // Verify pending donations
        assertEq(
            donationMatcher.getPendingDonations(),
            donationAmount * 2, // Original + matched
            "Pending donations mismatch"
        );
    }
}
