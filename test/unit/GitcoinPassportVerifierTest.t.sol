// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {GitcoinPassportVerifier} from "../../src/GitcoinPassportVerifier.sol";

/**
 * @title GitcoinPassportVerifierTest
 * @dev Comprehensive tests for the GitcoinPassportVerifier contract
 */
contract GitcoinPassportVerifierTest is Test {
    // Mock addresses
    address private constant ADMIN = address(0x1);
    address private constant VERIFIER = address(0x2);
    address private constant USER = address(0x3);
    address private constant NON_ADMIN = address(0x4);
    address private constant NEW_RESOLVER = address(0x5);

    // Test variables
    GitcoinPassportVerifier private verifier;
    MockGitcoinResolver private resolver;

    // Test parameters
    uint256 private constant MINIMUM_SCORE = 15;
    uint256 private constant NEW_MINIMUM_SCORE = 20;
    uint256 private constant USER_SCORE = 25;
    uint256 private constant LOW_SCORE = 10;
    bytes private constant MOCK_SIGNATURE = "mock_signature";

    function setUp() public {
        // Deploy mock resolver
        resolver = new MockGitcoinResolver();
        resolver.setScore(USER, USER_SCORE);

        // Start acting as ADMIN for all subsequent calls
        vm.startPrank(ADMIN);

        // Deploy GitcoinPassportVerifier
        verifier = new GitcoinPassportVerifier(address(resolver), MINIMUM_SCORE, ADMIN);

        // Grant verifier role to VERIFIER
        verifier.grantRole(verifier.VERIFIER_ROLE(), VERIFIER);

        // Stop acting as ADMIN
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function testConstructor() public view {
        // Verify state variables
        assertEq(address(verifier.s_passportResolver()), address(resolver), "Resolver address mismatch");
        assertEq(verifier.s_minimumScore(), MINIMUM_SCORE, "Minimum score mismatch");

        // Verify roles
        assertTrue(verifier.hasRole(verifier.DEFAULT_ADMIN_ROLE(), ADMIN), "Admin role not granted");
        assertTrue(verifier.hasRole(verifier.VERIFIER_ROLE(), ADMIN), "Admin should have verifier role");
        assertTrue(verifier.hasRole(verifier.VERIFIER_ROLE(), VERIFIER), "Verifier role not granted");
    }

    function testConstructorRevertInvalidResolver() public {
        // Try to deploy with zero resolver address
        vm.expectRevert(GitcoinPassportVerifier.GitcoinPassportVerifier__InvalidResolver.selector);
        new GitcoinPassportVerifier(address(0), MINIMUM_SCORE, ADMIN);
    }

    function testConstructorRevertInvalidScore() public {
        // Try to deploy with zero minimum score
        vm.expectRevert(GitcoinPassportVerifier.GitcoinPassportVerifier__InvalidScore.selector);
        new GitcoinPassportVerifier(address(resolver), 0, ADMIN);
    }

    /*//////////////////////////////////////////////////////////////
                        VERIFY HUMAN TESTS
    //////////////////////////////////////////////////////////////*/

    function testVerifyHuman() public {
        // Set up resolver to return success for submission
        resolver.setSubmitSuccess(true);

        // Verify a human with sufficient score
        vm.prank(VERIFIER);
        bool success = verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Verify result
        assertTrue(success, "Verification should succeed");
        assertTrue(verifier.isHumanVerified(USER), "User should be verified");
        assertTrue(verifier.getVerificationTime(USER) > 0, "Verification time should be set");

        // Verify the resolver was called with correct parameters
        (address calledUser, bytes memory calledSignature) = resolver.getLastSubmitPassportCall();
        assertEq(calledUser, USER, "User address mismatch in resolver call");
        assertEq(calledSignature, MOCK_SIGNATURE, "Signature mismatch in resolver call");
    }

    function testVerifyHumanWithLowScore() public {
        // Set up resolver to return success for submission but low score
        resolver.setSubmitSuccess(true);
        resolver.setScore(USER, LOW_SCORE);

        // Verify a human with insufficient score
        vm.prank(VERIFIER);
        bool success = verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Verify result
        assertFalse(success, "Verification should fail due to low score");
        assertFalse(verifier.isHumanVerified(USER), "User should not be verified");
        assertEq(verifier.getVerificationTime(USER), 0, "Verification time should be zero");
    }

    function testVerifyHumanRevertNotVerifier() public {
        // Try to verify a human as non-verifier
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        verifier.verifyHuman(USER, MOCK_SIGNATURE);
    }

    function testVerifyHumanRevertSubmissionFailed() public {
        // Set up resolver to return failure for submission
        resolver.setSubmitSuccess(false);

        // Try to verify a human with failed submission
        vm.prank(VERIFIER);
        vm.expectRevert(GitcoinPassportVerifier.GitcoinPassportVerifier__SubmissionFailed.selector);
        verifier.verifyHuman(USER, MOCK_SIGNATURE);
    }

    /*//////////////////////////////////////////////////////////////
                        VIEW FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    function testIsHumanVerified() public {
        // Initially user is not verified
        assertFalse(verifier.isHumanVerified(USER), "User should not be verified initially");

        // Verify the user
        resolver.setSubmitSuccess(true);
        vm.prank(VERIFIER);
        verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Now user should be verified
        assertTrue(verifier.isHumanVerified(USER), "User should be verified after verification");
    }

    function testGetVerificationTime() public {
        // Initially verification time is zero
        assertEq(verifier.getVerificationTime(USER), 0, "Verification time should be zero initially");

        // Verify the user
        resolver.setSubmitSuccess(true);
        vm.prank(VERIFIER);
        verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Now verification time should be set
        assertTrue(verifier.getVerificationTime(USER) > 0, "Verification time should be set after verification");
        assertEq(verifier.getVerificationTime(USER), block.timestamp, "Verification time should match block timestamp");
    }

    /*//////////////////////////////////////////////////////////////
                        ADMIN FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    function testUpdateMinimumScore() public {
        // Update minimum score
        vm.prank(ADMIN);
        verifier.updateMinimumScore(NEW_MINIMUM_SCORE);

        // Verify minimum score is updated
        assertEq(verifier.s_minimumScore(), NEW_MINIMUM_SCORE, "Minimum score should be updated");
    }

    function testUpdateMinimumScoreRevertNotAdmin() public {
        // Try to update minimum score as non-admin
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        verifier.updateMinimumScore(NEW_MINIMUM_SCORE);
    }

    function testUpdateMinimumScoreRevertInvalidScore() public {
        // Try to update minimum score to zero
        vm.prank(ADMIN);
        vm.expectRevert(GitcoinPassportVerifier.GitcoinPassportVerifier__InvalidScore.selector);
        verifier.updateMinimumScore(0);
    }

    function testUpdateResolver() public {
        // Deploy a new mock resolver
        MockGitcoinResolver newResolver = new MockGitcoinResolver();

        // Update resolver
        vm.prank(ADMIN);
        verifier.updateResolver(address(newResolver));

        // Verify resolver is updated
        assertEq(address(verifier.s_passportResolver()), address(newResolver), "Resolver should be updated");
    }

    function testUpdateResolverRevertNotAdmin() public {
        // Try to update resolver as non-admin
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        verifier.updateResolver(NEW_RESOLVER);
    }

    function testUpdateResolverRevertInvalidResolver() public {
        // Try to update resolver to zero address
        vm.prank(ADMIN);
        vm.expectRevert(GitcoinPassportVerifier.GitcoinPassportVerifier__InvalidResolver.selector);
        verifier.updateResolver(address(0));
    }

    /*//////////////////////////////////////////////////////////////
                        INTEGRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function testVerificationAfterScoreUpdate() public {
        // Set up resolver to return success for submission
        resolver.setSubmitSuccess(true);
        resolver.setScore(USER, MINIMUM_SCORE);

        // Verify a human with exactly minimum score
        vm.prank(VERIFIER);
        bool success = verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Verify result
        assertTrue(success, "Verification should succeed with exact minimum score");
        assertTrue(verifier.isHumanVerified(USER), "User should be verified");

        // Update minimum score to be higher
        vm.prank(ADMIN);
        verifier.updateMinimumScore(MINIMUM_SCORE + 5);

        // Try to verify another user with the old minimum score
        address anotherUser = address(0x6);
        resolver.setScore(anotherUser, MINIMUM_SCORE);

        vm.prank(VERIFIER);
        success = verifier.verifyHuman(anotherUser, MOCK_SIGNATURE);

        // Verification should fail with the old minimum score
        assertFalse(success, "Verification should fail with old minimum score after update");
        assertFalse(verifier.isHumanVerified(anotherUser), "User should not be verified");
    }

    function testVerificationAfterResolverUpdate() public {
        // Set up resolver to return success for submission
        resolver.setSubmitSuccess(true);
        resolver.setScore(USER, USER_SCORE);

        // Deploy a new mock resolver with different behavior
        MockGitcoinResolver newResolver = new MockGitcoinResolver();
        newResolver.setSubmitSuccess(true);
        newResolver.setScore(USER, LOW_SCORE); // Score below minimum

        // Update resolver
        vm.prank(ADMIN);
        verifier.updateResolver(address(newResolver));

        // Try to verify a user with the new resolver
        vm.prank(VERIFIER);
        bool success = verifier.verifyHuman(USER, MOCK_SIGNATURE);

        // Verification should fail due to low score in new resolver
        assertFalse(success, "Verification should fail with low score in new resolver");
        assertFalse(verifier.isHumanVerified(USER), "User should not be verified");
    }
}

/**
 * @title MockGitcoinResolver
 * @dev Mock implementation of the Gitcoin Passport resolver for testing
 */
contract MockGitcoinResolver {
    // State variables to control behavior
    mapping(address => uint256) private s_scores;
    bool private s_submitSuccess;

    // Variables to track calls
    address private s_lastSubmitUser;
    bytes private s_lastSubmitSignature;

    // Functions to set behavior
    function setScore(address user, uint256 score) external {
        s_scores[user] = score;
    }

    function setSubmitSuccess(bool success) external {
        s_submitSuccess = success;
    }

    // Interface implementation
    function getScore(address _account) external view returns (uint256) {
        return s_scores[_account];
    }

    function submitPassport(address _account, bytes calldata _signature) external returns (bool) {
        s_lastSubmitUser = _account;
        s_lastSubmitSignature = _signature;
        return s_submitSuccess;
    }

    // Function to check call parameters
    function getLastSubmitPassportCall() external view returns (address, bytes memory) {
        return (s_lastSubmitUser, s_lastSubmitSignature);
    }
}
