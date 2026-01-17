// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {CharityRegistry} from "../../src/CharityRegistry.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title CharityRegistryTest
 * @dev Comprehensive tests for the CharityRegistry contract
 */
contract CharityRegistryTest is Test {
    // Mock addresses
    address private constant ADMIN = address(0x1);
    address private constant CHARITY_APPROVER = address(0x2);
    address private constant CHARITY_RATER = address(0x3);
    address private constant DONATION_RECORDER = address(0x4);
    address private constant CHARITY_1 = address(0x5);
    address private constant CHARITY_2 = address(0x6);
    address private constant NON_ADMIN = address(0x7);

    // Test variables
    CharityRegistry private registry;

    // Test parameters
    bytes32 private constant VERIFICATION_HASH_1 = keccak256("verification1");
    bytes32 private constant VERIFICATION_HASH_2 = keccak256("verification2");
    string private constant CATEGORY_1 = "Education";
    string private constant CATEGORY_2 = "Healthcare";
    uint8 private constant RATING_1 = 80;
    uint8 private constant RATING_2 = 90;
    uint8 private constant UPDATED_RATING = 85;
    uint256 private constant DONATION_AMOUNT_1 = 100 * 1e18;
    uint256 private constant DONATION_AMOUNT_2 = 200 * 1e18;

    function setUp() public {
        // Deploy CharityRegistry
        registry = new CharityRegistry(ADMIN, CHARITY_APPROVER, CHARITY_RATER, DONATION_RECORDER);

        // Approve a charity for testing
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_1, VERIFICATION_HASH_1, CATEGORY_1, RATING_1);
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function testConstructor() public view {
        // Verify roles
        assertTrue(registry.hasRole(registry.DEFAULT_ADMIN_ROLE(), ADMIN), "Admin role not granted");
        assertTrue(registry.hasRole(registry.CHARITY_APPROVER_ROLE(), CHARITY_APPROVER), "Approver role not granted");
        assertTrue(registry.hasRole(registry.CHARITY_RATER_ROLE(), CHARITY_RATER), "Rater role not granted");
        assertTrue(registry.hasRole(registry.DONATION_RECORDER_ROLE(), DONATION_RECORDER), "Recorder role not granted");
    }

    /*//////////////////////////////////////////////////////////////
                        APPROVE CHARITY TESTS
    //////////////////////////////////////////////////////////////*/

    function testApproveCharity() public {
        // Approve a new charity
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);

        // Verify charity is approved
        assertTrue(registry.isCharityApproved(CHARITY_2), "Charity should be approved");

        // Verify charity details
        CharityRegistry.CharityVerification memory verification = registry.getCharityVerification(CHARITY_2);
        assertTrue(verification.isApproved, "Charity should be approved");
        assertEq(verification.verificationHash, VERIFICATION_HASH_2, "Verification hash mismatch");
        assertEq(verification.category, CATEGORY_2, "Category mismatch");
        assertEq(verification.rating, RATING_2, "Rating mismatch");
        assertEq(verification.totalDonationsReceived, 0, "Initial donations should be zero");
        assertTrue(verification.approvalTimestamp > 0, "Approval timestamp should be set");

        // Verify charity is in the approved list
        address[] memory approvedCharities = registry.getApprovedCharities();
        bool found = false;
        for (uint256 i = 0; i < approvedCharities.length; i++) {
            if (approvedCharities[i] == CHARITY_2) {
                found = true;
                break;
            }
        }
        assertTrue(found, "Charity should be in the approved list");

        // Verify charity is in the category
        address[] memory categoryCharities = registry.getCharitiesByCategory(CATEGORY_2);
        found = false;
        for (uint256 i = 0; i < categoryCharities.length; i++) {
            if (categoryCharities[i] == CHARITY_2) {
                found = true;
                break;
            }
        }
        assertTrue(found, "Charity should be in the category");

        // Verify IPFS hash is marked as used
        assertTrue(registry.isIpfsHashUsed(VERIFICATION_HASH_2), "IPFS hash should be marked as used");
    }

    function testApproveCharityRevertNotApprover() public {
        // Try to approve a charity as non-approver
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);
    }

    function testApproveCharityRevertInvalidCharityAddress() public {
        // Try to approve a charity with zero address
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidCharityAddress.selector);
        registry.approveCharity(address(0), VERIFICATION_HASH_2, CATEGORY_2, RATING_2);
    }

    function testApproveCharityRevertInvalidVerificationHash() public {
        // Try to approve a charity with zero hash
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidVerificationHash.selector);
        registry.approveCharity(CHARITY_2, bytes32(0), CATEGORY_2, RATING_2);
    }

    function testApproveCharityRevertIpfsHashAlreadyUsed() public {
        // Try to approve a charity with already used hash
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__IpfsHashAlreadyUsed.selector);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_1, CATEGORY_2, RATING_2);
    }

    function testApproveCharityRevertCharityAlreadyApproved() public {
        // Try to approve an already approved charity
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__CharityAlreadyApproved.selector);
        registry.approveCharity(CHARITY_1, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);
    }

    function testApproveCharityRevertInvalidRating() public {
        // Try to approve a charity with invalid rating
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidRating.selector);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, 101); // Max rating is 100
    }

    function testApproveCharityRevertInvalidCategory() public {
        // Try to approve a charity with empty category
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidCategory.selector);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, "", RATING_2);

        // Try to approve a charity with too long category
        string memory longCategory = new string(51); // Max length is 50
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidCategory.selector);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, longCategory, RATING_2);
    }

    /*//////////////////////////////////////////////////////////////
                    REVOKE CHARITY APPROVAL TESTS
    //////////////////////////////////////////////////////////////*/

    function testRevokeCharityApproval() public {
        // Revoke charity approval
        vm.prank(CHARITY_APPROVER);
        registry.revokeCharityApproval(CHARITY_1);

        // Verify charity is not approved
        assertFalse(registry.isCharityApproved(CHARITY_1), "Charity should not be approved");

        // Verify charity details
        CharityRegistry.CharityVerification memory verification = registry.getCharityVerification(CHARITY_1);
        assertFalse(verification.isApproved, "Charity should not be approved");

        // Verify charity is not in the approved list
        address[] memory approvedCharities = registry.getApprovedCharities();
        bool found = false;
        for (uint256 i = 0; i < approvedCharities.length; i++) {
            if (approvedCharities[i] == CHARITY_1) {
                found = true;
                break;
            }
        }
        assertFalse(found, "Charity should not be in the approved list");

        // Verify charity is not in the category
        address[] memory categoryCharities = registry.getCharitiesByCategory(CATEGORY_1);
        found = false;
        for (uint256 i = 0; i < categoryCharities.length; i++) {
            if (categoryCharities[i] == CHARITY_1) {
                found = true;
                break;
            }
        }
        assertFalse(found, "Charity should not be in the category");
    }

    function testRevokeCharityApprovalRevertNotApprover() public {
        // Try to revoke charity approval as non-approver
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.revokeCharityApproval(CHARITY_1);
    }

    function testRevokeCharityApprovalRevertCharityNotApproved() public {
        // Try to revoke approval for a non-approved charity
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(CharityRegistry.CharityRegistry__CharityNotApproved.selector);
        registry.revokeCharityApproval(CHARITY_2);
    }

    /*//////////////////////////////////////////////////////////////
                    UPDATE CHARITY RATING TESTS
    //////////////////////////////////////////////////////////////*/

    function testUpdateCharityRating() public {
        // Update charity rating
        vm.prank(CHARITY_RATER);
        registry.updateCharityRating(CHARITY_1, UPDATED_RATING);

        // Verify rating is updated
        CharityRegistry.CharityVerification memory verification = registry.getCharityVerification(CHARITY_1);
        assertEq(verification.rating, UPDATED_RATING, "Rating should be updated");
    }

    function testUpdateCharityRatingRevertNotRater() public {
        // Try to update charity rating as non-rater
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.updateCharityRating(CHARITY_1, UPDATED_RATING);
    }

    function testUpdateCharityRatingRevertCharityNotApproved() public {
        // Try to update rating for a non-approved charity
        vm.prank(CHARITY_RATER);
        vm.expectRevert(CharityRegistry.CharityRegistry__CharityNotApproved.selector);
        registry.updateCharityRating(CHARITY_2, UPDATED_RATING);
    }

    function testUpdateCharityRatingRevertInvalidRating() public {
        // Try to update charity rating with invalid rating
        vm.prank(CHARITY_RATER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidRating.selector);
        registry.updateCharityRating(CHARITY_1, 101); // Max rating is 100
    }

    /*//////////////////////////////////////////////////////////////
                        RECORD DONATION TESTS
    //////////////////////////////////////////////////////////////*/

    function testRecordDonation() public {
        // Record a donation
        vm.prank(DONATION_RECORDER);
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_1);

        // Verify donation is recorded
        CharityRegistry.CharityVerification memory verification = registry.getCharityVerification(CHARITY_1);
        assertEq(verification.totalDonationsReceived, DONATION_AMOUNT_1, "Total donations received should be updated");

        // Verify donation history
        (uint256[] memory amounts, uint256[] memory timestamps) = registry.getCharityDonationHistory(CHARITY_1);
        assertEq(amounts.length, 1, "Should have one donation record");
        assertEq(amounts[0], DONATION_AMOUNT_1, "Donation amount mismatch");
        assertTrue(timestamps[0] > 0, "Timestamp should be set");

        // Record another donation
        vm.prank(DONATION_RECORDER);
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_2);

        // Verify total donations are updated
        verification = registry.getCharityVerification(CHARITY_1);
        assertEq(
            verification.totalDonationsReceived,
            DONATION_AMOUNT_1 + DONATION_AMOUNT_2,
            "Total donations received should be updated"
        );

        // Verify donation history is updated
        (amounts, timestamps) = registry.getCharityDonationHistory(CHARITY_1);
        assertEq(amounts.length, 2, "Should have two donation records");
        assertEq(amounts[1], DONATION_AMOUNT_2, "Second donation amount mismatch");
        assertTrue(timestamps[1] > 0, "Second timestamp should be set");
    }

    function testRecordDonationRevertNotRecorder() public {
        // Try to record a donation as non-recorder
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_1);
    }

    function testRecordDonationRevertCharityNotApproved() public {
        // Try to record a donation for a non-approved charity
        vm.prank(DONATION_RECORDER);
        vm.expectRevert(CharityRegistry.CharityRegistry__CharityNotApproved.selector);
        registry.recordDonation(CHARITY_2, DONATION_AMOUNT_1);
    }

    function testRecordDonationRevertInvalidAmount() public {
        // Try to record a donation with zero amount
        vm.prank(DONATION_RECORDER);
        vm.expectRevert(CharityRegistry.CharityRegistry__InvalidAmount.selector);
        registry.recordDonation(CHARITY_1, 0);
    }

    /*//////////////////////////////////////////////////////////////
                            PAUSE TESTS
    //////////////////////////////////////////////////////////////*/

    function testPause() public {
        // Pause the registry
        vm.prank(ADMIN);
        registry.pause();

        // Try to approve a charity while paused
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);

        // Try to revoke charity approval while paused
        vm.prank(CHARITY_APPROVER);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        registry.revokeCharityApproval(CHARITY_1);

        // Try to record a donation while paused
        vm.prank(DONATION_RECORDER);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_1);

        // Try to update charity rating while paused
        vm.prank(CHARITY_RATER);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        registry.updateCharityRating(CHARITY_1, UPDATED_RATING);
    }

    function testPauseRevertNotAdmin() public {
        // Try to pause as non-admin
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.pause();
    }

    function testUnpause() public {
        // Pause the registry
        vm.prank(ADMIN);
        registry.pause();

        // Unpause the registry
        vm.prank(ADMIN);
        registry.unpause();

        // Approve a charity after unpausing
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);

        // Verify charity is approved
        assertTrue(registry.isCharityApproved(CHARITY_2), "Charity should be approved");
    }

    function testUnpauseRevertNotAdmin() public {
        // Pause the registry
        vm.prank(ADMIN);
        registry.pause();

        // Try to unpause as non-admin
        vm.prank(NON_ADMIN);
        vm.expectRevert(); // AccessControl: account is missing role
        registry.unpause();
    }

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    function testIsCharityApproved() public view {
        // Check approved charity
        assertTrue(registry.isCharityApproved(CHARITY_1), "Charity 1 should be approved");

        // Check non-approved charity
        assertFalse(registry.isCharityApproved(CHARITY_2), "Charity 2 should not be approved");
    }

    function testGetCharityVerification() public view {
        // Get verification for approved charity
        CharityRegistry.CharityVerification memory verification = registry.getCharityVerification(CHARITY_1);
        assertTrue(verification.isApproved, "Charity should be approved");
        assertEq(verification.verificationHash, VERIFICATION_HASH_1, "Verification hash mismatch");
        assertEq(verification.category, CATEGORY_1, "Category mismatch");
        assertEq(verification.rating, RATING_1, "Rating mismatch");
        assertEq(verification.totalDonationsReceived, 0, "Initial donations should be zero");
        assertTrue(verification.approvalTimestamp > 0, "Approval timestamp should be set");

        // Get verification for non-approved charity
        verification = registry.getCharityVerification(CHARITY_2);
        assertFalse(verification.isApproved, "Charity should not be approved");
        assertEq(verification.verificationHash, bytes32(0), "Verification hash should be zero");
        assertEq(verification.category, "", "Category should be empty");
        assertEq(verification.rating, 0, "Rating should be zero");
        assertEq(verification.totalDonationsReceived, 0, "Donations should be zero");
        assertEq(verification.approvalTimestamp, 0, "Approval timestamp should be zero");
    }

    function testGetCharityDonationHistory() public {
        // Record donations
        vm.startPrank(DONATION_RECORDER);
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_1);
        registry.recordDonation(CHARITY_1, DONATION_AMOUNT_2);
        vm.stopPrank();

        // Get donation history
        (uint256[] memory amounts, uint256[] memory timestamps) = registry.getCharityDonationHistory(CHARITY_1);
        assertEq(amounts.length, 2, "Should have two donation records");
        assertEq(amounts[0], DONATION_AMOUNT_1, "First donation amount mismatch");
        assertEq(amounts[1], DONATION_AMOUNT_2, "Second donation amount mismatch");
        assertTrue(timestamps[0] > 0, "First timestamp should be set");
        assertTrue(timestamps[1] > 0, "Second timestamp should be set");

        // Get donation history for charity with no donations
        (amounts, timestamps) = registry.getCharityDonationHistory(CHARITY_2);
        assertEq(amounts.length, 0, "Should have no donation records");
        assertEq(timestamps.length, 0, "Should have no timestamp records");
    }

    function testGetApprovedCharities() public {
        // Get approved charities with one charity
        address[] memory approvedCharities = registry.getApprovedCharities();
        assertEq(approvedCharities.length, 1, "Should have one approved charity");
        assertEq(approvedCharities[0], CHARITY_1, "Approved charity mismatch");

        // Approve another charity
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);

        // Get approved charities with two charities
        approvedCharities = registry.getApprovedCharities();
        assertEq(approvedCharities.length, 2, "Should have two approved charities");

        // Verify both charities are in the list
        bool foundCharity1 = false;
        bool foundCharity2 = false;
        for (uint256 i = 0; i < approvedCharities.length; i++) {
            if (approvedCharities[i] == CHARITY_1) {
                foundCharity1 = true;
            } else if (approvedCharities[i] == CHARITY_2) {
                foundCharity2 = true;
            }
        }
        assertTrue(foundCharity1, "Charity 1 should be in the approved list");
        assertTrue(foundCharity2, "Charity 2 should be in the approved list");
    }

    function testGetCharitiesByCategory() public {
        // Get charities by category with one charity
        address[] memory categoryCharities = registry.getCharitiesByCategory(CATEGORY_1);
        assertEq(categoryCharities.length, 1, "Should have one charity in category");
        assertEq(categoryCharities[0], CHARITY_1, "Charity in category mismatch");

        // Get charities by non-existent category
        categoryCharities = registry.getCharitiesByCategory(CATEGORY_2);
        assertEq(categoryCharities.length, 0, "Should have no charities in non-existent category");

        // Approve another charity in the same category
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_1, RATING_2);

        // Get charities by category with two charities
        categoryCharities = registry.getCharitiesByCategory(CATEGORY_1);
        assertEq(categoryCharities.length, 2, "Should have two charities in category");

        // Verify both charities are in the category
        bool foundCharity1 = false;
        bool foundCharity2 = false;
        for (uint256 i = 0; i < categoryCharities.length; i++) {
            if (categoryCharities[i] == CHARITY_1) {
                foundCharity1 = true;
            } else if (categoryCharities[i] == CHARITY_2) {
                foundCharity2 = true;
            }
        }
        assertTrue(foundCharity1, "Charity 1 should be in the category");
        assertTrue(foundCharity2, "Charity 2 should be in the category");
    }

    function testGetTopRatedCharities() public {
        // Approve more charities with different ratings
        vm.startPrank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2); // Rating 90

        address charity3 = address(0x8);
        bytes32 verificationHash3 = keccak256("verification3");
        registry.approveCharity(charity3, verificationHash3, CATEGORY_1, 70); // Rating 70

        address charity4 = address(0x9);
        bytes32 verificationHash4 = keccak256("verification4");
        registry.approveCharity(charity4, verificationHash4, CATEGORY_2, 95); // Rating 95
        vm.stopPrank();

        // Get top 2 rated charities
        address[] memory topCharities = registry.getTopRatedCharities(2);
        assertEq(topCharities.length, 2, "Should return 2 charities");

        // Verify the top 2 charities are charity4 (95) and charity2 (90)
        bool foundCharity4 = false;
        bool foundCharity2 = false;
        for (uint256 i = 0; i < topCharities.length; i++) {
            if (topCharities[i] == charity4) {
                foundCharity4 = true;
            } else if (topCharities[i] == CHARITY_2) {
                foundCharity2 = true;
            }
        }
        assertTrue(foundCharity4, "Charity 4 should be in the top rated list");
        assertTrue(foundCharity2, "Charity 2 should be in the top rated list");

        // Get top 5 charities (should return all 4)
        topCharities = registry.getTopRatedCharities(5);
        assertEq(topCharities.length, 4, "Should return all 4 charities");

        // Get top 0 charities (should return empty array)
        topCharities = registry.getTopRatedCharities(0);
        assertEq(topCharities.length, 0, "Should return empty array");
    }

    function testGetCategories() public {
        // Get categories with one category
        string[] memory categories = registry.getCategories();
        assertEq(categories.length, 1, "Should have one category");
        assertEq(categories[0], CATEGORY_1, "Category mismatch");

        // Approve a charity in a new category
        vm.prank(CHARITY_APPROVER);
        registry.approveCharity(CHARITY_2, VERIFICATION_HASH_2, CATEGORY_2, RATING_2);

        // Get categories with two categories
        categories = registry.getCategories();
        assertEq(categories.length, 2, "Should have two categories");

        // Verify both categories are in the list
        bool foundCategory1 = false;
        bool foundCategory2 = false;
        for (uint256 i = 0; i < categories.length; i++) {
            if (keccak256(bytes(categories[i])) == keccak256(bytes(CATEGORY_1))) {
                foundCategory1 = true;
            } else if (keccak256(bytes(categories[i])) == keccak256(bytes(CATEGORY_2))) {
                foundCategory2 = true;
            }
        }
        assertTrue(foundCategory1, "Category 1 should be in the list");
        assertTrue(foundCategory2, "Category 2 should be in the list");
    }

    function testIsIpfsHashUsed() public view {
        // Check used hash
        assertTrue(registry.isIpfsHashUsed(VERIFICATION_HASH_1), "Hash 1 should be used");

        // Check unused hash
        assertFalse(registry.isIpfsHashUsed(VERIFICATION_HASH_2), "Hash 2 should not be used");
    }
}
