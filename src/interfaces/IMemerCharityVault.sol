// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMemerCharityVault
 * @notice Interface for the MemerCharityVault contract
 * @dev Defines the core interaction points for the Memer Charity Donation Vault
 */
interface IMemerCharityVault {
    /**
     * @dev Processes accumulated funds for a specific charity
     * @notice Transfers accumulated charity donations to the specified charity address
     */
    function donateAccumulatedFunds() external;

    /**
     * @dev Checks if the charity system is currently paused
     * @return Boolean indicating whether charity donations are paused
     */
    function isCharityPaused() external view returns (bool);

    /**
     * @dev Checks if a specific charity is approved for receiving donations
     * @param charity Address of the charity to check
     * @return Boolean indicating whether the charity is approved
     */
    function isCharityApproved(address charity) external view returns (bool);
}
