// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title ICharityRegistry
 * @notice Interface for the CharityRegistry contract
 * @dev Defines the interface for charity verification and management
 */
interface ICharityRegistry {
    /* === Structs === */
    /**
     * @notice Charity verification details
     * @param isApproved Whether the charity is approved
     * @param approvalTimestamp When the charity was approved
     * @param totalDonationsReceived Total donations received by the charity
     * @param verificationHash IPFS hash for verification documents
     * @param category Charity category (e.g., education, healthcare)
     * @param rating Charity rating (0-100)
     */
    struct CharityVerification {
        bool isApproved;
        uint256 approvalTimestamp;
        uint256 totalDonationsReceived;
        bytes32 verificationHash;
        string category;
        uint8 rating;
    }

    /* === Events === */
    /**
     * @notice Emitted when a charity's verification status is updated
     * @param charityAddress Address of the charity
     * @param isApproved Whether the charity is approved
     * @param verificationHash IPFS hash for verification documents
     */
    event CharityVerificationUpdated(address indexed charityAddress, bool isApproved, bytes32 verificationHash);

    /**
     * @notice Emitted when a charity receives a donation
     * @param charityAddress Address of the charity
     * @param amount Amount of the donation
     */
    event CharityDonationReceived(address indexed charityAddress, uint256 amount);

    /**
     * @notice Emitted when a charity's rating is updated
     * @param charityAddress Address of the charity
     * @param newRating New rating for the charity
     */
    event CharityRatingUpdated(address indexed charityAddress, uint8 newRating);

    /* === Functions === */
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
    ) external;

    /**
     * @notice Revokes approval for a charity
     * @param charityAddress Address of the charity
     */
    function revokeCharityApproval(address charityAddress) external;

    /**
     * @notice Updates a charity's rating
     * @param charityAddress Address of the charity
     * @param newRating New rating for the charity
     */
    function updateCharityRating(address charityAddress, uint8 newRating) external;

    /**
     * @notice Records a donation to a charity
     * @param charityAddress Address of the charity
     * @param amount Amount of the donation
     */
    function recordDonation(address charityAddress, uint256 amount) external;

    /**
     * @notice Checks if a charity is approved
     * @param charityAddress Address to verify
     * @return Whether charity is approved
     */
    function isCharityApproved(address charityAddress) external view returns (bool);

    /**
     * @notice Gets a charity's verification details
     * @param charityAddress Address of the charity
     * @return Charity verification details
     */
    function getCharityVerification(address charityAddress) external view returns (CharityVerification memory);

    /**
     * @notice Gets a charity's donation history
     * @param charityAddress Address of the charity
     * @return amounts Array of donation amounts
     * @return timestamps Array of donation timestamps
     */
    function getCharityDonationHistory(address charityAddress)
        external
        view
        returns (uint256[] memory amounts, uint256[] memory timestamps);

    /**
     * @notice Gets all approved charities
     * @return Array of approved charity addresses
     */
    function getApprovedCharities() external view returns (address[] memory);

    /**
     * @notice Gets charities by category
     * @param category Category to filter by
     * @return Array of charity addresses in the specified category
     */
    function getCharitiesByCategory(string calldata category) external view returns (address[] memory);

    /**
     * @notice Gets top rated charities
     * @param count Number of charities to return
     * @return Array of top rated charity addresses
     */
    function getTopRatedCharities(uint256 count) external view returns (address[] memory);
}
