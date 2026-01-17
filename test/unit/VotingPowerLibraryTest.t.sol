// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {VotingPowerLibrary} from "../../src/libraries/VotingPowerLibrary.sol";
import {VotingPowerHelper} from "../../script/VotingPowerHelper.s.sol";

/**
 * @title VotingPowerLibraryTest
 * @dev Comprehensive tests for the VotingPowerLibrary using production-like amounts and predictable timestamps
 */
contract VotingPowerLibraryTest is Test {
    // Test variables
    VotingPowerHelper private helper;

    // Production test parameters from helper
    uint256 private PRODUCTION_TOTAL_SUPPLY;
    uint256 private PRODUCTION_LOCKUP_AMOUNT;
    uint256 private PRODUCTION_ADDITIONAL_TOKENS;

    // Configuration constants (only keeping used ones)
    uint256 private HUMAN_WEIGHT;

    // Test timestamp constants for predictable testing
    uint256 private constant BASE_TIMESTAMP = 1704067200; // January 1, 2024
    uint256 private constant PROJECT_LAUNCH_OFFSET = 90 days; // Project launched 90 days after base
    uint256 private constant CURRENT_TIME_OFFSET = 120 days; // Current time 120 days after base

    function setUp() public {
        // Deploy helper contract
        helper = new VotingPowerHelper();

        // Get production constants
        (PRODUCTION_TOTAL_SUPPLY, PRODUCTION_LOCKUP_AMOUNT, PRODUCTION_ADDITIONAL_TOKENS) =
            helper.getProductionConstants();

        // Get configuration constants (only the ones we use)
        (, HUMAN_WEIGHT,,) = helper.getConfigConstants();

        // Set predictable timestamp for all tests
        vm.warp(BASE_TIMESTAMP + CURRENT_TIME_OFFSET);
    }

    /*//////////////////////////////////////////////////////////////
                    CALCULATE VOTING POWER TESTS
    //////////////////////////////////////////////////////////////*/

    function testCalculateVotingPower() public view {
        // Create production test configuration with predictable timestamps
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding (acquired 15 days after project launch)
        uint256 acquisitionTime = projectLaunchTime + 15 days;
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Calculate voting power
        uint256 votingPower = helper.safeCalculateVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            block.timestamp,
            true // User is human verified
        );

        // Calculate expected values manually
        uint256 projectAge = block.timestamp - projectLaunchTime; // 30 days
        uint256 userCommitment = block.timestamp - acquisitionTime; // 15 days
        (,, uint256 expectedTotal) = helper.calculateExpectedVotingPower(
            PRODUCTION_LOCKUP_AMOUNT, PRODUCTION_TOTAL_SUPPLY, projectAge, userCommitment
        );

        // Verify the calculation
        assertEq(votingPower, expectedTotal, "Voting power calculation mismatch");
        assertGt(votingPower, HUMAN_WEIGHT, "Voting power should be greater than human weight alone");
    }

    function testCalculateVotingPowerNotHumanVerified() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding
        uint256 acquisitionTime = projectLaunchTime + 15 days;
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Calculate voting power for non-verified human
        uint256 votingPower = helper.safeCalculateVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            block.timestamp,
            false // User is NOT human verified
        );

        // Non-verified humans should have zero voting power
        assertEq(votingPower, 0, "Non-verified humans should have zero voting power");
    }

    function testCalculateVotingPowerFlashLoanGuard() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding that was just acquired (within flash loan guard period)
        uint256 acquisitionTime = block.timestamp - 12 hours; // Less than 1 day (flash loan guard period)
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Calculate voting power within flash loan guard period
        uint256 votingPower = helper.safeCalculateVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            block.timestamp,
            true // User is human verified
        );

        // Should have zero voting power due to flash loan guard
        assertEq(votingPower, 0, "Should have zero voting power within flash loan guard period");
    }

    function testCalculateVotingPowerMaxHoldingDuration() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding with maximum commitment (acquired since project launch)
        uint256 acquisitionTime = projectLaunchTime;
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Calculate voting power with maximum time bonus
        uint256 votingPower = helper.safeCalculateVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            block.timestamp,
            true // User is human verified
        );

        // Calculate expected values with 100% time bonus
        uint256 projectAge = block.timestamp - projectLaunchTime; // 30 days
        uint256 userCommitment = block.timestamp - acquisitionTime; // 30 days (same as project age = 100% bonus)
        (, uint256 expectedBonus, uint256 expectedTotal) = helper.calculateExpectedVotingPower(
            PRODUCTION_LOCKUP_AMOUNT, PRODUCTION_TOTAL_SUPPLY, projectAge, userCommitment
        );

        // Verify maximum bonus is applied
        assertEq(votingPower, expectedTotal, "Should have maximum time bonus");
        assertGt(expectedBonus, 0, "Should have positive time bonus");
    }

    /*//////////////////////////////////////////////////////////////
                CALCULATE PROJECTED VOTING POWER TESTS
    //////////////////////////////////////////////////////////////*/

    function testCalculateProjectedVotingPower() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding
        uint256 acquisitionTime = projectLaunchTime + 15 days;
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Project voting power 30 days in the future
        uint256 projectedTime = block.timestamp + 30 days;
        uint256 projectedVotingPower = helper.safeCalculateProjectedVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            projectedTime,
            true // User is human verified
        );

        // Calculate expected values manually
        uint256 projectAge = projectedTime - projectLaunchTime; // 60 days
        uint256 userCommitment = projectedTime - acquisitionTime; // 45 days
        (,, uint256 expectedTotal) = helper.calculateExpectedVotingPower(
            PRODUCTION_LOCKUP_AMOUNT, PRODUCTION_TOTAL_SUPPLY, projectAge, userCommitment
        );

        // Verify projected voting power calculation
        assertEq(projectedVotingPower, expectedTotal, "Projected voting power calculation mismatch");
        assertGt(projectedVotingPower, 0, "Should have positive projected voting power");
    }

    function testCalculateProjectedVotingPowerNotHumanVerified() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create wallet holding
        uint256 acquisitionTime = projectLaunchTime + 15 days;
        VotingPowerLibrary.WalletHolding memory holding =
            helper.createSafeWalletHolding(acquisitionTime, PRODUCTION_LOCKUP_AMOUNT, 0);

        // Project voting power for non-verified human
        uint256 projectedTime = block.timestamp + 30 days;
        uint256 projectedVotingPower = helper.safeCalculateProjectedVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            projectedTime,
            false // User is not human verified
        );

        // Verify projected voting power is zero for non-verified humans
        assertEq(projectedVotingPower, 0, "Projected voting power should be zero for non-verified humans");
    }

    /*//////////////////////////////////////////////////////////////
                CALCULATE VOTING POWER DISTRIBUTION TESTS
    //////////////////////////////////////////////////////////////*/

    function testCalculateVotingPowerDistribution() public view {
        // Create production test configuration
        uint256 projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        VotingPowerLibrary.VotingConfig memory config = helper.createSafeVotingConfig(projectLaunchTime);

        // Create multiple wallet holdings
        VotingPowerLibrary.WalletHolding[] memory holdings = new VotingPowerLibrary.WalletHolding[](3);
        bool[] memory isHumanVerified = new bool[](3);

        // User 1: Verified human with standard holding
        holdings[0] = helper.createSafeWalletHolding(projectLaunchTime + 15 days, PRODUCTION_LOCKUP_AMOUNT, 0);
        isHumanVerified[0] = true;

        // User 2: Non-verified human
        holdings[1] = helper.createSafeWalletHolding(projectLaunchTime + 20 days, PRODUCTION_LOCKUP_AMOUNT, 0);
        isHumanVerified[1] = false;

        // User 3: Verified human with larger holding
        holdings[2] = helper.createCustomWalletHolding(
            PRODUCTION_LOCKUP_AMOUNT * 2, projectLaunchTime + 10 days, PRODUCTION_LOCKUP_AMOUNT * 2, 0
        );
        isHumanVerified[2] = true;

        // Calculate voting power distribution
        uint256[] memory powers = helper.safeCalculateVotingPowerDistribution(
            holdings, config, PRODUCTION_TOTAL_SUPPLY, block.timestamp, isHumanVerified
        );

        // Verify results
        assertEq(powers.length, 3, "Should return power for all users");
        assertGt(powers[0], 0, "Verified user 1 should have voting power");
        assertEq(powers[1], 0, "Non-verified user should have zero power");
        assertGt(powers[2], powers[0], "User 3 should have more power (larger holding)");
    }
}
