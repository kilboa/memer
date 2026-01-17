// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IHumanVerifier
 * @notice Interface for human verification services
 * @dev Abstraction layer for different human verification providers
 */
interface IHumanVerifier {
    /**
     * @notice Emitted when a human is verified
     * @param user Address of the verified user
     * @param timestamp When the verification occurred
     */
    event HumanVerified(address indexed user, uint256 timestamp);

    /**
     * @notice Verifies a human using provider-specific verification data
     * @param user Address of the user to verify
     * @param verificationData Provider-specific verification data
     * @return Whether verification was successful
     */
    function verifyHuman(address user, bytes calldata verificationData) external returns (bool);

    /**
     * @notice Checks if a user is verified as human
     * @param user Address to check
     * @return Whether the user is verified
     */
    function isHumanVerified(address user) external view returns (bool);

    /**
     * @notice Gets the timestamp of verification
     * @param user Address to check
     * @return Timestamp of verification, 0 if not verified
     */
    function getVerificationTime(address user) external view returns (uint256);
}
