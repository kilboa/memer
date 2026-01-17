// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IMemerUSDTierManager} from "../interfaces/IMemerUSDTierManager.sol";
import {console} from "forge-std/console.sol";

/**
 * @title TierManagementLib
 * @dev Library for tier management and graduation logic
 */
library TierManagementLib {
    /* Constants */
    uint8 private constant TIER_RETAIL = 0;
    uint8 private constant TIER_VERIFIED = 1;
    uint8 private constant TIER_INSTITUTIONAL = 2;

    /* Events */
    event TierUpgraded(address indexed wallet, uint8 oldTier, uint8 newTier, uint256 graduationScore);

    /**
     * @notice Calculate graduation score for a wallet
     * @param wallet Address to calculate score for
     * @param memerCore MEMER token contract
     * @param graduationTracking Storage reference to graduation tracking
     * @param convertMEMERToUSD Function to convert MEMER to USD
     * @return Graduation score (days × USD balance)
     */
    function calculateGraduationScore(
        address wallet,
        IERC20 memerCore,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        function(uint256) external view returns (uint256) convertMEMERToUSD
    ) external view returns (uint256) {
        return _calculateGraduationScoreInternal(wallet, memerCore, graduationTracking, convertMEMERToUSD);
    }

    /**
     * @notice Evaluate and upgrade tier for a wallet
     * @param wallet Address to evaluate
     * @param memerCore MEMER token contract
     * @param graduationTracking Storage reference to graduation tracking
     * @param usdTierConfigs Storage reference to tier configurations
     * @param convertMEMERToUSD Function to convert MEMER to USD
     */
    function evaluateAndUpgradeTier(
        address wallet,
        IERC20 memerCore,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        mapping(
            uint8 => IMemerUSDTierManager.USDTierConfig
        ) storage usdTierConfigs,
        function(uint256) external view returns (uint256) convertMEMERToUSD
    ) external {
        uint256 currentBalance = memerCore.balanceOf(wallet);
        IMemerUSDTierManager.GraduationTracking storage tracking = graduationTracking[wallet];

        if (currentBalance <= 1e12) {
            tracking.contiguousHoldingStart = 0;
            return;
        }

        // Initialize or restart tier tracking if needed
        if (tracking.contiguousHoldingStart == 0) {
            tracking.contiguousHoldingStart = uint248(block.timestamp);

            // Preserve achieved tier when user returns after selling all tokens
            // Note: maxTierAchieved defaults to 0 (TIER_RETAIL) for brand new wallets
            // This check ensures higher tiers (1=Verified, 2=Institutional) are never revoked
            // "Tier status is permanent once achieved" - only graduation score resets
            if (tracking.maxTierAchieved == 0) {
                tracking.maxTierAchieved = TIER_RETAIL;
            }
        }

        uint256 graduationScore =
            _calculateGraduationScoreInternal(wallet, memerCore, graduationTracking, convertMEMERToUSD);
        uint8 currentTier = tracking.maxTierAchieved;
        uint8 oldTier = currentTier;

        // Check for direct Retail → Institutional graduation first
        if (currentTier == TIER_RETAIL && graduationScore >= usdTierConfigs[TIER_INSTITUTIONAL].graduationScore) {
            tracking.maxTierAchieved = TIER_INSTITUTIONAL;
            emit TierUpgraded(wallet, oldTier, TIER_INSTITUTIONAL, graduationScore);
            return;
        }

        // Check Retail → Verified graduation
        if (currentTier == TIER_RETAIL && graduationScore >= usdTierConfigs[TIER_VERIFIED].graduationScore) {
            tracking.maxTierAchieved = TIER_VERIFIED;
            currentTier = TIER_VERIFIED;
            emit TierUpgraded(wallet, oldTier, TIER_VERIFIED, graduationScore);
        }

        // Check Verified → Institutional graduation
        if (currentTier == TIER_VERIFIED && graduationScore >= usdTierConfigs[TIER_INSTITUTIONAL].graduationScore) {
            tracking.maxTierAchieved = TIER_INSTITUTIONAL;
            emit TierUpgraded(wallet, oldTier, TIER_INSTITUTIONAL, graduationScore);
        }
    }

    /**
     * @notice Internal function to calculate graduation score
     * @param wallet Address to calculate score for
     * @param memerCore MEMER token contract
     * @param graduationTracking Storage reference to graduation tracking
     * @param convertMEMERToUSD Function to convert MEMER to USD
     * @return Graduation score (days × USD balance)
     */
    function _calculateGraduationScoreInternal(
        address wallet,
        IERC20 memerCore,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        function(uint256) external view returns (uint256) convertMEMERToUSD
    ) internal view returns (uint256) {
        uint256 currentBalance = memerCore.balanceOf(wallet);
        if (currentBalance <= 1e12) return 0; // Below 0.000001 MEMER considered dust

        IMemerUSDTierManager.GraduationTracking storage tracking = graduationTracking[wallet];
        if (tracking.contiguousHoldingStart == 0) return 0; // Not initialized
        if (tracking.contiguousHoldingStart > block.timestamp) return 0; // Invalid future timestamp

        uint256 timeHeld = block.timestamp - tracking.contiguousHoldingStart;
        uint256 balanceUSD = convertMEMERToUSD(currentBalance);

        return (timeHeld * balanceUSD) / (1 days * 1e18);
    }

    /**
     * @notice Update contiguous holding tracking
     * @param wallet Address to update
     * @param newBalance New balance after transaction
     * @param graduationTracking Storage reference to graduation tracking
     */
    function updateContiguousHolding(
        address wallet,
        uint256 newBalance,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking
    ) external {
        IMemerUSDTierManager.GraduationTracking storage tracking = graduationTracking[wallet];

        if (newBalance <= 1e12) {
            tracking.contiguousHoldingStart = 0;
        } else if (tracking.contiguousHoldingStart == 0) {
            tracking.contiguousHoldingStart = uint248(block.timestamp);
        }
    }

    /**
     * @notice Preview tier after a transaction
     * @param wallet Address to preview for
     * @param transactionAmount Transaction amount (positive for buy, negative for sell)
     * @param memerCore MEMER token contract
     * @param graduationTracking Storage reference to graduation tracking
     * @param usdTierConfigs Storage reference to tier configurations
     * @param convertMEMERToUSD Function to convert MEMER to USD
     * @return newTier Predicted tier after transaction
     * @return graduationScore Current graduation score
     * @return daysUntilNextTier Days until next tier (0 if max tier)
     */
    function previewTierAfterTransaction(
        address wallet,
        int256 transactionAmount,
        IERC20 memerCore,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        mapping(
            uint8 => IMemerUSDTierManager.USDTierConfig
        ) storage usdTierConfigs,
        function(uint256) external view returns (uint256) convertMEMERToUSD
    ) external view returns (uint8 newTier, uint256 graduationScore, uint256 daysUntilNextTier) {
        uint256 currentBalance = memerCore.balanceOf(wallet);
        uint256 newBalance = transactionAmount >= 0
            ? currentBalance + uint256(transactionAmount)
            : currentBalance >= uint256(-transactionAmount) ? currentBalance - uint256(-transactionAmount) : 0;

        IMemerUSDTierManager.GraduationTracking storage tracking = graduationTracking[wallet];

        if (newBalance == 0 || tracking.contiguousHoldingStart == 0) {
            return (TIER_RETAIL, 0, 0);
        }

        uint256 timeHeld = block.timestamp - tracking.contiguousHoldingStart;
        uint256 balanceUSD = convertMEMERToUSD(newBalance);
        graduationScore = (timeHeld * balanceUSD) / (1 days * 1e18);

        // Determine tier based on score
        if (graduationScore >= usdTierConfigs[TIER_INSTITUTIONAL].graduationScore) {
            newTier = TIER_INSTITUTIONAL;
        } else if (graduationScore >= usdTierConfigs[TIER_VERIFIED].graduationScore) {
            newTier = TIER_VERIFIED;
        } else {
            newTier = TIER_RETAIL;
        }

        // Ensure tier doesn't decrease
        if (newTier < tracking.maxTierAchieved) {
            newTier = tracking.maxTierAchieved;
        }

        // Calculate days until next tier
        if (newTier == TIER_INSTITUTIONAL || newBalance == 0) {
            daysUntilNextTier = 0;
        } else {
            uint256 nextThreshold = usdTierConfigs[newTier + 1].graduationScore;
            uint256 balanceUSDForDays = balanceUSD / 1e18;

            daysUntilNextTier = balanceUSDForDays > 0 && nextThreshold > graduationScore
                ? (nextThreshold - graduationScore) / balanceUSDForDays
                : type(uint256).max;
        }
    }

    /**
     * @notice Get tier name string
     * @param tier Tier number
     * @return Tier name string
     */
    function getTierName(uint8 tier) external pure returns (string memory) {
        if (tier == TIER_RETAIL) return "R";
        if (tier == TIER_VERIFIED) return "V";
        if (tier == TIER_INSTITUTIONAL) return "I";
        return "U";
    }

    /**
     * @notice Validate transaction limits and revert with descriptive error if exceeded
     * @param wallet Address to validate
     * @param amountUSD USD amount of the transaction
     * @param positionChange Position change for tracking
     * @param graduationTracking Storage reference to graduation tracking
     * @param usdTierConfigs Storage reference to tier configurations
     * @param netPositions Storage reference to net positions
     * @param lastTransactionTime Storage reference to last transaction time
     */
    function validateTransactionLimits(
        address wallet,
        uint256 amountUSD,
        int256 positionChange,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        mapping(
            uint8 => IMemerUSDTierManager.USDTierConfig
        ) storage usdTierConfigs,
        mapping(address => IMemerUSDTierManager.NetPositionWindow) storage netPositions,
        mapping(
            address => uint256
        ) storage lastTransactionTime
    ) external view {
        // Get current tier limits
        uint8 currentTier = graduationTracking[wallet].maxTierAchieved;
        IMemerUSDTierManager.USDTierConfig memory tierConfig = usdTierConfigs[currentTier];

        // Validate transaction amount against tier limit
        if (amountUSD > tierConfig.maxTradeUSD) {
            revert IMemerUSDTierManager.MemerUSDTierManager__ExceedsTradeLimit(
                amountUSD, tierConfig.maxTradeUSD, currentTier, "USD limit exceeded. Visit app.memer.world"
            );
        }

        // Validate 24-hour net position limits
        if (!validateNetPositionLimit(wallet, positionChange, graduationTracking, usdTierConfigs, netPositions)) {
            IMemerUSDTierManager.NetPositionWindow memory window = netPositions[wallet];
            // Calculate used amount - this is approximation based on net position
            uint256 currentUsed = _abs(window.netPosition);

            revert IMemerUSDTierManager.MemerUSDTierManager__ExceedsDailyLimit(
                currentUsed,
                amountUSD,
                tierConfig.maxDailyUSD,
                window.windowStartTime + 24 hours,
                "Daily USD limit exceeded. Visit app.memer.world"
            );
        }

        // Validate cooldown
        if (!validateCooldown(wallet, graduationTracking, usdTierConfigs, lastTransactionTime)) {
            uint256 lastTx = lastTransactionTime[wallet];
            uint256 elapsed = block.timestamp - lastTx;
            uint256 remaining = tierConfig.cooldownPeriod > elapsed ? tierConfig.cooldownPeriod - elapsed : 0;

            revert IMemerUSDTierManager.MemerUSDTierManager__CooldownActive(
                remaining, lastTx, currentTier, "Cooldown active. Visit app.memer.world"
            );
        }
    }

    /**
     * @notice Validate if a transaction would exceed 24-hour net position limits
     * @param wallet Address to validate for
     * @param positionChange Position change in USD
     * @param graduationTracking Storage reference to graduation tracking
     * @param usdTierConfigs Storage reference to tier configurations
     * @param netPositions Storage reference to net positions
     * @return true if transaction is within limits
     */
    function validateNetPositionLimit(
        address wallet,
        int256 positionChange,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        mapping(
            uint8 => IMemerUSDTierManager.USDTierConfig
        ) storage usdTierConfigs,
        mapping(address => IMemerUSDTierManager.NetPositionWindow) storage netPositions
    ) public view returns (bool) {
        uint8 tier = graduationTracking[wallet].maxTierAchieved;
        IMemerUSDTierManager.USDTierConfig memory tierConfig = usdTierConfigs[tier];
        IMemerUSDTierManager.NetPositionWindow memory window = netPositions[wallet];

        // If more than 24 hours since window start, this would start fresh window
        if (block.timestamp > window.windowStartTime + 24 hours) {
            // New window - only check if this single transaction exceeds limit
            return _abs(positionChange) <= tierConfig.maxDailyUSD;
        }

        // Existing window - check if adding this change would exceed limits
        int256 newNetPosition = window.netPosition + positionChange;
        return _abs(newNetPosition) <= tierConfig.maxDailyUSD;
    }

    /**
     * @notice Validate if a wallet can make a transaction based on cooldown period
     * @param wallet Address to check cooldown for
     * @param graduationTracking Storage reference to graduation tracking
     * @param usdTierConfigs Storage reference to tier configurations
     * @param lastTransactionTime Storage reference to last transaction time
     * @return true if wallet can transact
     */
    function validateCooldown(
        address wallet,
        mapping(address => IMemerUSDTierManager.GraduationTracking) storage graduationTracking,
        mapping(uint8 => IMemerUSDTierManager.USDTierConfig) storage usdTierConfigs,
        mapping(address => uint256) storage lastTransactionTime
    ) public view returns (bool) {
        IMemerUSDTierManager.GraduationTracking storage tracking = graduationTracking[wallet];
        IMemerUSDTierManager.USDTierConfig memory tierConfig = usdTierConfigs[tracking.maxTierAchieved];

        // Institutional tier has no cooldown
        if (tierConfig.cooldownPeriod == 0) return true;

        uint256 lastTx = lastTransactionTime[wallet];
        // First transaction is always allowed
        if (lastTx == 0) return true;

        return block.timestamp >= lastTx + tierConfig.cooldownPeriod;
    }

    /**
     * @notice Update net position tracking for 24-hour rolling window
     * @param wallet Address to update tracking for
     * @param positionChange Position change in USD
     * @param netPositions Storage reference to net positions
     */
    function updateNetPosition(
        address wallet,
        int256 positionChange,
        mapping(address => IMemerUSDTierManager.NetPositionWindow) storage netPositions
    ) external {
        IMemerUSDTierManager.NetPositionWindow storage window = netPositions[wallet];

        // If more than 24 hours since window start, reset window
        if (block.timestamp > window.windowStartTime + 24 hours) {
            window.netPosition = positionChange;
            window.windowStartTime = block.timestamp;
        } else {
            // SECURITY FIX: Use safe addition to prevent overflow
            int256 newNetPosition;
            if (positionChange >= 0) {
                if (window.netPosition > type(int256).max - positionChange) {
                    newNetPosition = type(int256).max;
                } else {
                    newNetPosition = window.netPosition + positionChange;
                }
            } else {
                if (window.netPosition < type(int256).min - positionChange) {
                    newNetPosition = type(int256).min;
                } else {
                    newNetPosition = window.netPosition + positionChange;
                }
            }
            window.netPosition = newNetPosition;
        }

        window.lastUpdateTime = block.timestamp;
    }

    /**
     * @notice Helper function to get absolute value of signed integer
     * @param value Signed integer value
     * @return Absolute value as unsigned integer
     */
    function _abs(int256 value) internal pure returns (uint256) {
        return value >= 0 ? uint256(value) : uint256(-value);
    }
}
