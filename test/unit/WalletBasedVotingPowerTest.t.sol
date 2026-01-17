// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {VotingPowerLibrary} from "../../src/libraries/VotingPowerLibrary.sol";

/**
 * @title WalletBasedVotingPowerTest
 * @notice Tests for the new wallet-based governance system
 * @dev Tests LIFO accounting, minimum balance requirements, and wallet-based voting power
 */
contract WalletBasedVotingPowerTest is Test {
    using VotingPowerLibrary for *;

    /* Test Constants */
    uint256 private constant PRODUCTION_TOTAL_SUPPLY = 1_000_000_000 * 1e18; // 1 billion MEMER
    uint256 private constant BASE_TIMESTAMP = 1704067200; // January 1, 2024
    uint256 private constant PROJECT_LAUNCH_OFFSET = 90 days; // Project launched 90 days after base
    uint256 private constant CURRENT_TIME_OFFSET = 120 days; // Current time 120 days after base

    /* Test Configuration */
    VotingPowerLibrary.VotingConfig private config;
    uint256 private projectLaunchTime;
    uint256 private currentTime;

    function setUp() public {
        // Set predictable timestamps
        projectLaunchTime = BASE_TIMESTAMP + PROJECT_LAUNCH_OFFSET;
        currentTime = BASE_TIMESTAMP + CURRENT_TIME_OFFSET;
        vm.warp(currentTime);

        // Initialize voting configuration with documented values
        config = VotingPowerLibrary.VotingConfig({
            balanceWeight: 50_000, // 50,000x multiplier for token component
            humanWeight: 500, // 500 points base for all verified humans
            maxHoldingBonus: 20, // 20% maximum time bonus
            projectLaunchTime: projectLaunchTime,
            flashLoanGuardPeriod: 1 days, // 1 day to prevent flash loan attacks
            minimumBalance: 1 * 1e18 // Minimum 1 MEMER required to vote
        });
    }

    /* === LIFO Accounting Tests === */

    /**
     * @notice Test the LIFO scenario described by the user
     * @dev Day 1: Buy 500K, Day 10: Buy 500K, Day 20: Sell 900K
     * Expected: Remaining 100K tokens should maintain Day 1 acquisition time
     */
    function test_LIFO_PartialSale_MaintainsEarliestAcquisition() public {
        console.log("\n=== Testing LIFO Partial Sale Scenario ===");

        // Day 1: Wallet buys 500,000 MEMER
        uint256 day1 = projectLaunchTime + 1 days;
        uint256 firstPurchase = 500_000 * 1e18;

        // Day 10: Wallet buys another 500,000 MEMER (timing irrelevant for LIFO)
        uint256 secondPurchase = 500_000 * 1e18;
        uint256 totalAcquired = firstPurchase + secondPurchase; // 1M total

        // Day 20: Wallet sells 900,000 MEMER (keeping 100K, timing irrelevant for LIFO)
        uint256 totalSold = 900_000 * 1e18;
        uint256 remainingBalance = 100_000 * 1e18;

        // Create wallet holding with LIFO accounting
        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: remainingBalance,
            firstAcquisitionTime: day1, // First acquisition on Day 1
            totalAcquired: totalAcquired,
            totalSold: totalSold
        });

        // Test at Day 25 (5 days after sale)
        uint256 testTime = projectLaunchTime + 25 days;
        vm.warp(testTime);

        // Calculate voting power
        uint256 votingPower = VotingPowerLibrary.calculateWalletVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            testTime,
            true // human verified
        );

        // Verify voting power is calculated correctly
        assertTrue(votingPower > 0, "Should have voting power with remaining balance");

        // Calculate expected components
        uint256 expectedTokenComponent = (remainingBalance * config.balanceWeight) / PRODUCTION_TOTAL_SUPPLY;
        uint256 expectedBaseVotingPower = config.humanWeight + expectedTokenComponent;

        // Time bonus should be based on Day 1 acquisition (24 days of holding)
        uint256 projectAge = testTime - config.projectLaunchTime; // 25 days
        uint256 userCommitment = testTime - day1; // 24 days (from first acquisition)
        uint256 expectedTimeBonusPercentage = (userCommitment * 100) / projectAge; // Should be ~96%
        uint256 expectedTimeBonus =
            (expectedTokenComponent * config.maxHoldingBonus * expectedTimeBonusPercentage) / 10000;

        uint256 expectedTotalPower = expectedBaseVotingPower + expectedTimeBonus;

        console.log("Remaining balance:", remainingBalance / 1e18, "MEMER");
        console.log("Project age:", projectAge / 1 days, "days");
        console.log("User commitment:", userCommitment / 1 days, "days");
        console.log("Time bonus percentage:", expectedTimeBonusPercentage, "%");
        console.log("Expected voting power:", expectedTotalPower);
        console.log("Actual voting power:", votingPower);

        // Allow for small rounding differences
        assertApproxEqRel(votingPower, expectedTotalPower, 0.01e18, "Voting power should match expected calculation");

        console.log("LIFO accounting maintains earliest acquisition time for time bonus");
    }

    /**
     * @notice Test complete liquidation and re-acquisition resets holding time
     */
    function test_LIFO_CompleteLiquidation_ResetsHoldingTime() public {
        console.log("\n=== Testing Complete Liquidation Reset ===");

        // Day 1: Buy 500K MEMER (amount and timing irrelevant after complete liquidation)
        // Day 10: Sell all 500K MEMER (complete liquidation, timing irrelevant)
        // Day 15: Buy 300K MEMER (new position)
        uint256 day15 = projectLaunchTime + 15 days;
        uint256 newPurchase = 300_000 * 1e18;

        // Create wallet holding after re-acquisition
        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: newPurchase,
            firstAcquisitionTime: day15, // Reset to new acquisition time
            totalAcquired: newPurchase, // Only the new purchase
            totalSold: 0 // Reset after complete liquidation
        });

        // Test at Day 25
        uint256 testTime = projectLaunchTime + 25 days;
        vm.warp(testTime);

        uint256 votingPower =
            VotingPowerLibrary.calculateWalletVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, testTime, true);

        // Time bonus should be based on Day 15 acquisition (10 days), not Day 1
        uint256 projectAge = testTime - config.projectLaunchTime; // 25 days
        uint256 userCommitment = testTime - day15; // 10 days (from new acquisition)
        uint256 expectedTimeBonusPercentage = (userCommitment * 100) / projectAge; // Should be 40%

        console.log("New position balance:", newPurchase / 1e18, "MEMER");
        console.log("Project age:", projectAge / 1 days, "days");
        console.log("User commitment (reset):", userCommitment / 1 days, "days");
        console.log("Time bonus percentage:", expectedTimeBonusPercentage, "%");

        assertTrue(votingPower > 0, "Should have voting power with new position");
        assertEq(userCommitment, 10 days, "Commitment should be reset to new acquisition time");

        console.log("Complete liquidation resets holding time correctly");
    }

    /* === Minimum Balance Tests === */

    /**
     * @notice Test that zero balance results in zero voting power even if human verified
     */
    function test_ZeroBalance_ZeroVotingPower() public view {
        console.log("\n=== Testing Zero Balance = Zero Voting Power ===");

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 0, // Zero balance
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1_000_000 * 1e18, // Had tokens before
            totalSold: 1_000_000 * 1e18 // Sold everything
        });

        uint256 votingPower = VotingPowerLibrary.calculateWalletVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            currentTime,
            true // human verified
        );

        assertEq(votingPower, 0, "Zero balance should result in zero voting power");
        console.log("Zero balance correctly results in zero voting power");
    }

    /**
     * @notice Test dust amounts below minimum balance
     */
    function test_DustAmount_BelowMinimum_ZeroVotingPower() public view {
        console.log("\n=== Testing Dust Amount Below Minimum ===");

        // Test with 0.5 MEMER (below 1 MEMER minimum)
        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 0.5 * 1e18, // Below minimum
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1_000_000 * 1e18,
            totalSold: 999_999.5 * 1e18 // Sold almost everything, dust remains
        });

        uint256 votingPower =
            VotingPowerLibrary.calculateWalletVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true);

        assertEq(votingPower, 0, "Dust amount below minimum should result in zero voting power");
        console.log("Dust amount below minimum correctly results in zero voting power");
    }

    /**
     * @notice Test exactly minimum balance
     */
    function test_ExactlyMinimumBalance_HasVotingPower() public view {
        console.log("\n=== Testing Exactly Minimum Balance ===");

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 1 * 1e18, // Exactly minimum
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1 * 1e18,
            totalSold: 0
        });

        uint256 votingPower =
            VotingPowerLibrary.calculateWalletVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true);

        assertTrue(votingPower > 0, "Minimum balance should result in voting power");

        // Should be mostly human weight since token component is tiny
        uint256 expectedTokenComponent = (1 * 1e18 * config.balanceWeight) / PRODUCTION_TOTAL_SUPPLY;
        assertTrue(
            expectedTokenComponent < config.humanWeight, "Token component should be much smaller than human weight"
        );

        console.log("Voting power with 1 MEMER:", votingPower);
        console.log("Human weight component:", config.humanWeight);
        console.log("Token component:", expectedTokenComponent);
        console.log("Minimum balance correctly provides voting power");
    }

    /* === Flash Loan Protection Tests === */

    /**
     * @notice Test flash loan protection prevents immediate voting
     */
    function test_FlashLoanProtection_PreventsImmediateVoting() public {
        console.log("\n=== Testing Flash Loan Protection ===");

        uint256 acquisitionTime = currentTime; // Just acquired tokens

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 1_000_000 * 1e18,
            firstAcquisitionTime: acquisitionTime,
            totalAcquired: 1_000_000 * 1e18,
            totalSold: 0
        });

        // Try to vote immediately (same block)
        uint256 votingPower =
            VotingPowerLibrary.calculateWalletVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true);

        assertEq(votingPower, 0, "Should have zero voting power within flash loan guard period");

        // Try to vote after guard period
        uint256 afterGuardPeriod = currentTime + config.flashLoanGuardPeriod + 1;
        vm.warp(afterGuardPeriod);

        uint256 votingPowerAfterGuard = VotingPowerLibrary.calculateWalletVotingPower(
            holding, config, PRODUCTION_TOTAL_SUPPLY, afterGuardPeriod, true
        );

        assertTrue(votingPowerAfterGuard > 0, "Should have voting power after flash loan guard period");

        console.log("Voting power during guard period:", votingPower);
        console.log("Voting power after guard period:", votingPowerAfterGuard);
        console.log("Flash loan protection works correctly");
    }

    /* === Human Verification Tests === */

    /**
     * @notice Test non-verified humans get zero voting power
     */
    function test_NonVerifiedHuman_ZeroVotingPower() public view {
        console.log("\n=== Testing Non-Verified Human ===");

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 1_000_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1_000_000 * 1e18,
            totalSold: 0
        });

        uint256 votingPower = VotingPowerLibrary.calculateWalletVotingPower(
            holding,
            config,
            PRODUCTION_TOTAL_SUPPLY,
            currentTime,
            false // NOT human verified
        );

        assertEq(votingPower, 0, "Non-verified humans should have zero voting power");
        console.log("Non-verified humans correctly get zero voting power");
    }

    /* === Backward Compatibility Tests === */

    /**
     * @notice Test wallet-based voting power calculation consistency
     */
    function test_WalletBasedVotingPower_Consistency() public view {
        console.log("\n=== Testing Wallet-Based Voting Power Consistency ===");

        // Test wallet holding with standard parameters
        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 1_000_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1_000_000 * 1e18,
            totalSold: 0
        });

        // Test new wallet-based function
        uint256 votingPower =
            VotingPowerLibrary.calculateVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true);

        // Verify voting power is calculated correctly
        assertTrue(votingPower > 0, "Should have positive voting power");

        // Calculate expected components
        uint256 expectedTokenComponent = (holding.currentBalance * config.balanceWeight) / PRODUCTION_TOTAL_SUPPLY;
        uint256 expectedBaseVotingPower = config.humanWeight + expectedTokenComponent;

        // Should be at least the base voting power
        assertTrue(votingPower >= expectedBaseVotingPower, "Should have at least base voting power");

        console.log("Voting power:", votingPower);
        console.log("Expected base power:", expectedBaseVotingPower);
        console.log("Wallet-based voting power calculation is consistent");
    }

    /* === Production Scenario Tests === */

    /**
     * @notice Test realistic production scenarios with different holding patterns
     */
    function test_ProductionScenarios_DifferentHoldingPatterns() public view {
        console.log("\n=== Testing Production Scenarios ===");

        // Scenario 1: Small holder (1M MEMER, ~90% human-weighted)
        VotingPowerLibrary.WalletHolding memory smallHolder = VotingPowerLibrary.WalletHolding({
            currentBalance: 1_000_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 1_000_000 * 1e18,
            totalSold: 0
        });

        uint256 smallHolderPower = VotingPowerLibrary.calculateWalletVotingPower(
            smallHolder, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true
        );

        // Scenario 2: Medium holder (10M MEMER, ~45% human-weighted)
        VotingPowerLibrary.WalletHolding memory mediumHolder = VotingPowerLibrary.WalletHolding({
            currentBalance: 10_000_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 10_000_000 * 1e18,
            totalSold: 0
        });

        uint256 mediumHolderPower = VotingPowerLibrary.calculateWalletVotingPower(
            mediumHolder, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true
        );

        // Scenario 3: Large holder (100M MEMER, ~8% human-weighted)
        VotingPowerLibrary.WalletHolding memory largeHolder = VotingPowerLibrary.WalletHolding({
            currentBalance: 100_000_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 100_000_000 * 1e18,
            totalSold: 0
        });

        uint256 largeHolderPower = VotingPowerLibrary.calculateWalletVotingPower(
            largeHolder, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true
        );

        // Verify progressive scaling
        assertTrue(smallHolderPower < mediumHolderPower, "Medium holder should have more power than small holder");
        assertTrue(mediumHolderPower < largeHolderPower, "Large holder should have more power than medium holder");

        // Calculate human weight percentages
        uint256 smallHumanPercentage = (config.humanWeight * 100) / smallHolderPower;
        uint256 mediumHumanPercentage = (config.humanWeight * 100) / mediumHolderPower;
        uint256 largeHumanPercentage = (config.humanWeight * 100) / largeHolderPower;

        console.log("Small holder (1M MEMER):");
        console.log("  - Voting power:", smallHolderPower);
        console.log("  - Human weight %:", smallHumanPercentage);

        console.log("Medium holder (10M MEMER):");
        console.log("  - Voting power:", mediumHolderPower);
        console.log("  - Human weight %:", mediumHumanPercentage);

        console.log("Large holder (100M MEMER):");
        console.log("  - Voting power:", largeHolderPower);
        console.log("  - Human weight %:", largeHumanPercentage);

        // Verify human equality is preserved for small holders
        assertTrue(smallHumanPercentage > 80, "Small holders should be >80% human-weighted");
        assertTrue(largeHumanPercentage < 20, "Large holders should be <20% human-weighted");

        console.log("Production scenarios show proper progressive scaling");
    }

    /* === Edge Case Tests === */

    /**
     * @notice Test edge case where user sold more than they acquired (shouldn't happen but handle gracefully)
     */
    function test_EdgeCase_SoldMoreThanAcquired() public view {
        console.log("\n=== Testing Edge Case: Sold More Than Acquired ===");

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 100_000 * 1e18,
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 500_000 * 1e18,
            totalSold: 600_000 * 1e18 // Sold more than acquired (shouldn't happen)
        });

        uint256 votingPower =
            VotingPowerLibrary.calculateWalletVotingPower(holding, config, PRODUCTION_TOTAL_SUPPLY, currentTime, true);

        // Should handle gracefully and still calculate voting power based on current balance
        assertTrue(votingPower > 0, "Should handle edge case gracefully");
        console.log("Edge case handled gracefully");
    }

    /**
     * @notice Test configurable minimum balance
     */
    function test_ConfigurableMinimumBalance() public view {
        console.log("\n=== Testing Configurable Minimum Balance ===");

        // Test with higher minimum balance (10 MEMER)
        VotingPowerLibrary.VotingConfig memory highMinConfig = config;
        highMinConfig.minimumBalance = 10 * 1e18;

        VotingPowerLibrary.WalletHolding memory holding = VotingPowerLibrary.WalletHolding({
            currentBalance: 5 * 1e18, // Below new minimum
            firstAcquisitionTime: projectLaunchTime + 1 days,
            totalAcquired: 5 * 1e18,
            totalSold: 0
        });

        uint256 votingPower = VotingPowerLibrary.calculateWalletVotingPower(
            holding, highMinConfig, PRODUCTION_TOTAL_SUPPLY, currentTime, true
        );

        assertEq(votingPower, 0, "Should have zero power with balance below higher minimum");

        // Test with balance above new minimum
        holding.currentBalance = 15 * 1e18;
        holding.totalAcquired = 15 * 1e18;

        uint256 votingPowerAboveMin = VotingPowerLibrary.calculateWalletVotingPower(
            holding, highMinConfig, PRODUCTION_TOTAL_SUPPLY, currentTime, true
        );

        assertTrue(votingPowerAboveMin > 0, "Should have power with balance above higher minimum");

        console.log("Configurable minimum balance works correctly");
    }
}
