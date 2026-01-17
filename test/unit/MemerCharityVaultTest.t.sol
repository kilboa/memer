// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerCharityVault} from "../../src/MemerCharityVault.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
// import {console} from "forge-std/console.sol";
// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
// import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";

contract MemerCharityVaultTest is Test {
    // Contract Instances
    MemerCharityVault public charityVault;
    MemerCore public memerToken;
    MemerController public memerController;
    MemerFeatures public memerFeatures;
    TransparentUpgradeableProxy public featuresProxy;
    TransparentUpgradeableProxy public controllerProxy;

    // Test addresses
    address public admin;
    address public donationManager;
    address public charityApprover;
    address public user1;
    address public user2;
    address public charity1;
    address public charity2;
    address public proxyAdmin;

    // Constants for testing
    bytes32 public constant DONATION_MANAGER_ROLE = keccak256("DONATION_MANAGER_ROLE");
    bytes32 public constant CHARITY_APPROVER_ROLE = keccak256("CHARITY_APPROVER_ROLE");

    // Events to test
    event DonationReceived(address indexed donor, address indexed charity, uint256 amount, bytes32 proofHash);
    event CharityAllocated(address indexed charity, uint256 allocatedAmount);
    event DonationProcessed(address indexed charity, uint256 amount, bytes32 proofHash);
    event CharityAllocationUpdated(address indexed charity, uint256 newAllocatedAmount);

    // Setup function runs before each test
    function setUp() public {
        // Create test addresses
        admin = makeAddr("admin");
        donationManager = makeAddr("donationManager");
        charityApprover = makeAddr("charityApprover");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        charity1 = makeAddr("charity1");
        charity2 = makeAddr("charity2");
        proxyAdmin = makeAddr("proxyAdmin");

        vm.startPrank(admin);

        // Deploy MemerCore token
        memerToken = new MemerCore(admin);

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerToken), admin);

        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), proxyAdmin, featuresInitData);

        // Cast features proxy to features
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy controller implementation
        MemerController controllerImpl = new MemerController();

        // Setup controller proxy with initialization
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerToken), address(memerFeatures), admin
        );

        controllerProxy = new TransparentUpgradeableProxy(address(controllerImpl), proxyAdmin, controllerInitData);

        // Cast controller proxy to controller
        memerController = MemerController(payable(address(controllerProxy)));

        // Set controller on token
        memerToken.setController(address(memerController));

        // Enable trading in the controller
        memerFeatures.enableTrading();

        // Whitelist admin for large token transfers during setup
        memerFeatures.updateWhitelist(admin, true);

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

        // Deploy MemerCharityVault
        charityVault = new MemerCharityVault(address(memerToken), admin, donationManager, charityApprover);

        // Transfer tokens to test users and vault
        assertTrue(memerToken.transfer(user1, 100_000 * 1e18), "Transfer to user1 failed");
        assertTrue(memerToken.transfer(user2, 100_000 * 1e18), "Transfer to user2 failed");
        assertTrue(memerToken.transfer(address(charityVault), 1_000_000 * 1e18), "Transfer to charity vault failed");

        vm.stopPrank();
    }

    /* Basic Vault Functionality Tests */

    function test_InitialSetup() public view {
        assertTrue(charityVault.hasRole(DONATION_MANAGER_ROLE, donationManager), "Donation manager role not set");
        assertTrue(charityVault.hasRole(CHARITY_APPROVER_ROLE, charityApprover), "Charity approver role not set");
        assertTrue(charityVault.hasRole(bytes32(0), admin), "Admin role not set");
    }

    function test_PauseAndUnpause() public {
        // Initially not paused
        assertFalse(charityVault.paused(), "Vault should not be paused initially");

        // Pause the vault
        vm.prank(admin);
        charityVault.pause();

        // Check paused status
        assertTrue(charityVault.paused(), "Vault should be paused");

        // Unpause the vault
        vm.prank(admin);
        charityVault.unpause();

        // Check unpaused status
        assertFalse(charityVault.paused(), "Vault should be unpaused");
    }

    function test_RevertWhen_NonAdminPauses() public {
        vm.prank(user1);
        vm.expectRevert();
        charityVault.pause();
    }

    /* Donation Management Tests */

    function test_ReceiveDonation() public {
        uint256 donationAmount = 1000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(donationManager);

        // Expect DonationReceived event
        vm.expectEmit(true, true, true, true);
        emit DonationReceived(user1, charity1, donationAmount, proofHash);

        // Receive donation
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        // Verify total donations received
        assertEq(charityVault.getTotalDonationsReceived(), donationAmount, "Total donations received mismatch");
    }

    function test_RevertWhen_NonManagerReceivesDonation() public {
        uint256 donationAmount = 1000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(user1);
        vm.expectRevert();
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);
    }

    function test_RevertWhen_ZeroDonationAmount() public {
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(donationManager);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__InvalidDonationAmount.selector);
        charityVault.receiveDonation(user1, charity1, 0, proofHash);
    }

    function test_RevertWhen_DuplicateDonation() public {
        uint256 donationAmount = 1000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.startPrank(donationManager);

        // First donation should succeed
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        // Same donation should fail
        vm.expectRevert(MemerCharityVault.MemerCharityVault__DuplicateDonation.selector);
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        vm.stopPrank();
    }

    /* Charity Allocation Tests */

    function test_AllocateCharityFunds() public {
        uint256 donationAmount = 10_000 * 1e18;
        uint256 allocationAmount = 5_000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        // First receive a donation to have funds in the vault
        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        vm.prank(charityApprover);

        // Expect CharityAllocated event
        vm.expectEmit(true, true, true, true);
        emit CharityAllocated(charity1, allocationAmount);

        // Allocate funds to charity
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        // Verify charity allocation
        MemerCharityVault.CharityAllocation memory allocation = charityVault.getCharityAllocation(charity1);
        assertEq(allocation.allocatedAmount, allocationAmount, "Allocated amount mismatch");
        assertTrue(allocation.isApproved, "Charity should be approved");
    }

    function test_RevertWhen_NonApproverAllocatesFunds() public {
        uint256 allocationAmount = 5_000 * 1e18;

        vm.prank(user1);
        vm.expectRevert();
        charityVault.allocateCharityFunds(charity1, allocationAmount);
    }

    function test_RevertWhen_ZeroAllocationAmount() public {
        vm.prank(charityApprover);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__InvalidDonationAmount.selector);
        charityVault.allocateCharityFunds(charity1, 0);
    }

    function test_RevertWhen_AllocationExceedsMaximum() public {
        uint256 donationAmount = 10_000 * 1e18;
        uint256 excessiveAllocation = 6_000 * 1e18; // 60% of total donations, exceeds MAX_CHARITY_ALLOCATION_PERCENTAGE (50%)
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        // First receive a donation to have funds in the vault
        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        vm.prank(charityApprover);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__AllocationExceedsMaximum.selector);
        charityVault.allocateCharityFunds(charity1, excessiveAllocation);
    }

    /* Donation Processing Tests */

    function test_ProcessDonation() public {
        // Create a large donation pool first to avoid allocation limits
        uint256 initialDonation = 100_000 * 1e18;
        bytes32 initialProofHash = keccak256(abi.encodePacked("initial_donation"));

        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, initialDonation, initialProofHash);

        // Now set up our test donation
        uint256 donationAmount = 5_000 * 1e18;
        uint256 allocationAmount = 5_000 * 1e18; // Exactly 5% of total donations (100k + 5k)
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(donationManager);
        // Receive donation with exact same parameters we'll use for processing
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        vm.prank(charityApprover);
        // Allocate funds to charity
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        // Initial charity balance
        uint256 initialCharityBalance = memerToken.balanceOf(charity1);

        vm.prank(donationManager);
        // Process donation with exact amount
        charityVault.processDonation(charity1, donationAmount, proofHash);

        // Verify charity received tokens
        uint256 finalCharityBalance = memerToken.balanceOf(charity1);
        assertEq(finalCharityBalance - initialCharityBalance, donationAmount, "Charity balance increase mismatch");

        // Verify total donations distributed
        assertEq(charityVault.getTotalDonationsDistributed(), donationAmount, "Total donations distributed mismatch");
    }

    function test_RevertWhen_NonManagerProcessesDonation() public {
        uint256 processAmount = 1_000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(user1);
        vm.expectRevert();
        charityVault.processDonation(charity1, processAmount, proofHash);
    }

    function test_RevertWhen_CharityNotApproved() public {
        uint256 donationAmount = 10_000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(donationManager);
        // Receive donation with exact amount
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        // Charity is not approved yet
        vm.prank(donationManager);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__CharityNotApproved.selector);
        charityVault.processDonation(charity1, donationAmount, proofHash);
    }

    function test_RevertWhen_InsufficientAllocation() public {
        uint256 donationAmount = 10_000 * 1e18;
        uint256 allocationAmount = 500 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        vm.prank(donationManager);
        // Receive donation with exact amount
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        vm.prank(charityApprover);
        // Allocate funds to charity (small amount)
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        vm.prank(donationManager);
        // Try to process more than allocated
        vm.expectRevert(MemerCharityVault.MemerCharityVault__InsufficientAllocation.selector);
        charityVault.processDonation(charity1, donationAmount, proofHash);
    }

    function test_RevertWhen_NoMatchingDonationRecord() public {
        uint256 donationAmount = 10_000 * 1e18;
        uint256 allocationAmount = 5_000 * 1e18;
        uint256 processAmount = 1_000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));
        bytes32 differentProofHash = keccak256(abi.encodePacked("nonexistent_donation_proof"));

        // First receive a donation to have funds in the vault
        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        // Allocate funds to charity
        vm.prank(charityApprover);
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        // Try to process with a different proof hash
        vm.prank(donationManager);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__NoMatchingDonationRecordFound.selector);
        charityVault.processDonation(charity1, processAmount, differentProofHash);
    }

    /* Donation Matcher Tests */

    function test_SetDonationMatcher() public {
        address donationMatcher = makeAddr("donationMatcher");

        vm.prank(admin);
        charityVault.setDonationMatcher(donationMatcher);

        assertEq(charityVault.getDonationMatcher(), donationMatcher, "Donation matcher mismatch");
    }

    function test_RevertWhen_NonAdminSetsDonationMatcher() public {
        address donationMatcher = makeAddr("donationMatcher");

        vm.prank(user1);
        vm.expectRevert();
        charityVault.setDonationMatcher(donationMatcher);
    }

    function test_RevertWhen_ZeroAddressDonationMatcher() public {
        vm.prank(admin);
        vm.expectRevert(MemerCharityVault.MemerCharityVault__InvalidCharityAddress.selector);
        charityVault.setDonationMatcher(address(0));
    }

    /* Getter Functions Tests */

    function test_GetTotalDonationsReceived() public {
        uint256 donationAmount1 = 1000 * 1e18;
        uint256 donationAmount2 = 2000 * 1e18;
        bytes32 proofHash1 = keccak256(abi.encodePacked("donation_proof_1"));
        bytes32 proofHash2 = keccak256(abi.encodePacked("donation_proof_2"));

        vm.startPrank(donationManager);

        // Receive donations
        charityVault.receiveDonation(user1, charity1, donationAmount1, proofHash1);
        charityVault.receiveDonation(user2, charity2, donationAmount2, proofHash2);

        vm.stopPrank();

        // Verify total donations received
        assertEq(
            charityVault.getTotalDonationsReceived(),
            donationAmount1 + donationAmount2,
            "Total donations received mismatch"
        );
    }

    function test_GetTotalDonationsDistributed() public {
        // Create a large donation pool first to avoid allocation limits
        uint256 initialDonation = 100_000 * 1e18;
        bytes32 initialProofHash = keccak256(abi.encodePacked("initial_donation"));

        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, initialDonation, initialProofHash);

        // Now set up our test donations
        uint256 donationAmount1 = 1_000 * 1e18;
        uint256 donationAmount2 = 2_000 * 1e18;
        uint256 allocationAmount = 20_000 * 1e18; // Large allocation to avoid limits
        bytes32 proofHash1 = keccak256(abi.encodePacked("donation_proof_1"));
        bytes32 proofHash2 = keccak256(abi.encodePacked("donation_proof_2"));

        vm.startPrank(donationManager);
        // Receive test donations
        charityVault.receiveDonation(user1, charity1, donationAmount1, proofHash1);
        charityVault.receiveDonation(user2, charity1, donationAmount2, proofHash2);
        vm.stopPrank();

        vm.prank(charityApprover);
        // Allocate funds to charity (large amount to avoid allocation issues)
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        vm.startPrank(donationManager);
        // Process donations
        charityVault.processDonation(charity1, donationAmount1, proofHash1);
        charityVault.processDonation(charity1, donationAmount2, proofHash2);
        vm.stopPrank();

        // Verify total donations distributed
        assertEq(
            charityVault.getTotalDonationsDistributed(),
            donationAmount1 + donationAmount2,
            "Total donations distributed mismatch"
        );
    }

    function test_IsCharityApproved() public {
        uint256 donationAmount = 10_000 * 1e18;
        uint256 allocationAmount = 5_000 * 1e18;
        bytes32 proofHash = keccak256(abi.encodePacked("donation_proof"));

        // First receive a donation to have funds in the vault
        vm.prank(donationManager);
        charityVault.receiveDonation(user1, charity1, donationAmount, proofHash);

        // Initially charity should not be approved
        assertFalse(charityVault.isCharityApproved(charity1), "Charity should not be approved initially");

        vm.prank(charityApprover);
        // Allocate funds to charity
        charityVault.allocateCharityFunds(charity1, allocationAmount);

        // Verify charity is approved
        assertTrue(charityVault.isCharityApproved(charity1), "Charity should be approved after allocation");
    }
}
