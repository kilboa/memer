// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMemerCharityDAO
 * @notice Interface for the MemerCharityDAO contract system
 * @dev Defines the interface for charity governance across Core, Extended, and Governance contracts
 */
interface IMemerCharityDAO {
    /* === Structs === */
    /**
     * @notice User token lockup details
     * @param amount Amount of tokens locked
     * @param lockTimestamp When the tokens were locked
     * @param lockupEnd When the lockup period ends
     */
    struct UserLockup {
        uint256 amount;
        uint256 lockTimestamp;
        uint256 lockupEnd;
    }

    /**
     * @notice Charity verification status
     * @param isApproved Whether the charity is approved
     * @param approvalTimestamp When the charity was approved
     * @param totalDonationsReceived Total donations received by the charity
     * @param verificationHash IPFS hash for verification documents
     */
    struct CharityVerification {
        bool isApproved;
        uint256 approvalTimestamp;
        uint256 totalDonationsReceived;
        bytes32 verificationHash;
    }

    /**
     * @notice Comprehensive charity proposal structure
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     * @param charityName Name of the charity
     * @param description Brief description of the proposal
     * @param ipfsHash IPFS hash for detailed content
     * @param executed Whether the proposal has been executed
     * @param creationTime When the proposal was created
     * @param status Current status of the proposal
     */
    struct CharityProposal {
        address charityAddress;
        uint256 donationAmount;
        string charityName;
        string description;
        bytes32 ipfsHash;
        bool executed;
        uint256 creationTime;
        ProposalStatus status;
    }

    /**
     * @notice Proposal participation metrics
     * @param totalVotes Total number of votes cast
     * @param votersCount Number of unique voters
     * @param forVotes Number of votes in favor
     * @param againstVotes Number of votes against
     * @param abstainVotes Number of abstain votes
     */
    struct ProposalParticipation {
        uint256 totalVotes;
        uint256 votersCount;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
    }

    /**
     * @notice Donation history record
     * @param amount Amount donated
     * @param timestamp When the donation was made
     * @param proposalId ID of the proposal that triggered the donation
     */
    struct DonationRecord {
        uint256 amount;
        uint256 timestamp;
        uint256 proposalId;
    }

    /* === Enums === */
    /**
     * @notice Status of a charity proposal
     */
    enum ProposalStatus {
        Pending,
        Active,
        Succeeded,
        Defeated,
        Executed,
        Canceled
    }

    /* === Events === */
    /**
     * @notice Emitted when a charity proposal is created
     * @param proposalId ID of the proposal
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     * @param charityName Name of the charity
     * @param ipfsHash IPFS hash for detailed content
     */
    event CharityProposalCreated(
        uint256 indexed proposalId,
        address indexed charityAddress,
        uint256 donationAmount,
        string charityName,
        bytes32 ipfsHash
    );

    /**
     * @notice Emitted when a charity's verification status is updated
     * @param charityAddress Address of the charity
     * @param isApproved Whether the charity is approved
     * @param verificationHash IPFS hash for verification documents
     */
    event CharityVerificationUpdated(address indexed charityAddress, bool isApproved, bytes32 verificationHash);

    /**
     * @notice Emitted when tokens are locked
     * @param user Address of the user
     * @param amount Amount of tokens locked
     * @param lockupEnd When the lockup period ends
     */
    event TokensLocked(address indexed user, uint256 amount, uint256 lockupEnd);

    /**
     * @notice Emitted when tokens are unlocked
     * @param user Address of the user
     * @param amount Amount of tokens unlocked
     */
    event TokensUnlocked(address indexed user, uint256 amount);

    /**
     * @notice Emitted when a donation is made to a charity
     * @param charity Address of the charity
     * @param amount Amount donated
     * @param proposalId ID of the proposal that triggered the donation
     */
    event DonationMade(address indexed charity, uint256 amount, uint256 indexed proposalId);

    /* === Core Functions (MemerCharityDAOCore) === */
    /**
     * @notice Locks tokens to enable voting and earn voting power
     * @param amount Number of tokens to lock
     */
    function lockTokens(uint256 amount) external;

    /**
     * @notice Unlocks tokens after lockup period
     */
    function unlockTokens() external;

    /**
     * @notice Verifies a human using the configured human verification service
     * @param user Address of the user
     * @param verificationData Provider-specific verification data
     */
    function verifyHuman(address user, bytes calldata verificationData) external;

    /**
     * @notice Calculates voting power for an account
     * @param account Address to calculate voting power for
     * @return Calculated voting power
     */
    function getVotingPower(address account) external view returns (uint256);

    /**
     * @notice Approves a charity with verification details
     * @param charityAddress Address of the charity
     * @param ipfsHash Verification document hash
     */
    function approveCharity(address charityAddress, bytes32 ipfsHash) external;

    /**
     * @notice Checks if a charity is approved
     * @param charityAddress Address to verify
     * @return Whether charity is approved
     */
    function isCharityApproved(address charityAddress) external view returns (bool);

    /**
     * @notice Executes a charity donation (called by governance)
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     */
    function executeCharityDonation(address charityAddress, uint256 donationAmount) external;

    /**
     * @notice Marks an IPFS hash as used
     * @param ipfsHash Hash to mark as used
     */
    function markIpfsHashAsUsed(bytes32 ipfsHash) external;

    /**
     * @notice Checks if an IPFS hash has been used
     * @param ipfsHash Hash to check
     * @return Boolean indicating if the hash has been used
     */
    function isIpfsHashUsed(bytes32 ipfsHash) external view returns (bool);

    /**
     * @notice Gets the minimum number of tokens required to lock for voting
     * @return Minimum tokens to vote
     */
    function getMinimumTokensToVote() external view returns (uint256);

    /**
     * @notice Gets the maximum voting power limit
     * @return Maximum voting power
     */
    function getMaximumVotePower() external view returns (uint256);

    /**
     * @notice Gets the current lockup period for tokens
     * @return Lockup period in seconds
     */
    function getLockupPeriod() external view returns (uint256);

    /**
     * @notice Gets a user's current lockup details
     * @param user Address of the user
     * @return UserLockup struct with lockup details
     */
    function getUserLockup(address user) external view returns (UserLockup memory);

    /**
     * @notice Gets charity verification details
     * @param charityAddress Address of the charity
     * @return CharityVerification struct
     */
    function getCharityVerification(address charityAddress) external view returns (CharityVerification memory);

    /**
     * @notice Gets the number of registered users
     * @return Number of users
     */
    function getUserCount() external view returns (uint256);

    /* === Extended Functions (MemerCharityDAOExtended) === */
    /**
     * @notice Gets the voting power distribution across all users
     * @return addresses Array of user addresses
     * @return powers Array of voting powers
     */
    function getVotingPowerDistribution() external view returns (address[] memory addresses, uint256[] memory powers);

    /**
     * @notice Gets donation history for a charity
     * @param charity Address of the charity
     * @return amounts Array of donation amounts
     * @return timestamps Array of donation timestamps
     */
    function getCharityDonationHistory(address charity)
        external
        view
        returns (uint256[] memory amounts, uint256[] memory timestamps);

    /**
     * @notice Calculates projected voting power for a specific action
     * @param account Address to calculate projected voting power for
     * @param additionalTokens Additional tokens to lock (0 if just extending current lockup)
     * @param lockupDuration New lockup duration in seconds
     * @return Projected voting power
     */
    function calculateProjectedVotingPower(address account, uint256 additionalTokens, uint256 lockupDuration)
        external
        view
        returns (uint256);

    /**
     * @notice Gets comprehensive statistics about the DAO
     * @return totalUsers Total number of users
     * @return totalLockedTokens Total tokens locked
     * @return totalDonations Total donations made
     * @return activeProposals Number of active proposals
     */
    function getDAOStatistics()
        external
        view
        returns (uint256 totalUsers, uint256 totalLockedTokens, uint256 totalDonations, uint256 activeProposals);

    /* === Governance Functions (MemerCharityDAOGovernanceSimplified) === */
    /**
     * @notice Proposes a charity donation
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     * @param charityName Name of the charity
     * @param description Brief description of the proposal
     * @param ipfsHash IPFS hash for detailed content
     * @return Proposal ID
     */
    function proposeCharity(
        address charityAddress,
        uint256 donationAmount,
        string calldata charityName,
        string calldata description,
        bytes32 ipfsHash
    ) external returns (uint256);

    /**
     * @notice Cast a vote on a proposal
     * @param proposalId ID of the proposal
     * @param voteType Type of vote (0=Against, 1=For, 2=Abstain)
     */
    function castVote(uint256 proposalId, uint8 voteType) external;

    /**
     * @notice Execute a successful proposal
     * @param proposalId ID of the proposal to execute
     */
    function executeProposal(uint256 proposalId) external;

    /**
     * @notice Gets a specific charity proposal
     * @param proposalId ID of the proposal
     * @return CharityProposal struct
     */
    function getProposal(uint256 proposalId) external view returns (CharityProposal memory);

    /**
     * @notice Gets participation metrics for a proposal
     * @param proposalId ID of the proposal
     * @return ProposalParticipation struct
     */
    function getProposalParticipation(uint256 proposalId) external view returns (ProposalParticipation memory);

    /**
     * @notice Gets the current state of a proposal
     * @param proposalId ID of the proposal
     * @return state Current state of the proposal
     */
    function getProposalState(uint256 proposalId) external view returns (uint8);

    /**
     * @notice Gets the total number of proposals
     * @return Number of proposals
     */
    function getProposalCount() external view returns (uint256);

    /**
     * @notice Calculate required quorum for a proposal
     * @param proposalId ID of the proposal
     * @return quorum Required quorum voting power
     */
    function getQuorum(uint256 proposalId) external view returns (uint256);
}
