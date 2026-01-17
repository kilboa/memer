// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IHumanVerifier} from "../../src/interfaces/IHumanVerifier.sol";

/**
 * @title MockGitcoinPassportVerifier
 * @dev Mock implementation of GitcoinPassportVerifier for testing
 */
contract MockGitcoinPassportVerifier is IHumanVerifier {
    mapping(address => bool) private s_verifiedUsers;
    mapping(address => uint256) private s_verificationTime;

    /**
     * @notice Verify a human using their Gitcoin Passport
     * @param user Address of the user to verify
     * @return Whether verification was successful
     */
    function verifyHuman(
        address user,
        bytes calldata /* verificationData */
    )
        external
        override
        returns (bool)
    {
        // In the mock, we simply mark the user as verified without checking signatures
        s_verifiedUsers[user] = true;
        s_verificationTime[user] = block.timestamp;

        emit HumanVerified(user, block.timestamp);
        return true;
    }

    /**
     * @notice Check if a user is verified
     * @param user Address to check
     * @return Whether the user is verified
     */
    function isHumanVerified(address user) external view override returns (bool) {
        return s_verifiedUsers[user];
    }

    /**
     * @notice Get the timestamp of verification
     * @param user Address to check
     * @return Timestamp of verification, 0 if not verified
     */
    function getVerificationTime(address user) external view override returns (uint256) {
        return s_verificationTime[user];
    }

    /**
     * @notice Set verification status for testing
     * @param user Address to set status for
     * @param status Verification status
     */
    function setVerificationStatus(address user, bool status) external {
        s_verifiedUsers[user] = status;
        if (status) {
            s_verificationTime[user] = block.timestamp;
        } else {
            s_verificationTime[user] = 0;
        }
    }
}
