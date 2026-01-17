// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IHumanVerifier} from "./interfaces/IHumanVerifier.sol";

/**
 * @title IGitcoinResolver
 * @notice Interface for the Gitcoin Passport resolver
 * @dev Used to interact with the Gitcoin Passport scoring system
 */
interface IGitcoinResolver {
    /**
     * @notice Gets the passport score for an account
     * @param _account Address to get score for
     * @return The passport score
     */
    function getScore(address _account) external view returns (uint256);

    /**
     * @notice Submits a passport for verification
     * @param _account Address of the account
     * @param _signature The verification signature from Gitcoin Passport
     * @return Whether submission was successful
     */
    function submitPassport(address _account, bytes calldata _signature) external returns (bool);
}

/**
 * @title GitcoinPassportVerifier
 * @notice Contract for verifying humans using Gitcoin Passport
 * @dev Integrates with the Gitcoin Passport Scorer API
 */
contract GitcoinPassportVerifier is IHumanVerifier, AccessControl {
    /* === Error Codes === */
    error GitcoinPassportVerifier__NotAuthorized();
    error GitcoinPassportVerifier__SubmissionFailed();
    error GitcoinPassportVerifier__InsufficientScore();
    error GitcoinPassportVerifier__InvalidResolver();
    error GitcoinPassportVerifier__InvalidScore();

    /* === Constants === */
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE");

    /* === State Variables === */
    // Gitcoin Passport integration
    IGitcoinResolver public s_passportResolver;
    uint256 public s_minimumScore;

    // Verification tracking
    mapping(address => bool) private s_isVerified;
    mapping(address => uint256) private s_verificationTime;

    /* === Events === */
    event MinimumScoreUpdated(uint256 newScore);
    event ResolverUpdated(address newResolver);

    /**
     * @notice Constructor
     * @param passportResolver The Gitcoin Passport scorer contract address
     * @param minimumScore The minimum score required for verification
     * @param admin The admin who can manage verifier roles
     */
    constructor(address passportResolver, uint256 minimumScore, address admin) {
        if (passportResolver == address(0)) revert GitcoinPassportVerifier__InvalidResolver();
        if (minimumScore == 0) revert GitcoinPassportVerifier__InvalidScore();

        s_passportResolver = IGitcoinResolver(passportResolver);
        s_minimumScore = minimumScore;

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(VERIFIER_ROLE, admin);
    }

    /**
     * @notice Verify a human using their Gitcoin Passport
     * @param user Address of the user to verify
     * @param signature The verification signature from Gitcoin Passport
     * @return Whether verification was successful
     */
    function verifyHuman(address user, bytes calldata signature)
        external
        override
        onlyRole(VERIFIER_ROLE)
        returns (bool)
    {
        // Submit the passport to the Gitcoin resolver
        bool submitted = s_passportResolver.submitPassport(user, signature);
        if (!submitted) revert GitcoinPassportVerifier__SubmissionFailed();

        // Check if the user's score meets the minimum requirement
        uint256 score = s_passportResolver.getScore(user);
        bool verified = score >= s_minimumScore;

        if (verified) {
            s_isVerified[user] = true;
            s_verificationTime[user] = block.timestamp;
            emit HumanVerified(user, block.timestamp);
        }

        return verified;
    }

    /**
     * @notice Check if a user is verified
     * @param user Address to check
     * @return Whether the user is verified
     */
    function isHumanVerified(address user) external view override returns (bool) {
        return s_isVerified[user];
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
     * @notice Update the minimum score required for verification
     * @param newMinimumScore The new minimum score
     */
    function updateMinimumScore(uint256 newMinimumScore) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newMinimumScore == 0) revert GitcoinPassportVerifier__InvalidScore();
        s_minimumScore = newMinimumScore;
        emit MinimumScoreUpdated(newMinimumScore);
    }

    /**
     * @notice Update the Gitcoin Passport resolver contract
     * @param newResolver The new resolver address
     */
    function updateResolver(address newResolver) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newResolver == address(0)) revert GitcoinPassportVerifier__InvalidResolver();
        s_passportResolver = IGitcoinResolver(newResolver);
        emit ResolverUpdated(newResolver);
    }
}
