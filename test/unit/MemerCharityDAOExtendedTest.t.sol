// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerCharityDAOCore} from "../../src/MemerCharityDAOCore.sol";
import {MemerCharityDAOExtended} from "../../src/MemerCharityDAOExtended.sol";
import {MemerCharityDAOGovernanceSimplified} from "../../src/MemerCharityDAOGovernanceSimplified.sol";
import {IMemerCharityDAO} from "../../src/interfaces/IMemerCharityDAO.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {GitcoinPassportVerifier} from "../../src/GitcoinPassportVerifier.sol";
import {CharityRegistry} from "../../src/CharityRegistry.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
// import {console} from "forge-std/console.sol";
import {ERC20VotesUpgradeable} from "@ozupgradeable/contracts/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title MemerCharityDAOExtendedTest
 * @notice Extended unit tests for MemerCharityDAOExtended covering data access and reporting functions
 */
contract MemerCharityDAOExtendedTest is Test {
    // Contract Instances - Three-Contract Architecture
    MemerCharityDAOCore public charityDAOCore;
    MemerCharityDAOExtended public charityDAOExtended;
    MemerCharityDAOGovernanceSimplified public charityDAOGovernance;
    ERC1967Proxy public coreProxy;
    ERC1967Proxy public extendedProxy;
    ERC1967Proxy public governanceProxy;

    // Supporting contracts
    MemerCore public memerToken;
    MemerController public memerController;
    MemerFeatures public memerFeatures;
    GitcoinPassportVerifier public gitcoinPassport;
    CharityRegistry public charityRegistry;
    MultiSigTimelockController public timelockController;

    // Test addresses
    address public owner;
    address public user1;
    address public user2;
    address public user3;
    address public charity1;
    address public charity2;
    address public proxyAdmin;
    address public passportResolver;
    address public newTimelock;
    address public newRegistry;
    address public emergencyUser;

    // Constants for testing
    uint256 public constant MINIMUM_TOKENS_TO_VOTE = 1000 * 1e18;
    uint256 public constant MAXIMUM_VOTE_POWER = 100000 * 1e18;
    uint256 public constant LOCKUP_PERIOD = 7 days;
    uint256 public constant TIMELOCK_MIN_DELAY = 1 days;
    uint256 public constant MINIMUM_PASSPORT_SCORE = 15;

    // Events to test
    event ProposalDataStored(uint256 indexed proposalId, address indexed charity, uint256 amount);
    event VotingPowerCacheUpdated(uint256 userCount, uint256 timestamp);
    event CoreContractUpdated(address indexed oldCore, address indexed newCore);
    event GovernanceContractUpdated(address indexed oldGovernance, address indexed newGovernance);

    function setUp() public {
        // Create test addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        user3 = makeAddr("user3");
        charity1 = makeAddr("charity1");
        charity2 = makeAddr("charity2");
        proxyAdmin = makeAddr("proxyAdmin");
        passportResolver = makeAddr("passportResolver");
        newTimelock = makeAddr("newTimelock");
        newRegistry = makeAddr("newRegistry");
        emergencyUser = makeAddr("emergencyUser");

        vm.startPrank(owner);

        // Deploy MemerCore token
        memerToken = new MemerCore(owner);

        // Deploy CharityRegistry
        charityRegistry = new CharityRegistry(owner, owner, owner, owner);

        // Deploy GitcoinPassportVerifier
        gitcoinPassport = new GitcoinPassportVerifier(passportResolver, MINIMUM_PASSPORT_SCORE, owner);

        // Deploy MemerFeatures
        MemerFeatures featuresImpl = new MemerFeatures();
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerToken), owner);
        ERC1967Proxy featuresProxy = new ERC1967Proxy(address(featuresImpl), featuresInitData);
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy MemerController
        MemerController controllerImpl = new MemerController();
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerToken), address(memerFeatures), owner
        );
        ERC1967Proxy controllerProxy = new ERC1967Proxy(address(controllerImpl), controllerInitData);
        memerController = MemerController(payable(address(controllerProxy)));

        // Set controller on token
        memerToken.setController(address(memerController));

        // Enable trading
        memerFeatures.enableTrading();

        // Setup timelock controller
        address[] memory proposers = new address[](1);
        address[] memory executors = new address[](1);
        proposers[0] = owner;
        executors[0] = owner;
        timelockController = new MultiSigTimelockController(TIMELOCK_MIN_DELAY, proposers, executors, owner);

        // Deploy Three-Contract DAO System
        _deployThreeContractDAOSystem();

        // Transfer tokens to test users
        require(memerToken.transfer(user1, 100_000 * 1e18), "Transfer to user1 failed");
        require(memerToken.transfer(user2, 100_000 * 1e18), "Transfer to user2 failed");
        require(memerToken.transfer(user3, 50_000 * 1e18), "Transfer to user3 failed");

        vm.stopPrank();
    }

    function _deployThreeContractDAOSystem() private {
        // 1. Deploy MemerCharityDAOExtended first (no dependencies)
        MemerCharityDAOExtended extendedLogic = new MemerCharityDAOExtended();
        extendedProxy = new ERC1967Proxy(
            address(extendedLogic),
            abi.encodeWithSelector(
                MemerCharityDAOExtended.initialize.selector,
                address(0), // coreContract - will be set later
                address(0), // governanceContract - will be set later
                address(charityRegistry),
                address(gitcoinPassport),
                address(memerToken),
                owner // initialOwner
            )
        );
        charityDAOExtended = MemerCharityDAOExtended(address(extendedProxy));

        // 2. Deploy MemerCharityDAOCore second (needs Extended address)
        MemerCharityDAOCore coreLogic = new MemerCharityDAOCore();
        coreProxy = new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE,
                owner, // initialOwner
                address(gitcoinPassport),
                address(timelockController),
                address(charityRegistry)
            )
        );
        charityDAOCore = MemerCharityDAOCore(address(coreProxy));

        // 3. Deploy MemerCharityDAOGovernanceSimplified third (needs Core address)
        MemerCharityDAOGovernanceSimplified governanceLogic = new MemerCharityDAOGovernanceSimplified();
        governanceProxy = new ERC1967Proxy(
            address(governanceLogic),
            abi.encodeWithSelector(
                MemerCharityDAOGovernanceSimplified.initialize.selector,
                address(charityDAOCore), // coreContractAddress
                address(gitcoinPassport), // humanVerifierAddress
                owner // initialOwner
            )
        );
        charityDAOGovernance = MemerCharityDAOGovernanceSimplified(address(governanceProxy));

        // 4. Link contracts together
        try charityDAOCore.updateGovernanceContract(address(charityDAOGovernance)) {
        // Success
        }
            catch {
            // If the function doesn't exist, that's okay for testing
        }

        charityDAOExtended.updateCoreContract(address(charityDAOCore));
        charityDAOExtended.updateGovernanceContract(address(charityDAOGovernance));

        // 5. Grant necessary roles
        charityRegistry.grantRole(charityRegistry.CHARITY_APPROVER_ROLE(), address(charityDAOCore));
        charityRegistry.grantRole(charityRegistry.DONATION_RECORDER_ROLE(), address(charityDAOCore));
        gitcoinPassport.grantRole(gitcoinPassport.VERIFIER_ROLE(), address(charityDAOCore));
    }

    /* === Extended Contract Specific Tests === */

    function test_InitialSetup() public view {
        assertEq(charityDAOExtended.getCoreContract(), address(charityDAOCore), "Core contract mismatch");
        assertEq(
            charityDAOExtended.getGovernanceContract(), address(charityDAOGovernance), "Governance contract mismatch"
        );
        assertEq(charityDAOExtended.getCharityRegistry(), address(charityRegistry), "Charity registry mismatch");
        assertEq(charityDAOExtended.getHumanVerifier(), address(gitcoinPassport), "Human verifier mismatch");
    }

    function test_StoreProposalData() public {
        uint256 proposalId = 1;
        address charityAddress = charity1;
        uint256 donationAmount = 5000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "Helping those in need";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_proposal"));

        // Only governance contract can store proposal data
        vm.expectEmit(true, true, true, true);
        emit ProposalDataStored(proposalId, charityAddress, donationAmount);

        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(
            proposalId, charityAddress, donationAmount, charityName, description, ipfsHash
        );

        // Verify proposal data was stored
        IMemerCharityDAO.CharityProposal memory proposal = charityDAOExtended.getProposal(proposalId);
        assertEq(proposal.charityAddress, charityAddress, "Charity address mismatch");
        assertEq(proposal.donationAmount, donationAmount, "Donation amount mismatch");
        assertEq(proposal.charityName, charityName, "Charity name mismatch");
        assertEq(proposal.description, description, "Description mismatch");
        assertEq(proposal.ipfsHash, ipfsHash, "IPFS hash mismatch");
        assertFalse(proposal.executed, "Proposal should not be executed initially");
        assertEq(uint256(proposal.status), uint256(IMemerCharityDAO.ProposalStatus.Pending), "Status should be Pending");
    }

    function test_RevertWhen_StoreProposalDataUnauthorized() public {
        uint256 proposalId = 1;
        address charityAddress = charity1;
        uint256 donationAmount = 5000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "Helping those in need";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_proposal"));

        // Only governance contract can store proposal data
        vm.prank(user1);
        vm.expectRevert(); // Should revert with onlyGovernance modifier
        charityDAOExtended.storeProposalData(
            proposalId, charityAddress, donationAmount, charityName, description, ipfsHash
        );
    }

    function test_UpdateProposalParticipation() public {
        uint256 proposalId = 1;
        uint256 weight = 1000;
        uint8 support = 1; // For

        // First store proposal data
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(
            proposalId,
            charity1,
            5000 * 1e18,
            "Test Charity",
            "Description",
            keccak256(abi.encodePacked("test_proposal"))
        );

        // Update participation
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.updateProposalParticipation(proposalId, weight, support);

        // Verify participation was updated
        IMemerCharityDAO.ProposalParticipation memory participation =
            charityDAOExtended.getProposalParticipation(proposalId);
        assertEq(participation.totalVotes, weight, "Total votes mismatch");
        assertEq(participation.votersCount, 1, "Voters count mismatch");
        assertEq(participation.forVotes, weight, "For votes mismatch");
        assertEq(participation.againstVotes, 0, "Against votes should be 0");
        assertEq(participation.abstainVotes, 0, "Abstain votes should be 0");
    }

    function test_UpdateProposalParticipation_Against() public {
        uint256 proposalId = 1;
        uint256 weight = 1000;
        uint8 support = 0; // Against

        // First store proposal data
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(
            proposalId,
            charity1,
            5000 * 1e18,
            "Test Charity",
            "Description",
            keccak256(abi.encodePacked("test_proposal"))
        );

        // Update participation
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.updateProposalParticipation(proposalId, weight, support);

        // Verify participation was updated
        IMemerCharityDAO.ProposalParticipation memory participation =
            charityDAOExtended.getProposalParticipation(proposalId);
        assertEq(participation.totalVotes, weight, "Total votes mismatch");
        assertEq(participation.votersCount, 1, "Voters count mismatch");
        assertEq(participation.forVotes, 0, "For votes should be 0");
        assertEq(participation.againstVotes, weight, "Against votes mismatch");
        assertEq(participation.abstainVotes, 0, "Abstain votes should be 0");
    }

    function test_UpdateProposalParticipation_Abstain() public {
        uint256 proposalId = 1;
        uint256 weight = 1000;
        uint8 support = 2; // Abstain

        // First store proposal data
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(
            proposalId,
            charity1,
            5000 * 1e18,
            "Test Charity",
            "Description",
            keccak256(abi.encodePacked("test_proposal"))
        );

        // Update participation
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.updateProposalParticipation(proposalId, weight, support);

        // Verify participation was updated
        IMemerCharityDAO.ProposalParticipation memory participation =
            charityDAOExtended.getProposalParticipation(proposalId);
        assertEq(participation.totalVotes, weight, "Total votes mismatch");
        assertEq(participation.votersCount, 1, "Voters count mismatch");
        assertEq(participation.forVotes, 0, "For votes should be 0");
        assertEq(participation.againstVotes, 0, "Against votes should be 0");
        assertEq(participation.abstainVotes, weight, "Abstain votes mismatch");
    }

    function test_MarkProposalExecuted() public {
        uint256 proposalId = 1;
        uint256 donationAmount = 5000 * 1e18;

        // First store proposal data
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(
            proposalId,
            charity1,
            donationAmount,
            "Test Charity",
            "Description",
            keccak256(abi.encodePacked("test_proposal"))
        );

        // Mark as executed
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.markProposalExecuted(proposalId);

        // Verify proposal is marked as executed
        IMemerCharityDAO.CharityProposal memory proposal = charityDAOExtended.getProposal(proposalId);
        assertTrue(proposal.executed, "Proposal should be executed");
        assertEq(
            uint256(proposal.status), uint256(IMemerCharityDAO.ProposalStatus.Executed), "Status should be Executed"
        );

        // Verify donation was recorded
        (uint256[] memory amounts, uint256[] memory timestamps) = charityDAOExtended.getCharityDonationHistory(charity1);
        assertEq(amounts.length, 1, "Should have one donation record");
        assertEq(amounts[0], donationAmount, "Donation amount mismatch");
        assertEq(timestamps[0], block.timestamp, "Donation timestamp mismatch");
    }

    function test_RecordDirectDonation() public {
        uint256 donationAmount = 3000 * 1e18;

        // Record direct donation (only core contract can do this)
        vm.prank(address(charityDAOCore));
        charityDAOExtended.recordDirectDonation(charity1, donationAmount);

        // Verify donation was recorded
        (uint256[] memory amounts, uint256[] memory timestamps) = charityDAOExtended.getCharityDonationHistory(charity1);
        assertEq(amounts.length, 1, "Should have one donation record");
        assertEq(amounts[0], donationAmount, "Donation amount mismatch");
        assertEq(timestamps[0], block.timestamp, "Donation timestamp mismatch");
    }

    function test_RevertWhen_RecordDirectDonationUnauthorized() public {
        uint256 donationAmount = 3000 * 1e18;

        // Only core contract can record direct donations
        vm.prank(user1);
        vm.expectRevert(); // Should revert with onlyCore modifier
        charityDAOExtended.recordDirectDonation(charity1, donationAmount);
    }

    function test_GetCharityVerification() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        // First approve charity through core contract
        vm.prank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        // Get verification through extended contract
        IMemerCharityDAO.CharityVerification memory verification = charityDAOExtended.getCharityVerification(charity1);
        assertTrue(verification.isApproved, "Charity should be approved");
        assertEq(verification.verificationHash, verificationHash, "Verification hash mismatch");
    }

    function test_GetProposalParticipation_NonExistentProposal() public {
        uint256 nonExistentProposalId = 999;

        vm.expectRevert(); // Should revert for non-existent proposal
        charityDAOExtended.getProposalParticipation(nonExistentProposalId);
    }

    function test_GetCharityStatistics() public {
        uint256 donation1 = 5000 * 1e18;
        uint256 donation2 = 3000 * 1e18;
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        // Approve charity
        vm.prank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        // Record multiple donations
        vm.startPrank(address(charityDAOCore));
        charityDAOExtended.recordDirectDonation(charity1, donation1);

        vm.warp(block.timestamp + 1 hours);
        charityDAOExtended.recordDirectDonation(charity1, donation2);
        vm.stopPrank();

        // Get statistics
        (uint256 totalDonations, uint256 donationCount, uint256 lastDonationTime, bool isApproved) =
            charityDAOExtended.getCharityStatistics(charity1);

        assertEq(totalDonations, donation1 + donation2, "Total donations mismatch");
        assertEq(donationCount, 2, "Donation count mismatch");
        assertEq(lastDonationTime, block.timestamp, "Last donation time mismatch");
        assertTrue(isApproved, "Charity should be approved");
    }

    function test_GetCharityStatistics_NoApproval() public {
        uint256 donationAmount = 5000 * 1e18;

        // Record donation without approval (for testing)
        vm.prank(address(charityDAOCore));
        charityDAOExtended.recordDirectDonation(charity1, donationAmount);

        // Get statistics
        (uint256 totalDonations, uint256 donationCount, uint256 lastDonationTime, bool isApproved) =
            charityDAOExtended.getCharityStatistics(charity1);

        assertEq(totalDonations, donationAmount, "Total donations mismatch");
        assertEq(donationCount, 1, "Donation count mismatch");
        assertEq(lastDonationTime, block.timestamp, "Last donation time mismatch");
        assertFalse(isApproved, "Charity should not be approved");
    }

    function test_UpdateVotingPowerCache() public {
        // Register wallet holdings for multiple users to create user count
        vm.startPrank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            100_000 * 1e18, // totalAcquired
            0 // totalSold
        );
        vm.stopPrank();

        vm.startPrank(user2);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            100_000 * 1e18, // totalAcquired
            0 // totalSold
        );
        vm.stopPrank();

        // Update cache
        vm.expectEmit(true, true, true, true);
        emit VotingPowerCacheUpdated(2, block.timestamp);

        charityDAOExtended.updateVotingPowerCache();

        // Verify cache was updated
        assertEq(charityDAOExtended.getLastCacheUpdate(), block.timestamp, "Cache update time mismatch");
    }

    function test_GetVotingPowerDistribution_EmptyCache() public {
        // SECURITY FIX: Test should expect revert when cache is not initialized
        vm.expectRevert(MemerCharityDAOExtended.MemerCharityDAOExtended__CacheNotInitialized.selector);
        charityDAOExtended.getVotingPowerDistribution();
    }

    function test_GetVotingPowerDistribution_WithCache() public {
        // Update cache first
        charityDAOExtended.updateVotingPowerCache();

        // Get distribution
        (address[] memory addresses, uint256[] memory powers) = charityDAOExtended.getVotingPowerDistribution();

        // Should return cached data (empty in this case since no users have locked tokens)
        assertEq(addresses.length, 0, "Should return cached addresses array");
        assertEq(powers.length, 0, "Should return cached powers array");
    }

    function test_GetProposalStatistics() public view {
        // Get proposal statistics (simplified implementation returns zeros)
        (uint256 totalProposals, uint256 executedProposals, uint256 totalDonatedThroughProposals) =
            charityDAOExtended.getProposalStatistics();

        // Current implementation returns zeros
        assertEq(totalProposals, 0, "Total proposals should be 0");
        assertEq(executedProposals, 0, "Executed proposals should be 0");
        assertEq(totalDonatedThroughProposals, 0, "Total donated should be 0");
    }

    /* === Admin Function Tests === */

    function test_UpdateCoreContract() public {
        address newCore = makeAddr("newCore");
        address oldCore = charityDAOExtended.getCoreContract();

        vm.expectEmit(true, true, true, true);
        emit CoreContractUpdated(oldCore, newCore);

        vm.prank(owner);
        charityDAOExtended.updateCoreContract(newCore);

        assertEq(charityDAOExtended.getCoreContract(), newCore, "Core contract not updated");
    }

    function test_RevertWhen_UpdateCoreContractZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(); // Should revert for zero address
        charityDAOExtended.updateCoreContract(address(0));
    }

    function test_RevertWhen_UpdateCoreContractUnauthorized() public {
        address newCore = makeAddr("newCore");

        vm.prank(user1);
        vm.expectRevert(); // Should revert for unauthorized user
        charityDAOExtended.updateCoreContract(newCore);
    }

    function test_UpdateGovernanceContract() public {
        address newGovernance = makeAddr("newGovernance");
        address oldGovernance = charityDAOExtended.getGovernanceContract();

        vm.expectEmit(true, true, true, true);
        emit GovernanceContractUpdated(oldGovernance, newGovernance);

        vm.prank(owner);
        charityDAOExtended.updateGovernanceContract(newGovernance);

        assertEq(charityDAOExtended.getGovernanceContract(), newGovernance, "Governance contract not updated");
    }

    function test_RevertWhen_UpdateGovernanceContractZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(); // Should revert for zero address
        charityDAOExtended.updateGovernanceContract(address(0));
    }

    function test_RevertWhen_UpdateGovernanceContractUnauthorized() public {
        address newGovernance = makeAddr("newGovernance");

        vm.prank(user1);
        vm.expectRevert(); // Should revert for unauthorized user
        charityDAOExtended.updateGovernanceContract(newGovernance);
    }

    function test_PauseAndUnpause() public {
        // Test pause
        vm.prank(owner);
        charityDAOExtended.pause();
        assertTrue(charityDAOExtended.paused(), "Contract should be paused");

        // Test unpause
        vm.prank(owner);
        charityDAOExtended.unpause();
        assertFalse(charityDAOExtended.paused(), "Contract should be unpaused");
    }

    function test_RevertWhen_PauseUnauthorized() public {
        vm.prank(user1);
        vm.expectRevert(); // Should revert for unauthorized user
        charityDAOExtended.pause();
    }

    function test_RevertWhen_UnpauseUnauthorized() public {
        vm.prank(owner);
        charityDAOExtended.pause();

        vm.prank(user1);
        vm.expectRevert(); // Should revert for unauthorized user
        charityDAOExtended.unpause();
    }

    /* === Multiple Donation History Tests === */

    function test_CharityDonationHistoryMultipleDonations() public {
        uint256 donation1 = 5000 * 1e18;
        uint256 donation2 = 3000 * 1e18;
        uint256 donation3 = 2000 * 1e18;

        // Record multiple donations at different times
        vm.startPrank(address(charityDAOCore));
        charityDAOExtended.recordDirectDonation(charity1, donation1);

        vm.warp(block.timestamp + 1 hours);
        charityDAOExtended.recordDirectDonation(charity1, donation2);

        vm.warp(block.timestamp + 2 hours);
        charityDAOExtended.recordDirectDonation(charity1, donation3);
        vm.stopPrank();

        // Check donation history
        (uint256[] memory amounts, uint256[] memory timestamps) = charityDAOExtended.getCharityDonationHistory(charity1);

        assertEq(amounts.length, 3, "Should have 3 donation records");
        assertEq(amounts[0], donation1, "First donation amount mismatch");
        assertEq(amounts[1], donation2, "Second donation amount mismatch");
        assertEq(amounts[2], donation3, "Third donation amount mismatch");

        assertTrue(timestamps[1] > timestamps[0], "Second donation should be later than first");
        assertTrue(timestamps[2] > timestamps[1], "Third donation should be later than second");
    }

    function test_CharityDonationHistoryEmpty() public view {
        // Check donation history for charity with no donations
        (uint256[] memory amounts, uint256[] memory timestamps) = charityDAOExtended.getCharityDonationHistory(charity2);

        assertEq(amounts.length, 0, "Should have no donation records");
        assertEq(timestamps.length, 0, "Should have no timestamp records");
    }

    /* === Integration Tests === */

    function test_FullWorkflowProposalToExecution() public {
        uint256 proposalId = 1;
        uint256 donationAmount = 5000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "Helping those in need";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_proposal"));
        uint256 voteWeight = 1000;

        // Step 1: Store proposal data
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.storeProposalData(proposalId, charity1, donationAmount, charityName, description, ipfsHash);

        // Step 2: Update proposal participation
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.updateProposalParticipation(proposalId, voteWeight, 1); // Vote for

        // Step 3: Mark proposal as executed
        vm.prank(address(charityDAOGovernance));
        charityDAOExtended.markProposalExecuted(proposalId);

        // Step 4: Verify final state
        IMemerCharityDAO.CharityProposal memory proposal = charityDAOExtended.getProposal(proposalId);
        assertTrue(proposal.executed, "Proposal should be executed");
        assertEq(
            uint256(proposal.status), uint256(IMemerCharityDAO.ProposalStatus.Executed), "Status should be Executed"
        );

        // Verify participation
        IMemerCharityDAO.ProposalParticipation memory participation =
            charityDAOExtended.getProposalParticipation(proposalId);
        assertEq(participation.totalVotes, voteWeight, "Total votes mismatch");
        assertEq(participation.forVotes, voteWeight, "For votes mismatch");

        // Verify donation was recorded
        (uint256[] memory amounts, uint256[] memory timestamps) = charityDAOExtended.getCharityDonationHistory(charity1);
        assertEq(amounts.length, 1, "Should have one donation record");
        assertEq(amounts[0], donationAmount, "Donation amount mismatch");
        assertEq(timestamps[0], block.timestamp, "Donation timestamp mismatch");
    }
}
