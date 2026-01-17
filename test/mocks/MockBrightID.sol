// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title MockBrightID
 * @dev Mock implementation of BrightID for testing
 */
contract MockBrightID {
    mapping(address => bool) private _verifiedUsers;

    /**
     * @notice Mock implementation of BrightID's verify method
     * @param user Address to verify
     */
    function verify(
        address user,
        uint256,
        /*timestamp*/
        uint8,
        /*v*/
        bytes32,
        /*r*/
        bytes32 /*s*/
    )
        external
    {
        // In the mock, we simply mark the user as verified without checking signatures
        _verifiedUsers[user] = true;
    }

    /**
     * @notice Check if a user is verified
     * @param user Address to check
     * @return Whether the user is verified
     */
    function isVerified(address user) external view returns (bool) {
        return _verifiedUsers[user];
    }

    /**
     * @notice Set verification status for testing
     * @param user Address to set status for
     * @param status Verification status
     */
    function setVerificationStatus(address user, bool status) external {
        _verifiedUsers[user] = status;
    }
}
