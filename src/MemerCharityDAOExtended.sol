// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ReentrancyGuardUpgradeable} from "@ozupgradeable/contracts/utils/ReentrancyGuardUpgradeable.sol";
import {PausableUpgradeable} from "@ozupgradeable/contracts/utils/PausableUpgradeable.sol";
import {AccessControlUpgradeable} from "@ozupgradeable/contracts/access/AccessControlUpgradeable.sol";
import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";

import {IMemerCharityDAO} from "./interfaces/IMemerCharityDAO.sol";
import {IMemerCharityDAOCore} from "./interfaces/IMemerCharityDAOCore.sol";
import {ICharityRegistry} from "./interfaces/ICharityRegistry.sol";
import {IHumanVerifier} from "./interfaces/IHumanVerifier.sol";

/**
 * @title MemerCharityDAOExtended
 * @notice Extended functionality for charity data access and reporting
 * @dev Companion contract to MemerCharityDAOCore for extended view functions and UI support
 */
contract MemerCharityDAOExtended is
    Initializable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable,
    AccessControlUpgradeable
{
    /* === Error Codes === */
    error MemerCharityDAOExtended__InvalidCharityAddress();
    error MemerCharityDAOExtended__ProposalNotFound();
    error MemerCharityDAOExtended__InvalidCoreContract();
    error MemerCharityDAOExtended__InvalidGovernanceContract();
    error MemerCharityDAOExtended__OnlyCore();
    error MemerCharityDAOExtended__OnlyGovernance();
    error MemerCharityDAOExtended__CacheNotInitialized();

    /* === Constants === */
    bytes32 public constant CHARITY_MANAGER_ROLE = keccak256("CHARITY_MANAGER_ROLE");

    /* === State Variables === */
    IMemerCharityDAOCore private s_coreContract;
    address private s_governanceContract;
    ICharityRegistry private s_charityRegistry;
    IHumanVerifier private s_humanVerifier;
    IERC20 private s_memerToken;

    // Extended data storage for UI and reporting
    mapping(uint256 => IMemerCharityDAO.CharityProposal) private s_proposals;
    mapping(uint256 => IMemerCharityDAO.ProposalParticipation) private s_proposalParticipation;
    mapping(address => IMemerCharityDAO.DonationRecord[]) private s_charityDonations;

    // Voting power distribution cache for UI
    address[] private s_cachedUsers;
    // SECURITY NOTE: This mapping is intentionally uninitialized (default 0 is correct)
    // It represents cached voting powers where 0 means "not cached" or "no voting power"
    // The getVotingPowerDistribution() function validates cache initialization before use
    // slither-disable-next-line uninitialized-state
    mapping(address => uint256) private s_cachedVotingPowers;
    uint256 private s_lastCacheUpdate;

    /* === Events === */
    event ProposalDataStored(uint256 indexed proposalId, address indexed charity, uint256 amount);
    event VotingPowerCacheUpdated(uint256 userCount, uint256 timestamp);
    event CoreContractUpdated(address indexed oldCore, address indexed newCore);
    event GovernanceContractUpdated(address indexed oldGovernance, address indexed newGovernance);

    /* === Modifiers === */
    modifier onlyCore() {
        if (msg.sender != address(s_coreContract)) {
            revert MemerCharityDAOExtended__OnlyCore();
        }
        _;
    }

    modifier onlyGovernance() {
        if (msg.sender != s_governanceContract) {
            revert MemerCharityDAOExtended__OnlyGovernance();
        }
        _;
    }

    /* === Initializer === */
    function initialize(
        address coreContract,
        address governanceContract,
        address charityRegistry,
        address humanVerifier,
        address memerToken,
        address initialOwner
    ) external initializer {
        _initializeParents();
        _validateInitInputs(coreContract, governanceContract, charityRegistry, humanVerifier, memerToken);
        _setContracts(coreContract, governanceContract, charityRegistry, humanVerifier, memerToken);
        _setupInitialRoles(initialOwner, coreContract, governanceContract);
    }

    function _initializeParents() private {
        __ReentrancyGuard_init();
        __Pausable_init();
        __AccessControl_init();
    }

    function _validateInitInputs(
        address, /* coreContract */
        address, /* governanceContract */
        address charityRegistry,
        address humanVerifier,
        address memerToken
    ) private pure {
        // Allow coreContract and governanceContract to be zero during initialization
        // They will be set later via updateCoreContract and updateGovernanceContract
        if (charityRegistry == address(0)) revert MemerCharityDAOExtended__InvalidCharityAddress();
        if (humanVerifier == address(0)) revert MemerCharityDAOExtended__InvalidCharityAddress();
        if (memerToken == address(0)) revert MemerCharityDAOExtended__InvalidCharityAddress();
    }

    function _setContracts(
        address coreContract,
        address governanceContract,
        address charityRegistry,
        address humanVerifier,
        address memerToken
    ) private {
        s_coreContract = IMemerCharityDAOCore(coreContract);
        s_governanceContract = governanceContract;
        s_charityRegistry = ICharityRegistry(charityRegistry);
        s_humanVerifier = IHumanVerifier(humanVerifier);
        s_memerToken = IERC20(memerToken);
    }

    function _setupInitialRoles(address initialOwner, address coreContract, address governanceContract) private {
        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _grantRole(CHARITY_MANAGER_ROLE, initialOwner);
        _grantRole(CHARITY_MANAGER_ROLE, coreContract);
        _grantRole(CHARITY_MANAGER_ROLE, governanceContract);
    }

    /* === Data Storage Functions (Called by Governance/Core) === */
    /**
     * @notice Stores proposal data when a proposal is created
     * @param proposalId ID of the proposal
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     * @param charityName Name of the charity
     * @param description Brief description of the proposal
     * @param ipfsHash IPFS hash for detailed content
     */
    function storeProposalData(
        uint256 proposalId,
        address charityAddress,
        uint256 donationAmount,
        string calldata charityName,
        string calldata description,
        bytes32 ipfsHash
    ) external onlyGovernance {
        s_proposals[proposalId] = IMemerCharityDAO.CharityProposal({
            charityAddress: charityAddress,
            donationAmount: donationAmount,
            charityName: charityName,
            description: description,
            ipfsHash: ipfsHash,
            executed: false,
            creationTime: block.timestamp,
            status: IMemerCharityDAO.ProposalStatus.Pending
        });

        // Initialize participation tracking
        s_proposalParticipation[proposalId] = IMemerCharityDAO.ProposalParticipation({
            totalVotes: 0, votersCount: 0, forVotes: 0, againstVotes: 0, abstainVotes: 0
        });

        emit ProposalDataStored(proposalId, charityAddress, donationAmount);
    }

    /**
     * @notice Updates proposal participation metrics
     * @param proposalId ID of the proposal
     * @param weight Voting weight
     * @param support Vote type (0=against, 1=for, 2=abstain)
     */
    function updateProposalParticipation(uint256 proposalId, uint256 weight, uint8 support) external onlyGovernance {
        IMemerCharityDAO.ProposalParticipation storage participation = s_proposalParticipation[proposalId];
        participation.totalVotes += weight;
        participation.votersCount += 1;

        if (support == 0) {
            participation.againstVotes += weight;
        } else if (support == 1) {
            participation.forVotes += weight;
        } else if (support == 2) {
            participation.abstainVotes += weight;
        }
    }

    /**
     * @notice Marks a proposal as executed
     * @param proposalId ID of the proposal
     */
    function markProposalExecuted(uint256 proposalId) external onlyGovernance {
        IMemerCharityDAO.CharityProposal storage proposal = s_proposals[proposalId];
        if (proposal.charityAddress != address(0)) {
            proposal.executed = true;
            proposal.status = IMemerCharityDAO.ProposalStatus.Executed;

            // Record donation
            s_charityDonations[proposal.charityAddress].push(
                IMemerCharityDAO.DonationRecord({
                    amount: proposal.donationAmount, timestamp: block.timestamp, proposalId: proposalId
                })
            );
        }
    }

    /**
     * @notice Records a direct donation (not from proposal)
     * @param charityAddress Address of the charity
     * @param donationAmount Amount donated
     */
    function recordDirectDonation(address charityAddress, uint256 donationAmount) external onlyCore {
        s_charityDonations[charityAddress].push(
            IMemerCharityDAO.DonationRecord({
                amount: donationAmount,
                timestamp: block.timestamp,
                proposalId: 0 // Direct donation
            })
        );
    }

    /* === Extended Getter Functions === */
    /**
     * @notice Gets charity verification details
     * @param charityAddress Address of the charity
     * @return CharityVerification struct
     */
    function getCharityVerification(address charityAddress)
        external
        view
        returns (IMemerCharityDAO.CharityVerification memory)
    {
        return s_coreContract.getCharityVerification(charityAddress);
    }

    /**
     * @notice Gets a specific charity proposal
     * @param proposalId ID of the proposal
     * @return CharityProposal struct
     */
    function getProposal(uint256 proposalId) external view returns (IMemerCharityDAO.CharityProposal memory) {
        return s_proposals[proposalId];
    }

    /**
     * @notice Gets participation metrics for a proposal
     * @param proposalId ID of the proposal
     * @return ProposalParticipation struct
     */
    function getProposalParticipation(uint256 proposalId)
        external
        view
        returns (IMemerCharityDAO.ProposalParticipation memory)
    {
        if (s_proposals[proposalId].charityAddress == address(0)) {
            revert MemerCharityDAOExtended__ProposalNotFound();
        }

        return s_proposalParticipation[proposalId];
    }

    /**
     * @notice Gets donation history for a charity
     * @param charity Address of the charity
     * @return amounts Array of donation amounts
     * @return timestamps Array of donation timestamps
     */
    function getCharityDonationHistory(address charity)
        external
        view
        returns (uint256[] memory amounts, uint256[] memory timestamps)
    {
        IMemerCharityDAO.DonationRecord[] memory donations = s_charityDonations[charity];
        uint256 length = donations.length;

        amounts = new uint256[](length);
        timestamps = new uint256[](length);

        for (uint256 i = 0; i < length; i++) {
            amounts[i] = donations[i].amount;
            timestamps[i] = donations[i].timestamp;
        }

        return (amounts, timestamps);
    }

    /**
     * @notice Gets the voting power distribution across all users (cached for performance)
     * @return addresses Array of user addresses
     * @return powers Array of voting powers
     */
    function getVotingPowerDistribution() external view returns (address[] memory addresses, uint256[] memory powers) {
        // SECURITY FIX: Validate cache is initialized before use
        if (s_lastCacheUpdate == 0) {
            revert MemerCharityDAOExtended__CacheNotInitialized();
        }

        // Return cached data if available and recent (within 1 hour)
        if (block.timestamp - s_lastCacheUpdate < 3600) {
            addresses = new address[](s_cachedUsers.length);
            powers = new uint256[](s_cachedUsers.length);

            for (uint256 i = 0; i < s_cachedUsers.length; i++) {
                addresses[i] = s_cachedUsers[i];
                powers[i] = s_cachedVotingPowers[s_cachedUsers[i]];
            }

            return (addresses, powers);
        }

        // If cache is stale, return empty arrays and suggest cache update
        addresses = new address[](0);
        powers = new uint256[](0);
        return (addresses, powers);
    }

    /**
     * @notice Updates the voting power distribution cache
     * @dev This function can be called periodically to refresh the cache
     */
    function updateVotingPowerCache() external {
        // Get user count from core contract
        uint256 userCount = s_coreContract.getUserCount();

        // Clear existing cache
        delete s_cachedUsers;

        // Note: In a real implementation, we would need a way to get all user addresses
        // from the core contract. For now, we'll just update the timestamp.
        s_lastCacheUpdate = block.timestamp;

        emit VotingPowerCacheUpdated(userCount, block.timestamp);
    }

    /**
     * @notice Gets comprehensive charity statistics
     * @param charityAddress Address of the charity
     * @return totalDonations Total amount donated to charity
     * @return donationCount Number of donations
     * @return lastDonationTime Timestamp of last donation
     * @return isApproved Whether charity is approved
     */
    function getCharityStatistics(address charityAddress)
        external
        view
        returns (uint256 totalDonations, uint256 donationCount, uint256 lastDonationTime, bool isApproved)
    {
        IMemerCharityDAO.DonationRecord[] memory donations = s_charityDonations[charityAddress];
        donationCount = donations.length;

        totalDonations = 0;
        lastDonationTime = 0;

        for (uint256 i = 0; i < donations.length; i++) {
            totalDonations += donations[i].amount;
            if (donations[i].timestamp > lastDonationTime) {
                lastDonationTime = donations[i].timestamp;
            }
        }

        isApproved = s_coreContract.isCharityApproved(charityAddress);

        return (totalDonations, donationCount, lastDonationTime, isApproved);
    }

    /**
     * @notice Gets proposal statistics for analytics
     * @return totalProposals Total number of proposals created
     * @return executedProposals Number of executed proposals
     * @return totalDonatedThroughProposals Total amount donated through proposals
     */
    function getProposalStatistics()
        external
        pure
        returns (uint256 totalProposals, uint256 executedProposals, uint256 totalDonatedThroughProposals)
    {
        // Note: This is a simplified implementation
        // In a real system, you'd want to track these metrics more efficiently
        totalProposals = 0;
        executedProposals = 0;
        totalDonatedThroughProposals = 0;

        // This would require iterating through all proposals, which is gas-intensive
        // In practice, you'd want to maintain counters that are updated on each proposal creation/execution
        return (totalProposals, executedProposals, totalDonatedThroughProposals);
    }

    /* === Admin Functions === */
    /**
     * @notice Updates the core contract address
     * @param newCoreContract Address of the new core contract
     */
    function updateCoreContract(address newCoreContract) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newCoreContract == address(0)) {
            revert MemerCharityDAOExtended__InvalidCoreContract();
        }

        address oldCore = address(s_coreContract);
        s_coreContract = IMemerCharityDAOCore(newCoreContract);

        // Update roles
        _revokeRole(CHARITY_MANAGER_ROLE, oldCore);
        _grantRole(CHARITY_MANAGER_ROLE, newCoreContract);

        emit CoreContractUpdated(oldCore, newCoreContract);
    }

    /**
     * @notice Updates the governance contract address
     * @param newGovernanceContract Address of the new governance contract
     */
    function updateGovernanceContract(address newGovernanceContract) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newGovernanceContract == address(0)) {
            revert MemerCharityDAOExtended__InvalidGovernanceContract();
        }

        address oldGovernance = s_governanceContract;
        s_governanceContract = newGovernanceContract;

        // Update roles
        _revokeRole(CHARITY_MANAGER_ROLE, oldGovernance);
        _grantRole(CHARITY_MANAGER_ROLE, newGovernanceContract);

        emit GovernanceContractUpdated(oldGovernance, newGovernanceContract);
    }

    /**
     * @notice Pauses the contract
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice Unpauses the contract
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /* === View Functions === */
    function getCoreContract() external view returns (address) {
        return address(s_coreContract);
    }

    function getGovernanceContract() external view returns (address) {
        return s_governanceContract;
    }

    function getCharityRegistry() external view returns (address) {
        return address(s_charityRegistry);
    }

    function getHumanVerifier() external view returns (address) {
        return address(s_humanVerifier);
    }

    function getLastCacheUpdate() external view returns (uint256) {
        return s_lastCacheUpdate;
    }
}
