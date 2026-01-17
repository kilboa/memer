// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {mulDiv} from "@prb/src/Common.sol";

/**
 * @title VotingPowerLibrary
 * @notice Library for calculating voting power with sophisticated multi-factor approach
 * @dev Modern wallet-based voting power calculation for MEMER governance
 * @dev Uses PRBMath for precise fixed-point arithmetic to handle small token percentages
 */
library VotingPowerLibrary {
    /* Custom Errors */
    error VotingPowerLibrary__ArrayLengthMismatch();
    /* === Structs === */
    /**
     * @notice User wallet holding details for governance participation
     * @param currentBalance Current MEMER balance in wallet
     * @param firstAcquisitionTime When wallet first acquired MEMER tokens
     * @param totalAcquired Total MEMER ever acquired (for LIFO accounting)
     * @param totalSold Total MEMER ever sold (for LIFO accounting)
     */

    struct WalletHolding {
        uint256 currentBalance;
        uint256 firstAcquisitionTime;
        uint256 totalAcquired;
        uint256 totalSold;
    }

    /**
     * @notice Configuration for voting power calculation
     * @param balanceWeight Weight given to token balance (scaled for precision)
     * @param humanWeight Weight given to verified human (fixed base power)
     * @param maxHoldingBonus Maximum bonus for long-term holding (percentage)
     * @param projectLaunchTime When the MEMER project launched (for relative time bonus)
     * @param flashLoanGuardPeriod Period to prevent flash loan attacks
     * @param minimumBalance Minimum MEMER required to vote (configurable, default 1 MEMER)
     */
    struct VotingConfig {
        uint256 balanceWeight;
        uint256 humanWeight;
        uint256 maxHoldingBonus;
        uint256 projectLaunchTime;
        uint256 flashLoanGuardPeriod;
        uint256 minimumBalance;
    }

    /**
     * @notice Calculates wallet-based voting power (new approach)
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param currentTime Current block timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @return Calculated voting power
     */
    function calculateWalletVotingPower(
        WalletHolding memory holding,
        VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool isHumanVerified
    ) public pure returns (uint256) {
        // Must be human verified and hold minimum balance
        if (!isHumanVerified || holding.currentBalance < config.minimumBalance) {
            return 0;
        }

        // Must wait flash loan guard period after first acquisition
        if (currentTime < holding.firstAcquisitionTime + config.flashLoanGuardPeriod) {
            return 0;
        }

        // Must be after project launch - use safe comparison
        if (currentTime < config.projectLaunchTime) {
            return 0;
        }

        // Handle case where user acquired tokens before project launch
        // This is valid for early investors/team members
        uint256 effectiveAcquisitionTime = holding.firstAcquisitionTime;
        if (holding.firstAcquisitionTime < config.projectLaunchTime) {
            effectiveAcquisitionTime = config.projectLaunchTime;
        }

        // Balance-weighted component - use safe multiplication to avoid PRBMath issues
        uint256 balanceComponent = 0;
        if (totalSupply > 0 && holding.currentBalance > 0) {
            // Safe calculation to prevent overflow
            if (holding.currentBalance <= type(uint256).max / config.balanceWeight) {
                balanceComponent = (holding.currentBalance * config.balanceWeight) / totalSupply;
            }
        }

        // Base voting power = Human Weight + Token Component
        uint256 baseVotingPower = config.humanWeight + balanceComponent;

        // Calculate holding duration using LIFO accounting with effective acquisition time
        uint256 effectiveHoldingStart = _calculateEffectiveHoldingStart(holding);

        // Use the later of effective holding start or project launch for time calculations
        if (effectiveHoldingStart < config.projectLaunchTime) {
            effectiveHoldingStart = config.projectLaunchTime;
        }

        // Safe project-relative time bonus calculation
        uint256 projectAge = 0;
        uint256 userCommitment = 0;

        // Safe timestamp arithmetic with bounds checking
        if (currentTime > config.projectLaunchTime) {
            projectAge = currentTime - config.projectLaunchTime;
        }

        if (currentTime > effectiveHoldingStart) {
            userCommitment = currentTime - effectiveHoldingStart;
        }

        // Calculate time bonus percentage (max 100%) with safe arithmetic
        uint256 timeBonusPercentage = 0;
        if (projectAge > 0 && userCommitment > 0) {
            if (userCommitment >= projectAge) {
                timeBonusPercentage = 100;
            } else {
                // Safe percentage calculation
                timeBonusPercentage = (userCommitment * 100) / projectAge;
            }
        }

        // Apply time bonus only to the token component with overflow protection
        uint256 holdingBonus = 0;
        if (balanceComponent > 0 && config.maxHoldingBonus > 0 && timeBonusPercentage > 0) {
            // Check for overflow before calculation
            if (balanceComponent <= type(uint256).max / config.maxHoldingBonus / timeBonusPercentage) {
                holdingBonus = (balanceComponent * config.maxHoldingBonus * timeBonusPercentage) / 10000;
            }
        }

        return baseVotingPower + holdingBonus;
    }

    /**
     * @notice Calculates effective holding start time using LIFO accounting
     * @param holding User's wallet holding details
     * @return effectiveStart Effective start time for time bonus calculation
     */
    function _calculateEffectiveHoldingStart(WalletHolding memory holding) private pure returns (uint256) {
        // LIFO: If user has sold some tokens, we assume they sold the most recent purchases first
        // So the remaining tokens are from the earliest purchases

        if (holding.totalSold == 0) {
            // No sales, all tokens are from first acquisition
            return holding.firstAcquisitionTime;
        }

        if (holding.totalSold >= holding.totalAcquired) {
            // This shouldn't happen (sold more than acquired), but handle gracefully
            return holding.firstAcquisitionTime;
        }

        // With LIFO, remaining tokens are from earliest acquisitions
        // For simplicity, we use firstAcquisitionTime as the effective start
        // In a more complex system, we'd track individual purchase timestamps
        return holding.firstAcquisitionTime;
    }

    /**
     * @notice Main voting power calculation function (renamed from calculateWalletVotingPower)
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param currentTime Current block timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @return Calculated voting power
     */
    function calculateVotingPower(
        WalletHolding memory holding,
        VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool isHumanVerified
    ) public pure returns (uint256) {
        return calculateWalletVotingPower(holding, config, totalSupply, currentTime, isHumanVerified);
    }

    /**
     * @notice Calculates projected voting power for wallet-based system
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param projectedTime Projected future timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @return Projected voting power at the specified time
     */
    function calculateProjectedVotingPower(
        WalletHolding memory holding,
        VotingConfig memory config,
        uint256 totalSupply,
        uint256 projectedTime,
        bool isHumanVerified
    ) public pure returns (uint256) {
        // Non-verified humans get zero voting power
        if (!isHumanVerified) {
            return 0;
        }

        // Check for underflow conditions - use safe comparisons
        if (projectedTime < config.projectLaunchTime) {
            return 0;
        }

        // Must hold minimum balance
        if (holding.currentBalance < config.minimumBalance) {
            return 0;
        }

        // Balance-weighted component - use safe multiplication to avoid PRBMath issues
        uint256 balanceComponent = 0;
        if (totalSupply > 0 && holding.currentBalance > 0) {
            // Safe calculation to prevent overflow
            if (holding.currentBalance <= type(uint256).max / config.balanceWeight) {
                balanceComponent = (holding.currentBalance * config.balanceWeight) / totalSupply;
            }
        }

        // Base voting power
        uint256 baseVotingPower = balanceComponent + config.humanWeight;

        // Calculate holding duration using LIFO accounting
        uint256 effectiveHoldingStart = _calculateEffectiveHoldingStart(holding);

        // Use the later of effective holding start or project launch for time calculations
        if (effectiveHoldingStart < config.projectLaunchTime) {
            effectiveHoldingStart = config.projectLaunchTime;
        }

        // Safe duration-based bonus calculation for projected time
        uint256 projectAge = 0;
        uint256 userCommitment = 0;

        // Safe timestamp arithmetic with bounds checking
        if (projectedTime > config.projectLaunchTime) {
            projectAge = projectedTime - config.projectLaunchTime;
        }

        if (projectedTime > effectiveHoldingStart) {
            userCommitment = projectedTime - effectiveHoldingStart;
        }

        // Calculate time bonus percentage (max 100%) with safe arithmetic
        uint256 timeBonusPercentage = 0;
        if (projectAge > 0 && userCommitment > 0) {
            if (userCommitment >= projectAge) {
                timeBonusPercentage = 100;
            } else {
                // Safe percentage calculation
                timeBonusPercentage = (userCommitment * 100) / projectAge;
            }
        }

        // Apply time bonus only to the token component with overflow protection
        uint256 holdingBonus = 0;
        if (balanceComponent > 0 && config.maxHoldingBonus > 0 && timeBonusPercentage > 0) {
            // Check for overflow before calculation
            if (balanceComponent <= type(uint256).max / config.maxHoldingBonus / timeBonusPercentage) {
                holdingBonus = (balanceComponent * config.maxHoldingBonus * timeBonusPercentage) / 10000;
            }
        }

        return baseVotingPower + holdingBonus;
    }

    /**
     * @notice Calculates voting power distribution across multiple wallet holders
     * @param holdings Array of wallet holdings
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param currentTime Current block timestamp
     * @param isHumanVerified Array indicating whether each user is verified as human
     * @return powers Array of calculated voting powers
     */
    function calculateVotingPowerDistribution(
        WalletHolding[] memory holdings,
        VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool[] memory isHumanVerified
    ) public pure returns (uint256[] memory powers) {
        if (holdings.length != isHumanVerified.length) {
            revert VotingPowerLibrary__ArrayLengthMismatch();
        }

        powers = new uint256[](holdings.length);

        for (uint256 i = 0; i < holdings.length; i++) {
            powers[i] = calculateWalletVotingPower(holdings[i], config, totalSupply, currentTime, isHumanVerified[i]);
        }

        return powers;
    }

    /**
     * @notice Calculates voting power statistics for context
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param maxTokenHolding Maximum possible token holding for theoretical max
     * @return minPossiblePower Minimum voting power (human weight only)
     * @return maxPossiblePower Theoretical maximum voting power
     * @return humanWeightOnly Base human voting power
     */
    function getVotingPowerStats(VotingConfig memory config, uint256 totalSupply, uint256 maxTokenHolding)
        public
        pure
        returns (uint256 minPossiblePower, uint256 maxPossiblePower, uint256 humanWeightOnly)
    {
        // Minimum power is just human weight
        minPossiblePower = config.humanWeight;
        humanWeightOnly = config.humanWeight;

        // Maximum theoretical power calculation
        uint256 maxBalanceComponent = mulDiv(maxTokenHolding, config.balanceWeight, totalSupply);
        uint256 maxBaseVotingPower = config.humanWeight + maxBalanceComponent;

        // Maximum time bonus (100% of token component)
        uint256 maxHoldingBonus = (maxBalanceComponent * config.maxHoldingBonus) / 100;

        maxPossiblePower = maxBaseVotingPower + maxHoldingBonus;
    }

    /**
     * @notice Gets comprehensive voting context for a wallet holder
     * @param holding User's wallet holding details
     * @param config Voting power calculation configuration
     * @param totalSupply Total token supply
     * @param currentTime Current block timestamp
     * @param isHumanVerified Whether the user is verified as human
     * @param totalVotingPower Total voting power of all participants
     * @return userPower User's current voting power
     * @return userPercentage User's voting percentage in basis points
     * @return humanComponent Human weight component of user's power
     * @return tokenComponent Token component of user's power
     * @return timeBonus Time bonus component of user's power
     */
    function getUserVotingContext(
        WalletHolding memory holding,
        VotingConfig memory config,
        uint256 totalSupply,
        uint256 currentTime,
        bool isHumanVerified,
        uint256 totalVotingPower
    )
        public
        pure
        returns (
            uint256 userPower,
            uint256 userPercentage,
            uint256 humanComponent,
            uint256 tokenComponent,
            uint256 timeBonus
        )
    {
        // Calculate user's voting power
        userPower = calculateWalletVotingPower(holding, config, totalSupply, currentTime, isHumanVerified);

        // Calculate percentage
        userPercentage = totalVotingPower > 0 ? (userPower * 10000) / totalVotingPower : 0;

        // Break down components if user has voting power
        if (userPower > 0 && isHumanVerified) {
            humanComponent = config.humanWeight;

            // Calculate token component - use safe multiplication to avoid PRBMath issues
            if (totalSupply > 0 && holding.currentBalance > 0) {
                // Safe calculation to prevent overflow
                if (holding.currentBalance <= type(uint256).max / config.balanceWeight) {
                    tokenComponent = (holding.currentBalance * config.balanceWeight) / totalSupply;
                }
            }

            // Calculate time bonus with safe arithmetic
            uint256 effectiveHoldingStart = _calculateEffectiveHoldingStart(holding);

            // Use the later of effective holding start or project launch for time calculations
            if (effectiveHoldingStart < config.projectLaunchTime) {
                effectiveHoldingStart = config.projectLaunchTime;
            }

            uint256 projectAge = 0;
            uint256 userCommitment = 0;

            // Safe timestamp arithmetic with bounds checking
            if (currentTime > config.projectLaunchTime) {
                projectAge = currentTime - config.projectLaunchTime;
            }

            if (currentTime > effectiveHoldingStart) {
                userCommitment = currentTime - effectiveHoldingStart;
            }

            // Calculate time bonus percentage (max 100%) with safe arithmetic
            uint256 timeBonusPercentage = 0;
            if (projectAge > 0 && userCommitment > 0) {
                if (userCommitment >= projectAge) {
                    timeBonusPercentage = 100;
                } else {
                    // Safe percentage calculation
                    timeBonusPercentage = (userCommitment * 100) / projectAge;
                }
            }

            // Apply time bonus with overflow protection
            if (tokenComponent > 0 && config.maxHoldingBonus > 0 && timeBonusPercentage > 0) {
                // Check for overflow before calculation
                if (tokenComponent <= type(uint256).max / config.maxHoldingBonus / timeBonusPercentage) {
                    timeBonus = (tokenComponent * config.maxHoldingBonus * timeBonusPercentage) / 10000;
                }
            }
        }
    }
}
