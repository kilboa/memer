// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {SafeERC20, IERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Pausable} from "openzeppelin-contracts/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title MemerCharityVault
 * @notice Secure vault for managing and distributing charitable donations
 */
contract MemerCharityVault is Pausable, AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /* === Error Codes === */
    error MemerCharityVault__InvalidDonationAmount();
    error MemerCharityVault__InvalidCharityAddress();
    error MemerCharityVault__CharityNotApproved();
    error MemerCharityVault__InsufficientAllocation();
    error MemerCharityVault__AllocationExceedsMaximum();
    error MemerCharityVault__DonationProcessingFailed();
    error MemerCharityVault__DonationAlreadyProcessed();
    error MemerCharityVault__NoMatchingDonationRecordFound();
    error MemerCharityVault__DuplicateDonation();

    /* === Constants === */
    bytes32 public constant DONATION_MANAGER_ROLE = keccak256("DONATION_MANAGER_ROLE");
    bytes32 public constant CHARITY_APPROVER_ROLE = keccak256("CHARITY_APPROVER_ROLE");

    uint256 public constant MAX_DONATION_PERCENTAGE = 1000; // 10%
    uint256 public constant MAX_CHARITY_ALLOCATION_PERCENTAGE = 5000; // 50%

    /* === State Variables === */
    IERC20 private immutable s_memerToken;

    // Donation tracking
    uint256 private s_totalDonationsReceived;
    uint256 private s_totalDonationsDistributed;
    address private s_donationMatcher;

    /* === Structs === */
    struct DonationRecord {
        address charity;
        uint256 amount;
        uint256 timestamp;
        bytes32 transactionProofHash;
        bool processed;
    }

    mapping(bytes32 => DonationRecord) private s_donationRecords;
    bytes32[] private s_donationKeys; // Stores keys for iterable donation records

    struct CharityAllocation {
        address charityAddress;
        uint256 allocatedAmount;
        uint256 processedAmount;
        bool isApproved;
    }

    mapping(address => CharityAllocation) private s_charityAllocations;

    /* === Events === */
    event DonationReceived(address indexed donor, address indexed charity, uint256 amount, bytes32 proofHash);
    event CharityAllocated(address indexed charity, uint256 allocatedAmount);
    event DonationProcessed(address indexed charity, uint256 amount, bytes32 proofHash);
    event CharityAllocationUpdated(address indexed charity, uint256 newAllocatedAmount);

    /* === Constructor === */
    constructor(address _memerToken, address initialAdmin, address donationManager, address charityApprover) {
        // Validate inputs
        if (_memerToken == address(0)) {
            revert MemerCharityVault__InvalidCharityAddress();
        }
        if (initialAdmin == address(0)) {
            revert MemerCharityVault__InvalidCharityAddress();
        }

        // Set token
        s_memerToken = IERC20(_memerToken);

        // Setup access control
        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
        _grantRole(DONATION_MANAGER_ROLE, donationManager);
        _grantRole(CHARITY_APPROVER_ROLE, charityApprover);
    }

    /* === Donation Management Functions === */
    function setDonationMatcher(address donationMatcher) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (donationMatcher == address(0)) {
            revert MemerCharityVault__InvalidCharityAddress();
        }
        s_donationMatcher = donationMatcher;
    }

    function processDonation(address charity, uint256 amount, bytes32 proofHash)
        external
        onlyRole(DONATION_MANAGER_ROLE)
        whenNotPaused
        nonReentrant
    {
        bool recordFound = false;

        for (uint256 i = 0; i < s_donationKeys.length; i++) {
            bytes32 key = s_donationKeys[i];
            DonationRecord storage record = s_donationRecords[key];

            if (
                record.charity == charity && _approximateAmountMatch(record.amount, amount)
                    && _similarProofHash(record.transactionProofHash, proofHash)
            ) {
                if (record.processed) {
                    revert MemerCharityVault__DonationAlreadyProcessed();
                }

                recordFound = true;

                // Update state to mark the donation as processed
                record.processed = true;

                // Optional: Delete the donation record after processing
                s_donationKeys[i] = s_donationKeys[s_donationKeys.length - 1]; // Replace with the last key
                s_donationKeys.pop(); // Remove the last key
                delete s_donationRecords[key]; // Delete from the mapping

                break; // Exit loop after processing
            }
        }

        if (!recordFound) {
            revert MemerCharityVault__NoMatchingDonationRecordFound();
        }

        CharityAllocation storage allocation = s_charityAllocations[charity];

        // Validate charity and allocation
        if (!allocation.isApproved) {
            revert MemerCharityVault__CharityNotApproved();
        }
        if (allocation.processedAmount + amount > allocation.allocatedAmount) {
            revert MemerCharityVault__InsufficientAllocation();
        }

        // Ensure sufficient balance
        uint256 vaultBalance = s_memerToken.balanceOf(address(this));
        if (vaultBalance < amount) {
            revert MemerCharityVault__DonationProcessingFailed();
        }

        // EFFECTS: Update state BEFORE external calls (reentrancy protection)
        allocation.processedAmount += amount;
        s_totalDonationsDistributed += amount;

        // INTERACTIONS: External calls LAST
        bool transferSuccess = s_memerToken.transfer(charity, amount);
        if (!transferSuccess) {
            revert MemerCharityVault__DonationProcessingFailed();
        }

        emit DonationProcessed(charity, amount, proofHash);
    }

    function allocateCharityFunds(address charity, uint256 amount)
        external
        onlyRole(CHARITY_APPROVER_ROLE)
        whenNotPaused
        nonReentrant
    {
        if (amount == 0) {
            revert MemerCharityVault__InvalidDonationAmount();
        }
        if (amount > (s_totalDonationsReceived * MAX_CHARITY_ALLOCATION_PERCENTAGE) / 10000) {
            revert MemerCharityVault__AllocationExceedsMaximum();
        }

        CharityAllocation storage allocation = s_charityAllocations[charity];
        allocation.charityAddress = charity;
        allocation.allocatedAmount = amount;
        allocation.isApproved = true;

        emit CharityAllocated(charity, amount);
    }

    function receiveDonation(address donor, address charity, uint256 amount, bytes32 proofHash)
        external
        onlyRole(DONATION_MANAGER_ROLE)
        whenNotPaused
    {
        if (amount == 0) {
            revert MemerCharityVault__InvalidDonationAmount();
        }

        bytes32 donationKey = keccak256(abi.encode(donor, charity, amount, proofHash, block.timestamp));

        // Ensure the donation doesn't already exist
        if (s_donationRecords[donationKey].timestamp != 0) {
            revert MemerCharityVault__DuplicateDonation();
        }

        // Record the donation
        s_donationRecords[donationKey] = DonationRecord({
            charity: charity,
            amount: amount,
            timestamp: block.timestamp,
            transactionProofHash: proofHash,
            processed: false
        });

        // Add the key to the iterable array
        s_donationKeys.push(donationKey);

        // Update total donations
        s_totalDonationsReceived += amount;

        emit DonationReceived(donor, charity, amount, proofHash);
    }

    // Helper function for approximate amount matching
    function _approximateAmountMatch(uint256 recordedAmount, uint256 processedAmount) private pure returns (bool) {
        // Allow a small percentage deviation (e.g., ±1%)
        uint256 tolerance = recordedAmount / 100; // 1% tolerance
        return (processedAmount >= recordedAmount - tolerance && processedAmount <= recordedAmount + tolerance);
    }

    // Helper function for flexible proof hash comparison
    function _similarProofHash(bytes32 recordedHash, bytes32 processedHash) private pure returns (bool) {
        // Option 1: Exact match
        if (recordedHash == processedHash) return true;

        // Option 2: Partial matching (example: first 16 bytes)
        return bytes16(recordedHash) == bytes16(processedHash);
    }

    /* === Getter Functions === */
    /**
     * @notice Retrieves total donations received
     * @return Total amount of donations received
     */
    function getTotalDonationsReceived() external view returns (uint256) {
        return s_totalDonationsReceived;
    }

    /**
     * @notice Retrieves total donations distributed
     * @return Total amount of donations distributed
     */
    function getTotalDonationsDistributed() external view returns (uint256) {
        return s_totalDonationsDistributed;
    }

    /**
     * @notice Retrieves charity allocation details
     * @param charity Address of the charity
     * @return CharityAllocation struct
     */
    function getCharityAllocation(address charity) external view returns (CharityAllocation memory) {
        return s_charityAllocations[charity];
    }

    /**
     * @notice Checks if a charity is approved for donations
     * @param charity Address of the charity
     * @return Boolean indicating approval status
     */
    function isCharityApproved(address charity) external view returns (bool) {
        return s_charityAllocations[charity].isApproved;
    }

    /* === Utility Functions === */
    /**
     * @notice Allows pausing of donation activities in emergency
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice Allows resuming of donation activities
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    function getDonationMatcher() external view returns (address) {
        return s_donationMatcher;
    }

    /**
     * @notice Checks if the charity system is currently paused
     * @return Boolean indicating whether charity donations are paused
     */
    function isCharityPaused() external view returns (bool) {
        return paused();
    }

    /**
     * @notice Processes accumulated funds for donation
     * @dev Called by the donation matcher to forward accumulated funds
     */
    function donateAccumulatedFunds() external {
        // This function is called by the donation matcher to forward accumulated funds
        // The funds are already in the vault, so we just need to acknowledge receipt
        // In a future implementation, this could distribute funds to charities based on allocation
    }
}
