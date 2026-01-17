// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {VotingPowerLibrary} from "../src/libraries/VotingPowerLibrary.sol";

/**
 * @title VotingPowerHelper
 * @notice Helper contract for safe voting power calculations in tests
 * @dev Provides wrapper functions that handle large numbers safely and prevent overflow
 */
contract VotingPowerHelper is Script {
    using VotingPowerLibrary for *;

    /* Constants for production-like calculations */
    uint256 private constant PRODUCTION_TOTAL_SUPPLY = 1_000_000_000 * 1e18; // 1 billion MEMER tokens
    uint256 private constant PRODUCTION_LOCKUP_AMOUNT = 1_000_000 * 1e18; // 1 million MEMER tokens
    uint256 private constant PRODUCTION_ADDITIONAL_TOKENS = 500_000 * 1e18; // 500K MEMER tokens

    /* Minimum timestamp to prevent underflow - January 1, 2024 */
    uint256 private constant MIN_TIMESTAMP = 1704067200;

    /* Human-centric governance configuration values */
    uint256 private constant BALANCE_WEIGHT = 50_000; // 50,000x multiplier for token component
    uint256 private constant HUMAN_WEIGHT = 500; // 500 points base for all verified humans
    uint256 private constant MAX_HOLDING_BONUS = 20; // 20% maximum time bonus
    uint256 private constant FLASH_LOAN_GUARD_PERIOD = 1 days;

    /**
     * @notice Creates a safe voting configuration for testing with timestamp validation
     * @param projectLaunchTime When the project launched
     * @return config Safe voting configuration
     */
    function createSafeVotingConfig(uint256 projectLaunchTime)
        public
        pure
        returns (VotingPowerLibrary.VotingConfig memory config)
    {
        // Ensure project launch time is not before minimum timestamp
        uint256 safeProjectLaunchTime = projectLaunchTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : projectLaunchTime;

        config = VotingPowerLibrary.VotingConfig({
            balanceWeight: BALANCE_WEIGHT,
            humanWeight: HUMAN_WEIGHT,
            maxHoldingBonus: MAX_HOLDING_BONUS,
            projectLaunchTime: safeProjectLaunchTime,
            flashLoanGuardPeriod: FLASH_LOAN_GUARD_PERIOD,
            minimumBalance: 1 * 1e18 // Minimum 1 MEMER required to vote
        });
    }

    /**
     * @notice Creates a safe wallet holding for testing with timestamp validation
     * @param firstAcquisitionTime When wallet first acquired tokens
     * @param totalAcquired Total tokens acquired
     * @param totalSold Total tokens sold
     * @return holding Safe wallet holding
     */
    function createSafeWalletHolding(uint256 firstAcquisitionTime, uint256 totalAcquired, uint256 totalSold)
        public
        pure
        returns (VotingPowerLibrary.WalletHolding memory holding)
    {
        // Ensure first acquisition time is not before minimum timestamp
        uint256 safeFirstAcquisitionTime = firstAcquisitionTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : firstAcquisitionTime;

        holding = VotingPowerLibrary.WalletHolding({
            currentBalance: PRODUCTION_LOCKUP_AMOUNT,
            firstAcquisitionTime: safeFirstAcquisitionTime,
            totalAcquired: totalAcquired,
            totalSold: totalSold
        });
    }

    /**
     * @notice Creates a custom wallet holding with specified amount and timestamp validation
     * @param currentBalance Current token balance
     * @param firstAcquisitionTime When wallet first acquired tokens
     * @param totalAcquired Total tokens acquired
     * @param totalSold Total tokens sold
     * @return holding Custom wallet holding
     */
    function createCustomWalletHolding(
        uint256 currentBalance,
        uint256 firstAcquisitionTime,
        uint256 totalAcquired,
        uint256 totalSold
    ) public pure returns (VotingPowerLibrary.WalletHolding memory holding) {
        // Ensure first acquisition time is not before minimum timestamp
        uint256 safeFirstAcquisitionTime = firstAcquisitionTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : firstAcquisitionTime;

        holding = VotingPowerLibrary.WalletHolding({
            currentBalance: currentBalance,
            firstAcquisitionTime: safeFirstAcquisitionTime,
            totalAcquired: totalAcquired,
            totalSold: totalSold
        });
    }

    /**
     * @notice Safely calculates voting power with overflow protection and timestamp validation
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply (use production default if 0)
     * @param currentTime Current block timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @return Calculated voting power
     */
    function safeCalculateVotingPower(
        VotingPowerLibrary.WalletHolding memory holding,
        VotingPowerLibrary.VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool isHumanVerified
    ) public pure returns (uint256) {
        // Use production total supply if not provided
        uint256 safeTotalSupply = totalSupply == 0 ? PRODUCTION_TOTAL_SUPPLY : totalSupply;

        // Ensure current time is not before minimum timestamp
        uint256 safeCurrentTime = currentTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : currentTime;

        return
            VotingPowerLibrary.calculateVotingPower(holding, config, safeTotalSupply, safeCurrentTime, isHumanVerified);
    }

    /**
     * @notice Safely calculates projected voting power with timestamp validation
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply (use production default if 0)
     * @param projectedTime Projected future timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @return Projected voting power
     */
    function safeCalculateProjectedVotingPower(
        VotingPowerLibrary.WalletHolding memory holding,
        VotingPowerLibrary.VotingConfig memory config,
        uint256 totalSupply,
        uint256 projectedTime,
        bool isHumanVerified
    ) public pure returns (uint256) {
        // Use production total supply if not provided
        uint256 safeTotalSupply = totalSupply == 0 ? PRODUCTION_TOTAL_SUPPLY : totalSupply;

        // Ensure projected time is not before minimum timestamp
        uint256 safeProjectedTime = projectedTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : projectedTime;

        return VotingPowerLibrary.calculateProjectedVotingPower(
            holding, config, safeTotalSupply, safeProjectedTime, isHumanVerified
        );
    }

    /**
     * @notice Safely calculates voting power distribution with timestamp validation
     * @param walletHoldings Array of wallet holdings
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply (use production default if 0)
     * @param currentTime Current block timestamp
     * @param isHumanVerified Array indicating whether each user is verified as human
     * @return powers Array of calculated voting powers
     */
    function safeCalculateVotingPowerDistribution(
        VotingPowerLibrary.WalletHolding[] memory walletHoldings,
        VotingPowerLibrary.VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool[] memory isHumanVerified
    ) public pure returns (uint256[] memory powers) {
        // Use production total supply if not provided
        uint256 safeTotalSupply = totalSupply == 0 ? PRODUCTION_TOTAL_SUPPLY : totalSupply;

        // Ensure current time is not before minimum timestamp
        uint256 safeCurrentTime = currentTime < MIN_TIMESTAMP ? MIN_TIMESTAMP : currentTime;

        return VotingPowerLibrary.calculateVotingPowerDistribution(
            walletHoldings, config, safeTotalSupply, safeCurrentTime, isHumanVerified
        );
    }

    /**
     * @notice Gets production constants for testing
     * @return totalSupply Production total supply for tests
     * @return lockupAmount Production lockup amount for tests
     * @return additionalTokens Production additional tokens for tests
     */
    function getProductionConstants()
        public
        pure
        returns (uint256 totalSupply, uint256 lockupAmount, uint256 additionalTokens)
    {
        return (PRODUCTION_TOTAL_SUPPLY, PRODUCTION_LOCKUP_AMOUNT, PRODUCTION_ADDITIONAL_TOKENS);
    }

    /**
     * @notice Gets minimum timestamp for safe calculations
     * @return minTimestamp Minimum timestamp to prevent underflow
     */
    function getMinTimestamp() public pure returns (uint256 minTimestamp) {
        return MIN_TIMESTAMP;
    }

    /**
     * @notice Gets configuration constants
     * @return balanceWeight Balance weight constant
     * @return humanWeight Human weight constant
     * @return maxHoldingBonus Max holding bonus constant
     * @return flashLoanGuardPeriod Flash loan guard period constant
     */
    function getConfigConstants()
        public
        pure
        returns (uint256 balanceWeight, uint256 humanWeight, uint256 maxHoldingBonus, uint256 flashLoanGuardPeriod)
    {
        return (BALANCE_WEIGHT, HUMAN_WEIGHT, MAX_HOLDING_BONUS, FLASH_LOAN_GUARD_PERIOD);
    }

    /**
     * @notice Calculates expected voting power components manually for testing
     * @param lockupAmount Amount of tokens locked
     * @param totalSupply Total token supply
     * @param projectAge Age of project in seconds
     * @param userCommitment User commitment time in seconds
     * @return baseVotingPower Base voting power (human + balance components)
     * @return holdingBonus Time-based holding bonus
     * @return totalVotingPower Total voting power
     */
    function calculateExpectedVotingPower(
        uint256 lockupAmount,
        uint256 totalSupply,
        uint256 projectAge,
        uint256 userCommitment
    ) public pure returns (uint256 baseVotingPower, uint256 holdingBonus, uint256 totalVotingPower) {
        // Balance component: (lockupAmount * BALANCE_WEIGHT) / totalSupply
        uint256 balanceComponent = (lockupAmount * BALANCE_WEIGHT) / totalSupply;

        // Base voting power = human weight + balance component
        baseVotingPower = HUMAN_WEIGHT + balanceComponent;

        // Time bonus percentage (max 100%)
        uint256 timeBonusPercentage =
            projectAge > 0 ? (userCommitment > projectAge ? 100 : (userCommitment * 100) / projectAge) : 0;

        // Holding bonus = (balanceComponent * MAX_HOLDING_BONUS * timeBonusPercentage) / 10000
        holdingBonus = (balanceComponent * MAX_HOLDING_BONUS * timeBonusPercentage) / 10000;

        // Total voting power
        totalVotingPower = baseVotingPower + holdingBonus;
    }
}
