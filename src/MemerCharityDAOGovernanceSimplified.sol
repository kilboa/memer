// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";
import {AccessControlUpgradeable} from "@ozupgradeable/contracts/access/AccessControlUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@ozupgradeable/contracts/utils/ReentrancyGuardUpgradeable.sol";
// import {IMemerCharityDAO} from "./interfaces/IMemerCharityDAO.sol";
import {IMemerCharityDAOCore} from "./interfaces/IMemerCharityDAOCore.sol";
import {IHumanVerifier} from "./interfaces/IHumanVerifier.sol";

// import {VotingPowerLibrary} from "./libraries/VotingPowerLibrary.sol";

/**
 * @title MemerCharityDAOGovernanceSimplified
 * @notice Lightweight Governance System for Charitable Donations
 * @dev Simplified governance focused on human-verified participants with custom voting power
 */
contract MemerCharityDAOGovernanceSimplified is
    Initializable,
    UUPSUpgradeable,
    AccessControlUpgradeable,
    ReentrancyGuardUpgradeable
{
    /* === Error Codes === */
    error MemerGovernance__InvalidCoreContract();
    error MemerGovernance__NotHumanVerified();
    error MemerGovernance__ProposalNotFound();
    error MemerGovernance__ProposalNotActive();
    error MemerGovernance__ProposalNotSucceeded();
    error MemerGovernance__ProposalAlreadyExecuted();
    error MemerGovernance__AlreadyVoted();
    error MemerGovernance__InvalidVoteType();
    error MemerGovernance__QuorumNotReached();
    error MemerGovernance__VoteFailed();
    error MemerGovernance__ExecutionFailed();
    error MemerGovernance__InvalidCharityAddress();
    error MemerGovernance__CharityNotApproved();
    error MemerGovernance__IpfsHashAlreadyUsed();

    /* === Role Constants === */
    bytes32 public constant GOVERNANCE_ADMIN_ROLE = keccak256("GOVERNANCE_ADMIN_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    /* === Constants === */
    uint256 public constant VOTING_PERIOD = 7 days;
    uint256 public constant QUORUM_PERCENTAGE = 51; // 51% of verified participants
    uint256 public constant EXECUTION_DELAY = 1 days; // Delay before execution

    /* === Enums === */
    enum ProposalState {
        Pending, // Proposal created, voting not started
        Active, // Voting period active
        Succeeded, // Voting succeeded, ready for execution
        Executed, // Proposal executed
        Failed // Voting failed (quorum not reached or vote failed)
    }

    enum VoteType {
        Against, // 0
        For, // 1
        Abstain // 2
    }

    /* === Structs === */
    struct Proposal {
        uint256 id;
        address proposer;
        address charityAddress;
        uint256 donationAmount;
        string charityName;
        string description;
        bytes32 ipfsHash;
        uint256 startTime;
        uint256 endTime;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
        uint256 totalVotingPower; // Total voting power when proposal was created
        bool executed;
        ProposalState state;
    }

    struct Vote {
        bool hasVoted;
        VoteType voteType;
        uint256 votingPower;
    }

    /* === State Variables === */
    IMemerCharityDAOCore public coreContract;
    IHumanVerifier public humanVerifier;

    uint256 public proposalCount;
    mapping(uint256 => Proposal) public proposals;
    mapping(uint256 => mapping(address => Vote)) public votes; // proposalId => voter => Vote

    /* === Events === */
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

    event VoteCast(address indexed voter, uint256 indexed proposalId, VoteType voteType, uint256 votingPower);

    event ProposalExecuted(uint256 indexed proposalId, address indexed charityAddress, uint256 donationAmount);

    event ProposalStateChanged(uint256 indexed proposalId, ProposalState newState);

    /* === Modifiers === */
    modifier onlyHumanVerified() {
        if (!humanVerifier.isHumanVerified(msg.sender)) {
            revert MemerGovernance__NotHumanVerified();
        }
        _;
    }

    modifier proposalExists(uint256 proposalId) {
        if (proposalId == 0 || proposalId > proposalCount) {
            revert MemerGovernance__ProposalNotFound();
        }
        _;
    }

    /* === Initializer === */
    /**
     * @dev Initializes the governance contract
     * @param coreContractAddress Address of the core contract
     * @param humanVerifierAddress Address of the human verifier
     * @param initialOwner Address of the initial owner
     */
    function initialize(address coreContractAddress, address humanVerifierAddress, address initialOwner)
        public
        initializer
    {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();

        if (coreContractAddress == address(0)) revert MemerGovernance__InvalidCoreContract();
        if (humanVerifierAddress == address(0)) revert MemerGovernance__InvalidCoreContract();
        if (initialOwner == address(0)) revert MemerGovernance__InvalidCoreContract();

        coreContract = IMemerCharityDAOCore(coreContractAddress);
        humanVerifier = IHumanVerifier(humanVerifierAddress);

        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _grantRole(GOVERNANCE_ADMIN_ROLE, initialOwner);
        _grantRole(EMERGENCY_ROLE, initialOwner);
    }

    /* === Proposal Management === */
    /**
     * @notice Creates a charity proposal
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     * @param charityName Name of the charity
     * @param description Brief description of the proposal
     * @param ipfsHash IPFS hash for detailed content
     * @return proposalId ID of the created proposal
     */
    function proposeCharity(
        address charityAddress,
        uint256 donationAmount,
        string calldata charityName,
        string calldata description,
        bytes32 ipfsHash
    ) external onlyHumanVerified returns (uint256 proposalId) {
        _validateProposalInputs(charityAddress, ipfsHash);

        proposalCount++;
        proposalId = proposalCount;

        _createProposal(proposalId, charityAddress, donationAmount, charityName, description, ipfsHash);
        coreContract.markIpfsHashAsUsed(ipfsHash);

        return proposalId;
    }

    function _validateProposalInputs(address charityAddress, bytes32 ipfsHash) private view {
        if (charityAddress == address(0)) revert MemerGovernance__InvalidCharityAddress();
        if (!coreContract.isCharityApproved(charityAddress)) revert MemerGovernance__CharityNotApproved();
        if (coreContract.isIpfsHashUsed(ipfsHash)) revert MemerGovernance__IpfsHashAlreadyUsed();
    }

    function _createProposal(
        uint256 proposalId,
        address charityAddress,
        uint256 donationAmount,
        string calldata charityName,
        string calldata description,
        bytes32 ipfsHash
    ) private {
        uint256 startTime = block.timestamp;
        uint256 endTime = startTime + VOTING_PERIOD;

        proposals[proposalId] = Proposal({
            id: proposalId,
            proposer: msg.sender,
            charityAddress: charityAddress,
            donationAmount: donationAmount,
            charityName: charityName,
            description: description,
            ipfsHash: ipfsHash,
            startTime: startTime,
            endTime: endTime,
            forVotes: 0,
            againstVotes: 0,
            abstainVotes: 0,
            totalVotingPower: _calculateTotalVotingPower(),
            executed: false,
            state: ProposalState.Active
        });

        emit ProposalCreated(
            proposalId,
            msg.sender,
            charityAddress,
            donationAmount,
            charityName,
            description,
            ipfsHash,
            startTime,
            endTime
        );
    }

    /**
     * @notice Cast a vote on a proposal
     * @param proposalId ID of the proposal
     * @param voteType Type of vote (0=Against, 1=For, 2=Abstain)
     */
    function castVote(uint256 proposalId, VoteType voteType)
        external
        onlyHumanVerified
        proposalExists(proposalId)
        nonReentrant
    {
        Proposal storage proposal = proposals[proposalId];

        // Check proposal is active
        if (block.timestamp >= proposal.endTime) {
            _updateProposalState(proposalId);
            revert MemerGovernance__ProposalNotActive();
        }

        if (proposal.state != ProposalState.Active) {
            revert MemerGovernance__ProposalNotActive();
        }

        // Check if already voted
        if (votes[proposalId][msg.sender].hasVoted) {
            revert MemerGovernance__AlreadyVoted();
        }

        // Get voting power
        uint256 votingPower = coreContract.getVotingPower(msg.sender);

        // Record vote
        votes[proposalId][msg.sender] = Vote({hasVoted: true, voteType: voteType, votingPower: votingPower});

        // Update proposal vote counts
        if (voteType == VoteType.For) {
            proposal.forVotes += votingPower;
        } else if (voteType == VoteType.Against) {
            proposal.againstVotes += votingPower;
        } else if (voteType == VoteType.Abstain) {
            proposal.abstainVotes += votingPower;
        } else {
            revert MemerGovernance__InvalidVoteType();
        }

        emit VoteCast(msg.sender, proposalId, voteType, votingPower);
    }

    /**
     * @notice Execute a successful proposal
     * @param proposalId ID of the proposal to execute
     */
    function executeProposal(uint256 proposalId) external proposalExists(proposalId) nonReentrant {
        Proposal storage proposal = proposals[proposalId];

        // Update state if needed
        _updateProposalState(proposalId);

        if (proposal.state != ProposalState.Succeeded) {
            revert MemerGovernance__ProposalNotSucceeded();
        }

        if (proposal.executed) {
            revert MemerGovernance__ProposalAlreadyExecuted();
        }

        // Mark as executed
        proposal.executed = true;
        proposal.state = ProposalState.Executed;

        // Execute the donation through core contract
        coreContract.executeCharityDonation(proposal.charityAddress, proposal.donationAmount);

        emit ProposalExecuted(proposalId, proposal.charityAddress, proposal.donationAmount);
        emit ProposalStateChanged(proposalId, ProposalState.Executed);
    }

    /* === View Functions === */
    /**
     * @notice Get proposal details
     * @param proposalId ID of the proposal
     * @return proposal Proposal struct
     */
    function getProposal(uint256 proposalId)
        external
        view
        proposalExists(proposalId)
        returns (Proposal memory proposal)
    {
        return proposals[proposalId];
    }

    /**
     * @notice Get current state of a proposal
     * @param proposalId ID of the proposal
     * @return state Current state of the proposal
     */
    function getProposalState(uint256 proposalId)
        external
        view
        proposalExists(proposalId)
        returns (ProposalState state)
    {
        return _getProposalState(proposalId);
    }

    /**
     * @notice Check if an address has voted on a proposal
     * @param proposalId ID of the proposal
     * @param voter Address of the voter
     * @return hasVoted Whether the address has voted
     * @return voteType Type of vote cast
     * @return votingPower Voting power used
     */
    function getVote(uint256 proposalId, address voter)
        external
        view
        proposalExists(proposalId)
        returns (bool hasVoted, VoteType voteType, uint256 votingPower)
    {
        Vote memory vote = votes[proposalId][voter];
        return (vote.hasVoted, vote.voteType, vote.votingPower);
    }

    /**
     * @notice Calculate required quorum for a proposal
     * @param proposalId ID of the proposal
     * @return quorum Required quorum voting power
     */
    function getQuorum(uint256 proposalId) external view proposalExists(proposalId) returns (uint256 quorum) {
        return (proposals[proposalId].totalVotingPower * QUORUM_PERCENTAGE) / 100;
    }

    /* === Internal Functions === */
    /**
     * @notice Calculate total voting power of all human-verified participants
     * @return totalPower Total voting power
     */
    function _calculateTotalVotingPower() internal view returns (uint256 totalPower) {
        // Note: This is a simplified implementation
        // In practice, you'd want to maintain a registry of verified users
        // For now, we'll use a reasonable estimate based on core contract data
        uint256 userCount = coreContract.getUserCount();

        // Estimate: assume average voting power per verified user
        // This could be optimized by maintaining a verified users registry
        totalPower = userCount * 1000; // Placeholder - should be actual calculation

        // Ensure minimum voting power to prevent division by zero in quorum calculations
        if (totalPower == 0) {
            totalPower = 1000; // Minimum baseline voting power
        }

        return totalPower;
    }

    /**
     * @notice Update proposal state based on current conditions
     * @param proposalId ID of the proposal
     */
    function _updateProposalState(uint256 proposalId) internal {
        Proposal storage proposal = proposals[proposalId];
        ProposalState newState = _getProposalState(proposalId);

        if (proposal.state != newState) {
            proposal.state = newState;
            emit ProposalStateChanged(proposalId, newState);
        }
    }

    /**
     * @notice Get current state of a proposal (internal)
     * @param proposalId ID of the proposal
     * @return state Current state
     */
    function _getProposalState(uint256 proposalId) internal view returns (ProposalState state) {
        Proposal storage proposal = proposals[proposalId];

        if (proposal.executed) {
            return ProposalState.Executed;
        }

        if (block.timestamp < proposal.endTime) {
            return ProposalState.Active;
        }

        // Voting period ended, check results
        uint256 totalVotes = proposal.forVotes + proposal.againstVotes + proposal.abstainVotes;
        uint256 requiredQuorum = (proposal.totalVotingPower * QUORUM_PERCENTAGE) / 100;

        // Check quorum
        if (totalVotes < requiredQuorum) {
            return ProposalState.Failed;
        }

        // Check if vote passed (more for than against)
        if (proposal.forVotes > proposal.againstVotes) {
            return ProposalState.Succeeded;
        } else {
            return ProposalState.Failed;
        }
    }

    /* === Admin Functions === */
    /**
     * @notice Update the core contract address
     * @param newCoreContract Address of the new core contract
     */
    function updateCoreContract(address newCoreContract) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newCoreContract == address(0)) {
            revert MemerGovernance__InvalidCoreContract();
        }
        coreContract = IMemerCharityDAOCore(newCoreContract);
    }

    /**
     * @notice Update the human verifier address
     * @param newHumanVerifier Address of the new human verifier
     */
    function updateHumanVerifier(address newHumanVerifier) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newHumanVerifier == address(0)) {
            revert MemerGovernance__InvalidCoreContract();
        }
        humanVerifier = IHumanVerifier(newHumanVerifier);
    }

    /**
     * @dev Function that should revert when `msg.sender` is not authorized to upgrade the contract.
     */
    function _authorizeUpgrade(address) internal override onlyRole(DEFAULT_ADMIN_ROLE) {}

    /* === Getter Functions === */
    function getProposalCount() external view returns (uint256) {
        return proposalCount;
    }

    function getCoreContract() external view returns (address) {
        return address(coreContract);
    }

    function getHumanVerifier() external view returns (address) {
        return address(humanVerifier);
    }
}
