// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerCharityDAOGovernanceSimplified} from "../../src/MemerCharityDAOGovernanceSimplified.sol";
import {MemerCharityDAOCore} from "../../src/MemerCharityDAOCore.sol";
import {MemerCharityDAOExtended} from "../../src/MemerCharityDAOExtended.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {GitcoinPassportVerifier} from "../../src/GitcoinPassportVerifier.sol";
import {CharityRegistry} from "../../src/CharityRegistry.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {ERC20VotesUpgradeable} from "@ozupgradeable/contracts/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title MemerCharityDAOGovernanceSimplifiedTest
 * @notice Comprehensive unit tests for MemerCharityDAOGovernanceSimplified
 */
contract MemerCharityDAOGovernanceSimplifiedTest is Test {
    // Contract instances
    MemerCharityDAOGovernanceSimplified public governance;
    MemerCharityDAOCore public coreDAO;
    MemerCharityDAOExtended public extendedDAO;
    MemerCore public memerToken;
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
    address public passportResolver;

    // Constants
    uint256 public constant MINIMUM_TOKENS_TO_VOTE = 1000 * 1e18;
    uint256 public constant MAXIMUM_VOTE_POWER = 100000 * 1e18;
    uint256 public constant LOCKUP_PERIOD = 7 days;
    uint256 public constant TIMELOCK_MIN_DELAY = 1 days;
    uint256 public constant MINIMUM_PASSPORT_SCORE = 15;

    // Events from the contract
    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        address indexed charityAddress,
        uint256 donationAmount,
        string charityName,
        string description,
        bytes32 ipfsHash,
        uint256 startTime,
        uint256 endTime
    );
    event VoteCast(
        address indexed voter,
        uint256 indexed proposalId,
        MemerCharityDAOGovernanceSimplified.VoteType voteType,
        uint256 votingPower
    );
    event ProposalExecuted(uint256 indexed proposalId, address indexed charityAddress, uint256 donationAmount);
    event ProposalStateChanged(uint256 indexed proposalId, MemerCharityDAOGovernanceSimplified.ProposalState newState);

    function setUp() public {
        // Create test addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        user3 = makeAddr("user3");
        charity1 = makeAddr("charity1");
        charity2 = makeAddr("charity2");
        passportResolver = makeAddr("passportResolver");

        vm.startPrank(owner);

        // Deploy MemerCore token
        memerToken = new MemerCore(owner);

        // Deploy MemerFeatures (required by MemerController)
        MemerFeatures featuresLogic = new MemerFeatures();
        ERC1967Proxy featuresProxy = new ERC1967Proxy(
            address(featuresLogic),
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerToken), owner)
        );
        MemerFeatures features = MemerFeatures(payable(address(featuresProxy)));

        // Enable trading in MemerFeatures
        features.enableTrading();

        // Deploy and initialize MemerController (required by MemerCore)
        MemerController controllerLogic = new MemerController();
        ERC1967Proxy controllerProxy = new ERC1967Proxy(
            address(controllerLogic),
            abi.encodeWithSelector(MemerController.initialize.selector, address(memerToken), address(features), owner)
        );
        MemerController controller = MemerController(payable(address(controllerProxy)));

        memerToken.setController(address(controller));

        // Deploy CharityRegistry
        charityRegistry = new CharityRegistry(owner, owner, owner, owner);

        // Deploy GitcoinPassportVerifier
        gitcoinPassport = new GitcoinPassportVerifier(passportResolver, MINIMUM_PASSPORT_SCORE, owner);

        // Setup timelock controller
        address[] memory proposers = new address[](1);
        address[] memory executors = new address[](1);
        proposers[0] = owner;
        executors[0] = owner;
        timelockController = new MultiSigTimelockController(TIMELOCK_MIN_DELAY, proposers, executors, owner);

        // Deploy Core DAO
        MemerCharityDAOCore coreLogic = new MemerCharityDAOCore();
        ERC1967Proxy coreProxy = new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE,
                owner,
                address(gitcoinPassport),
                address(timelockController),
                address(charityRegistry)
            )
        );
        coreDAO = MemerCharityDAOCore(address(coreProxy));

        // Deploy Extended DAO
        MemerCharityDAOExtended extendedLogic = new MemerCharityDAOExtended();
        ERC1967Proxy extendedProxy = new ERC1967Proxy(
            address(extendedLogic),
            abi.encodeWithSelector(
                MemerCharityDAOExtended.initialize.selector,
                address(coreDAO),
                address(0), // governance contract (will be set later)
                address(charityRegistry),
                address(gitcoinPassport),
                address(memerToken),
                owner
            )
        );
        extendedDAO = MemerCharityDAOExtended(address(extendedProxy));

        // Deploy Governance
        MemerCharityDAOGovernanceSimplified governanceLogic = new MemerCharityDAOGovernanceSimplified();
        ERC1967Proxy governanceProxy = new ERC1967Proxy(
            address(governanceLogic),
            abi.encodeWithSelector(
                MemerCharityDAOGovernanceSimplified.initialize.selector,
                address(coreDAO),
                address(gitcoinPassport),
                owner
            )
        );
        governance = MemerCharityDAOGovernanceSimplified(address(governanceProxy));

        // Update contract references
        coreDAO.updateGovernanceContract(address(governance));
        coreDAO.updateExtendedContract(address(extendedDAO));

        // Grant necessary roles
        charityRegistry.grantRole(charityRegistry.CHARITY_APPROVER_ROLE(), address(coreDAO));
        charityRegistry.grantRole(charityRegistry.DONATION_RECORDER_ROLE(), address(coreDAO));
        gitcoinPassport.grantRole(gitcoinPassport.VERIFIER_ROLE(), address(coreDAO));

        // Transfer tokens to test users
        require(memerToken.transfer(user1, 100_000 * 1e18), "Transfer to user1 failed");
        require(memerToken.transfer(user2, 100_000 * 1e18), "Transfer to user2 failed");
        require(memerToken.transfer(user3, 50_000 * 1e18), "Transfer to user3 failed");

        vm.stopPrank();
    }

    /* === Initialization Tests === */

    function test_InitialSetup() public view {
        assertEq(governance.VOTING_PERIOD(), 7 days, "Voting period mismatch");
        assertEq(governance.QUORUM_PERCENTAGE(), 51, "Quorum percentage mismatch");
        assertEq(governance.EXECUTION_DELAY(), 1 days, "Execution delay mismatch");
        assertEq(governance.getCoreContract(), address(coreDAO), "Core DAO address mismatch");
        assertEq(governance.getHumanVerifier(), address(gitcoinPassport), "Human verifier address mismatch");
        assertEq(governance.getProposalCount(), 0, "Initial proposal count should be zero");
    }

    function test_RevertWhen_InitializeWithZeroAddresses() public {
        MemerCharityDAOGovernanceSimplified governanceLogic = new MemerCharityDAOGovernanceSimplified();

        // Test zero core contract address
        vm.expectRevert();
        new ERC1967Proxy(
            address(governanceLogic),
            abi.encodeWithSelector(
                MemerCharityDAOGovernanceSimplified.initialize.selector, address(0), address(gitcoinPassport), owner
            )
        );

        // Test zero human verifier address
        vm.expectRevert();
        new ERC1967Proxy(
            address(governanceLogic),
            abi.encodeWithSelector(
                MemerCharityDAOGovernanceSimplified.initialize.selector, address(coreDAO), address(0), owner
            )
        );

        // Test zero owner address
        vm.expectRevert();
        new ERC1967Proxy(
            address(governanceLogic),
            abi.encodeWithSelector(
                MemerCharityDAOGovernanceSimplified.initialize.selector,
                address(coreDAO),
                address(gitcoinPassport),
                address(0)
            )
        );
    }

    /* === Proposal Creation Tests === */

    function test_ProposeCharity() public {
        uint256 donationAmount = 10_000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "A test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_ipfs_hash"));

        // Setup user with human verification
        _setupUserWithHumanVerification(user1);

        // Approve charity first
        vm.prank(owner);
        coreDAO.approveCharity(charity1, keccak256(abi.encodePacked("charity1_verification")));

        vm.expectEmit(true, true, true, true);
        emit ProposalCreated(
            1,
            user1,
            charity1,
            donationAmount,
            charityName,
            description,
            ipfsHash,
            block.timestamp,
            block.timestamp + 7 days
        );

        vm.prank(user1);
        uint256 proposalId = governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);

        assertEq(proposalId, 1, "First proposal should have ID 1");
        assertEq(governance.getProposalCount(), 1, "Proposal count should be 1");

        // Check proposal details
        MemerCharityDAOGovernanceSimplified.Proposal memory proposal = governance.getProposal(proposalId);
        assertEq(proposal.proposer, user1, "Proposer mismatch");
        assertEq(proposal.charityAddress, charity1, "Charity address mismatch");
        assertEq(proposal.donationAmount, donationAmount, "Donation amount mismatch");
        assertEq(proposal.charityName, charityName, "Charity name mismatch");
        assertEq(proposal.description, description, "Description mismatch");
        assertEq(proposal.ipfsHash, ipfsHash, "IPFS hash mismatch");
        assertEq(
            uint256(proposal.state),
            uint256(MemerCharityDAOGovernanceSimplified.ProposalState.Active),
            "Proposal should be active"
        );
    }

    function test_RevertWhen_ProposeCharityNotHumanVerified() public {
        uint256 donationAmount = 10_000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "A test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_ipfs_hash"));

        // Don't setup human verification for user1

        vm.prank(user1);
        vm.expectRevert();
        governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);
    }

    function test_RevertWhen_ProposeCharityUnapproved() public {
        uint256 donationAmount = 10_000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "A test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_ipfs_hash"));

        // Setup user with human verification
        _setupUserWithHumanVerification(user1);

        // Don't approve charity

        vm.prank(user1);
        vm.expectRevert();
        governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);
    }

    function test_RevertWhen_ProposeCharityDuplicateIpfsHash() public {
        uint256 donationAmount = 10_000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "A test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_ipfs_hash"));

        // Setup user with human verification
        _setupUserWithHumanVerification(user1);

        // Approve charity
        vm.prank(owner);
        coreDAO.approveCharity(charity1, keccak256(abi.encodePacked("charity1_verification")));

        // Create first proposal
        vm.prank(user1);
        governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);

        // Try to create second proposal with same IPFS hash
        vm.prank(user1);
        vm.expectRevert();
        governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);
    }

    /* === Voting Tests === */

    function test_CastVote() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.expectEmit(true, true, true, true);
        emit VoteCast(
            user2, proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For, coreDAO.getVotingPower(user2)
        );

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        // Check vote was recorded
        (bool hasVoted, MemerCharityDAOGovernanceSimplified.VoteType voteType, uint256 votingPower) =
            governance.getVote(proposalId, user2);
        assertTrue(hasVoted, "Should have voted");
        assertEq(
            uint256(voteType), uint256(MemerCharityDAOGovernanceSimplified.VoteType.For), "Vote type should be For"
        );
        assertTrue(votingPower > 0, "Should have voting power");
    }

    function test_CastVoteAgainst() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.Against);

        // Check vote was recorded
        (bool hasVoted, MemerCharityDAOGovernanceSimplified.VoteType voteType,) = governance.getVote(proposalId, user2);
        assertTrue(hasVoted, "Should have voted");
        assertEq(
            uint256(voteType),
            uint256(MemerCharityDAOGovernanceSimplified.VoteType.Against),
            "Vote type should be Against"
        );
    }

    function test_CastVoteAbstain() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.Abstain);

        // Check vote was recorded
        (bool hasVoted, MemerCharityDAOGovernanceSimplified.VoteType voteType,) = governance.getVote(proposalId, user2);
        assertTrue(hasVoted, "Should have voted");
        assertEq(
            uint256(voteType),
            uint256(MemerCharityDAOGovernanceSimplified.VoteType.Abstain),
            "Vote type should be Abstain"
        );
    }

    function test_RevertWhen_CastVoteNotHumanVerified() public {
        uint256 proposalId = _createTestProposal();

        vm.prank(user2);
        vm.expectRevert();
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);
    }

    function test_RevertWhen_CastVoteAfterVotingEnds() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        // Fast forward past voting period
        vm.warp(block.timestamp + 8 days);

        vm.prank(user2);
        vm.expectRevert();
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);
    }

    function test_RevertWhen_CastVoteTwice() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        // Cast first vote
        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        // Try to cast second vote
        vm.prank(user2);
        vm.expectRevert();
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.Against);
    }

    function test_RevertWhen_CastVoteNonexistentProposal() public {
        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.prank(user2);
        vm.expectRevert();
        governance.castVote(999, MemerCharityDAOGovernanceSimplified.VoteType.For);
    }

    /* === Proposal Execution Tests === */

    function test_ExecuteProposal() public {
        uint256 proposalId = _createTestProposal();
        uint256 donationAmount = 10_000 * 1e18;

        // Setup multiple users with voting power to reach quorum
        _setupUserWithVotingPower(user1, 50_000 * 1e18);
        _setupUserWithVotingPower(user2, 50_000 * 1e18);
        _setupUserWithVotingPower(user3, 50_000 * 1e18);

        // Cast votes to pass the proposal
        vm.prank(user1);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        vm.prank(user3);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        // Fast forward past voting period
        vm.warp(block.timestamp + 8 days);

        // Fund the DAO for donation
        vm.prank(owner);
        require(memerToken.transfer(address(coreDAO), donationAmount), "Transfer to coreDAO failed");

        // Execute proposal
        vm.expectEmit(true, true, true, true);
        emit ProposalExecuted(proposalId, charity1, donationAmount);

        governance.executeProposal(proposalId);

        // Check proposal was executed
        MemerCharityDAOGovernanceSimplified.Proposal memory proposal = governance.getProposal(proposalId);
        assertTrue(proposal.executed, "Proposal should be executed");
        assertEq(
            uint256(proposal.state),
            uint256(MemerCharityDAOGovernanceSimplified.ProposalState.Executed),
            "Proposal state should be Executed"
        );

        // Check charity received donation
        assertEq(memerToken.balanceOf(charity1), donationAmount, "Charity should receive donation");
    }

    function test_RevertWhen_ExecuteProposalNotSucceeded() public {
        uint256 proposalId = _createTestProposal();

        // Setup user with voting power but vote against
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.Against);

        // Fast forward past voting period
        vm.warp(block.timestamp + 8 days);

        vm.expectRevert();
        governance.executeProposal(proposalId);
    }

    function test_RevertWhen_ExecuteProposalTwice() public {
        uint256 proposalId = _createTestProposal();
        uint256 donationAmount = 10_000 * 1e18;

        // Setup multiple users with voting power to reach quorum
        _setupUserWithVotingPower(user1, 50_000 * 1e18);
        _setupUserWithVotingPower(user2, 50_000 * 1e18);
        _setupUserWithVotingPower(user3, 50_000 * 1e18);

        // Cast votes to pass the proposal
        vm.prank(user1);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        vm.prank(user2);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        vm.prank(user3);
        governance.castVote(proposalId, MemerCharityDAOGovernanceSimplified.VoteType.For);

        // Fast forward past voting period
        vm.warp(block.timestamp + 8 days);

        // Fund the DAO for donation
        vm.prank(owner);
        require(memerToken.transfer(address(coreDAO), donationAmount * 2), "Transfer to coreDAO failed");

        // Execute proposal first time
        governance.executeProposal(proposalId);

        // Try to execute again
        vm.expectRevert();
        governance.executeProposal(proposalId);
    }

    /* === View Function Tests === */

    function test_GetProposalState() public {
        uint256 proposalId = _createTestProposal();

        // Initially active
        assertEq(
            uint256(governance.getProposalState(proposalId)),
            uint256(MemerCharityDAOGovernanceSimplified.ProposalState.Active),
            "Should be active initially"
        );

        // Fast forward past voting period without votes (should fail)
        vm.warp(block.timestamp + 8 days);

        assertEq(
            uint256(governance.getProposalState(proposalId)),
            uint256(MemerCharityDAOGovernanceSimplified.ProposalState.Failed),
            "Should fail without quorum"
        );
    }

    function test_GetQuorum() public {
        uint256 proposalId = _createTestProposal();

        uint256 quorum = governance.getQuorum(proposalId);
        assertTrue(quorum > 0, "Quorum should be greater than zero");

        // Quorum should be 51% of total voting power at proposal creation
        MemerCharityDAOGovernanceSimplified.Proposal memory proposal = governance.getProposal(proposalId);
        uint256 expectedQuorum = (proposal.totalVotingPower * 51) / 100;
        assertEq(quorum, expectedQuorum, "Quorum calculation mismatch");
    }

    /* === Admin Function Tests === */

    function test_UpdateCoreContract() public {
        address newCoreContract = makeAddr("newCoreContract");

        vm.prank(owner);
        governance.updateCoreContract(newCoreContract);

        assertEq(governance.getCoreContract(), newCoreContract, "Core contract not updated");
    }

    function test_RevertWhen_UpdateCoreContractUnauthorized() public {
        address newCoreContract = makeAddr("newCoreContract");

        vm.prank(user1);
        vm.expectRevert();
        governance.updateCoreContract(newCoreContract);
    }

    function test_RevertWhen_UpdateCoreContractZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        governance.updateCoreContract(address(0));
    }

    function test_UpdateHumanVerifier() public {
        address newHumanVerifier = makeAddr("newHumanVerifier");

        vm.prank(owner);
        governance.updateHumanVerifier(newHumanVerifier);

        assertEq(governance.getHumanVerifier(), newHumanVerifier, "Human verifier not updated");
    }

    function test_RevertWhen_UpdateHumanVerifierUnauthorized() public {
        address newHumanVerifier = makeAddr("newHumanVerifier");

        vm.prank(user1);
        vm.expectRevert();
        governance.updateHumanVerifier(newHumanVerifier);
    }

    function test_RevertWhen_UpdateHumanVerifierZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        governance.updateHumanVerifier(address(0));
    }

    /* === Helper Functions === */

    function _setupUserWithHumanVerification(address user) internal {
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user),
            abi.encode(true)
        );
    }

    function _setupUserWithVotingPower(address user, uint256 amount) internal {
        // Mock human verification
        _setupUserWithHumanVerification(user);

        // Register wallet holding in core DAO with valid acquisition time
        vm.startPrank(user);
        coreDAO.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime - use current time to avoid underflow
            amount, // totalAcquired
            0 // totalSold
        );
        vm.stopPrank();

        // Wait for flash loan guard period
        vm.warp(block.timestamp + 1 days + 1);
    }

    function _createTestProposal() internal returns (uint256 proposalId) {
        uint256 donationAmount = 10_000 * 1e18;
        string memory charityName = "Test Charity";
        string memory description = "A test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_ipfs_hash"));

        // Setup user with human verification
        _setupUserWithHumanVerification(user1);

        // Approve charity
        vm.prank(owner);
        coreDAO.approveCharity(charity1, keccak256(abi.encodePacked("charity1_verification")));

        // Create proposal
        vm.prank(user1);
        proposalId = governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);

        return proposalId;
    }

    /* === Fuzz Tests === */

    function testFuzz_ProposeCharity(uint256 donationAmount) public {
        // Bound donation amount to reasonable values
        donationAmount = bound(donationAmount, 1000 * 1e18, 50_000 * 1e18);

        string memory charityName = "Fuzz Test Charity";
        string memory description = "A fuzz test charity proposal";
        bytes32 ipfsHash = keccak256(abi.encodePacked("fuzz_test_ipfs_hash", donationAmount));

        // Setup user with human verification
        _setupUserWithHumanVerification(user1);

        // Approve charity
        vm.prank(owner);
        coreDAO.approveCharity(charity1, keccak256(abi.encodePacked("charity1_verification")));

        vm.prank(user1);
        uint256 proposalId = governance.proposeCharity(charity1, donationAmount, charityName, description, ipfsHash);

        assertTrue(proposalId > 0, "Fuzz: Proposal ID should be greater than zero");

        MemerCharityDAOGovernanceSimplified.Proposal memory proposal = governance.getProposal(proposalId);
        assertEq(proposal.donationAmount, donationAmount, "Fuzz: Donation amount mismatch");
    }

    function testFuzz_CastVote(uint8 voteTypeRaw) public {
        // Bound vote type to valid values (0, 1, 2)
        MemerCharityDAOGovernanceSimplified.VoteType voteType =
            MemerCharityDAOGovernanceSimplified.VoteType(bound(voteTypeRaw, 0, 2));

        uint256 proposalId = _createTestProposal();

        // Setup user with voting power
        _setupUserWithVotingPower(user2, 20_000 * 1e18);

        vm.prank(user2);
        governance.castVote(proposalId, voteType);

        // Check vote was recorded
        (bool hasVoted, MemerCharityDAOGovernanceSimplified.VoteType recordedVoteType,) =
            governance.getVote(proposalId, user2);
        assertTrue(hasVoted, "Fuzz: Should have voted");
        assertEq(uint256(recordedVoteType), uint256(voteType), "Fuzz: Vote type mismatch");
    }
}
