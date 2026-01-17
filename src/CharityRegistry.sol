// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ICharityRegistry} from "./interfaces/ICharityRegistry.sol";

/**
 * @title CharityRegistry
 * @notice Registry for charity verification and management
 * @dev Implements the ICharityRegistry interface
 */
contract CharityRegistry is ICharityRegistry, AccessControl, ReentrancyGuard, Pausable {
    /* === Error Codes === */
    error CharityRegistry__InvalidCharityAddress();
    error CharityRegistry__InvalidVerificationHash();
    error CharityRegistry__CharityAlreadyApproved();
    error CharityRegistry__CharityNotApproved();
    error CharityRegistry__InvalidRating();
    error CharityRegistry__InvalidAmount();
    error CharityRegistry__IpfsHashAlreadyUsed();
    error CharityRegistry__InvalidCategory();

    /* === Constants === */
    bytes32 public constant CHARITY_APPROVER_ROLE = keccak256("CHARITY_APPROVER_ROLE");
    bytes32 public constant CHARITY_RATER_ROLE = keccak256("CHARITY_RATER_ROLE");
    bytes32 public constant DONATION_RECORDER_ROLE = keccak256("DONATION_RECORDER_ROLE");

    uint8 public constant MAX_RATING = 100;
    uint256 public constant MAX_CATEGORY_LENGTH = 50;

    /* === State Variables === */
    // Charity verification mapping
    mapping(address => CharityVerification) private s_charityVerifications;

    // Charity donation history
    struct DonationRecord {
        uint256 amount;
        uint256 timestamp;
    }

    mapping(address => DonationRecord[]) private s_charityDonations;

    // Tracking for approved charities
    address[] private s_approvedCharities;

    // Category tracking
    mapping(string => address[]) private s_categorizedCharities;
    string[] private s_categories;

    // IPFS hash tracking
    mapping(bytes32 => bool) private s_usedIpfsHashes;

    /* === Constructor === */
    constructor(address initialAdmin, address charityApprover, address charityRater, address donationRecorder) {
        // Setup access control
        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
        _grantRole(CHARITY_APPROVER_ROLE, charityApprover);
        _grantRole(CHARITY_RATER_ROLE, charityRater);
        _grantRole(DONATION_RECORDER_ROLE, donationRecorder);
    }

    /* === External Functions === */
    /**
     * @notice Approves a charity with verification details
     * @param charityAddress Address of the charity
     * @param verificationHash IPFS hash for verification documents
     * @param category Charity category
     * @param initialRating Initial rating for the charity
     */
    function approveCharity(
        address charityAddress,
        bytes32 verificationHash,
        string calldata category,
        uint8 initialRating
    ) external override onlyRole(CHARITY_APPROVER_ROLE) whenNotPaused nonReentrant {
        // Validate inputs
        if (charityAddress == address(0)) {
            revert CharityRegistry__InvalidCharityAddress();
        }
        if (verificationHash == bytes32(0)) {
            revert CharityRegistry__InvalidVerificationHash();
        }
        if (s_usedIpfsHashes[verificationHash]) {
            revert CharityRegistry__IpfsHashAlreadyUsed();
        }
        if (s_charityVerifications[charityAddress].isApproved) {
            revert CharityRegistry__CharityAlreadyApproved();
        }
        if (initialRating > MAX_RATING) {
            revert CharityRegistry__InvalidRating();
        }
        if (bytes(category).length == 0 || bytes(category).length > MAX_CATEGORY_LENGTH) {
            revert CharityRegistry__InvalidCategory();
        }

        // Create verification record
        s_charityVerifications[charityAddress] = CharityVerification({
            isApproved: true,
            approvalTimestamp: block.timestamp,
            totalDonationsReceived: 0,
            verificationHash: verificationHash,
            category: category,
            rating: initialRating
        });

        // Add to approved charities list
        s_approvedCharities.push(charityAddress);

        // Add to category mapping
        _addCharityToCategory(charityAddress, category);

        // Mark IPFS hash as used
        s_usedIpfsHashes[verificationHash] = true;

        emit CharityVerificationUpdated(charityAddress, true, verificationHash);
    }

    /**
     * @notice Revokes approval for a charity
     * @param charityAddress Address of the charity
     */
    function revokeCharityApproval(address charityAddress)
        external
        override
        onlyRole(CHARITY_APPROVER_ROLE)
        whenNotPaused
        nonReentrant
    {
        if (!s_charityVerifications[charityAddress].isApproved) {
            revert CharityRegistry__CharityNotApproved();
        }

        // Get current verification details
        CharityVerification storage verification = s_charityVerifications[charityAddress];

        // Update approval status
        verification.isApproved = false;

        // Remove from approved charities list
        _removeFromApprovedCharities(charityAddress);

        // Remove from category mapping
        _removeCharityFromCategory(charityAddress, verification.category);

        emit CharityVerificationUpdated(charityAddress, false, verification.verificationHash);
    }

    /**
     * @notice Updates a charity's rating
     * @param charityAddress Address of the charity
     * @param newRating New rating for the charity
     */
    function updateCharityRating(address charityAddress, uint8 newRating)
        external
        override
        onlyRole(CHARITY_RATER_ROLE)
        whenNotPaused
    {
        if (!s_charityVerifications[charityAddress].isApproved) {
            revert CharityRegistry__CharityNotApproved();
        }
        if (newRating > MAX_RATING) {
            revert CharityRegistry__InvalidRating();
        }

        s_charityVerifications[charityAddress].rating = newRating;

        emit CharityRatingUpdated(charityAddress, newRating);
    }

    /**
     * @notice Records a donation to a charity
     * @param charityAddress Address of the charity
     * @param amount Amount of the donation
     */
    function recordDonation(address charityAddress, uint256 amount)
        external
        override
        onlyRole(DONATION_RECORDER_ROLE)
        whenNotPaused
        nonReentrant
    {
        if (!s_charityVerifications[charityAddress].isApproved) {
            revert CharityRegistry__CharityNotApproved();
        }
        if (amount == 0) {
            revert CharityRegistry__InvalidAmount();
        }

        // Update total donations received
        s_charityVerifications[charityAddress].totalDonationsReceived += amount;

        // Add donation record
        s_charityDonations[charityAddress].push(DonationRecord({amount: amount, timestamp: block.timestamp}));

        emit CharityDonationReceived(charityAddress, amount);
    }

    /**
     * @notice Pauses the registry
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice Unpauses the registry
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /* === View Functions === */
    /**
     * @notice Checks if a charity is approved
     * @param charityAddress Address to verify
     * @return Whether charity is approved
     */
    function isCharityApproved(address charityAddress) external view override returns (bool) {
        return s_charityVerifications[charityAddress].isApproved;
    }

    /**
     * @notice Gets a charity's verification details
     * @param charityAddress Address of the charity
     * @return Charity verification details
     */
    function getCharityVerification(address charityAddress)
        external
        view
        override
        returns (CharityVerification memory)
    {
        return s_charityVerifications[charityAddress];
    }

    /**
     * @notice Gets a charity's donation history
     * @param charityAddress Address of the charity
     * @return amounts Array of donation amounts
     * @return timestamps Array of donation timestamps
     */
    function getCharityDonationHistory(address charityAddress)
        external
        view
        override
        returns (uint256[] memory amounts, uint256[] memory timestamps)
    {
        DonationRecord[] memory donations = s_charityDonations[charityAddress];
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
     * @notice Gets all approved charities
     * @return Array of approved charity addresses
     */
    function getApprovedCharities() external view override returns (address[] memory) {
        return s_approvedCharities;
    }

    /**
     * @notice Gets charities by category
     * @param category Category to filter by
     * @return Array of charity addresses in the specified category
     */
    function getCharitiesByCategory(string calldata category) external view override returns (address[] memory) {
        return s_categorizedCharities[category];
    }

    /**
     * @notice Gets top rated charities
     * @param count Number of charities to return
     * @return Array of top rated charity addresses
     */
    function getTopRatedCharities(uint256 count) external view override returns (address[] memory) {
        // Create a memory array of all approved charities with their ratings
        uint256 approvedCount = s_approvedCharities.length;
        address[] memory result = new address[](count < approvedCount ? count : approvedCount);

        if (approvedCount == 0 || count == 0) {
            return new address[](0);
        }

        // Create temporary arrays for sorting
        address[] memory charities = new address[](approvedCount);
        uint8[] memory ratings = new uint8[](approvedCount);

        // Fill arrays with data
        for (uint256 i = 0; i < approvedCount; i++) {
            address charity = s_approvedCharities[i];
            charities[i] = charity;
            ratings[i] = s_charityVerifications[charity].rating;
        }

        // Simple selection sort to find top rated charities
        // This is O(n²) but acceptable for small n and view function
        for (uint256 i = 0; i < result.length; i++) {
            uint256 maxIndex = 0;
            uint8 maxRating = 0;

            for (uint256 j = 0; j < approvedCount; j++) {
                if (ratings[j] > maxRating) {
                    maxRating = ratings[j];
                    maxIndex = j;
                }
            }

            // Add to result and "remove" from consideration
            result[i] = charities[maxIndex];
            ratings[maxIndex] = 0;
        }

        return result;
    }

    /**
     * @notice Gets all available categories
     * @return Array of category strings
     */
    function getCategories() external view returns (string[] memory) {
        return s_categories;
    }

    /**
     * @notice Checks if an IPFS hash has been used
     * @param ipfsHash Hash to check
     * @return Boolean indicating if the hash has been used
     */
    function isIpfsHashUsed(bytes32 ipfsHash) external view returns (bool) {
        return s_usedIpfsHashes[ipfsHash];
    }

    /* === Internal Functions === */
    /**
     * @dev Adds a charity to a category
     * @param charityAddress Address of the charity
     * @param category Category to add the charity to
     */
    function _addCharityToCategory(address charityAddress, string memory category) internal {
        // Check if category exists using simple string comparison
        bool categoryExists = false;
        for (uint256 i = 0; i < s_categories.length; i++) {
            if (keccak256(bytes(s_categories[i])) == keccak256(bytes(category))) {
                categoryExists = true;
                break;
            }
        }

        // Add new category if it doesn't exist
        if (!categoryExists) {
            s_categories.push(category);
        }

        // Add charity to category
        s_categorizedCharities[category].push(charityAddress);
    }

    /**
     * @dev Removes a charity from a category
     * @param charityAddress Address of the charity
     * @param category Category to remove the charity from
     */
    function _removeCharityFromCategory(address charityAddress, string memory category) internal {
        address[] storage charities = s_categorizedCharities[category];

        for (uint256 i = 0; i < charities.length; i++) {
            if (charities[i] == charityAddress) {
                // Replace with the last element and pop
                charities[i] = charities[charities.length - 1];
                charities.pop();
                break;
            }
        }
    }

    /**
     * @dev Removes a charity from the approved charities list
     * @param charityAddress Address of the charity to remove
     */
    function _removeFromApprovedCharities(address charityAddress) internal {
        for (uint256 i = 0; i < s_approvedCharities.length; i++) {
            if (s_approvedCharities[i] == charityAddress) {
                // Replace with the last element and pop
                s_approvedCharities[i] = s_approvedCharities[s_approvedCharities.length - 1];
                s_approvedCharities.pop();
                break;
            }
        }
    }
}
