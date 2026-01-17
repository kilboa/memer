// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ICharityRegistry} from "../../src/interfaces/ICharityRegistry.sol";

/**
 * @title MockCharityRegistry
 * @dev Mock implementation of CharityRegistry for testing
 */
contract MockCharityRegistry is ICharityRegistry {
    mapping(address => CharityVerification) private s_charityVerifications;
    mapping(address => DonationRecord[]) private s_charityDonations;
    mapping(bytes32 => bool) private s_usedIpfsHashes;
    address[] private s_approvedCharities;
    mapping(string => address[]) private s_categorizedCharities;

    struct DonationRecord {
        uint256 amount;
        uint256 timestamp;
    }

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
    ) external override {
        // Store verification details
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
        s_categorizedCharities[category].push(charityAddress);

        // Mark IPFS hash as used
        s_usedIpfsHashes[verificationHash] = true;

        emit CharityVerificationUpdated(charityAddress, true, verificationHash);
    }

    /**
     * @notice Revokes approval for a charity
     * @param charityAddress Address of the charity
     */
    function revokeCharityApproval(address charityAddress) external override {
        CharityVerification storage verification = s_charityVerifications[charityAddress];
        verification.isApproved = false;

        // Remove from approved charities list
        for (uint256 i = 0; i < s_approvedCharities.length; i++) {
            if (s_approvedCharities[i] == charityAddress) {
                s_approvedCharities[i] = s_approvedCharities[s_approvedCharities.length - 1];
                s_approvedCharities.pop();
                break;
            }
        }

        // Remove from category mapping
        string memory category = verification.category;
        address[] storage charities = s_categorizedCharities[category];
        for (uint256 i = 0; i < charities.length; i++) {
            if (charities[i] == charityAddress) {
                charities[i] = charities[charities.length - 1];
                charities.pop();
                break;
            }
        }

        emit CharityVerificationUpdated(charityAddress, false, verification.verificationHash);
    }

    /**
     * @notice Updates a charity's rating
     * @param charityAddress Address of the charity
     * @param newRating New rating for the charity
     */
    function updateCharityRating(address charityAddress, uint8 newRating) external override {
        s_charityVerifications[charityAddress].rating = newRating;
        emit CharityRatingUpdated(charityAddress, newRating);
    }

    /**
     * @notice Records a donation to a charity
     * @param charityAddress Address of the charity
     * @param amount Amount of the donation
     */
    function recordDonation(address charityAddress, uint256 amount) external override {
        // Update total donations received
        s_charityVerifications[charityAddress].totalDonationsReceived += amount;

        // Add donation record
        s_charityDonations[charityAddress].push(DonationRecord({amount: amount, timestamp: block.timestamp}));

        emit CharityDonationReceived(charityAddress, amount);
    }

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
        uint256 approvedCount = s_approvedCharities.length;
        uint256 resultCount = count < approvedCount ? count : approvedCount;
        address[] memory result = new address[](resultCount);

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
        for (uint256 i = 0; i < resultCount; i++) {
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
}
