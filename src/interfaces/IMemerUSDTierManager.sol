// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMemerUSDTierManager
 * @dev Interface for USD-based tier management system
 */
interface IMemerUSDTierManager {
    /* Structs */
    struct USDTierConfig {
        uint256 maxTradeUSD; // Maximum single trade in USD (18 decimals)
        uint256 maxDailyUSD; // Maximum daily trades in USD (18 decimals)
        uint256 cooldownPeriod; // Cooldown period in seconds
        uint256 graduationScore; // Score needed to graduate to this tier
    }

    struct DEXPoolConfig {
        address dexRouter; // Metadata: which DEX family (Uniswap, Aerodrome, etc.)
        string dexName; // Metadata: UI display name
    }

    struct GraduationTracking {
        uint8 maxTierAchieved; // Highest tier ever reached (no downgrades)
        uint248 contiguousHoldingStart; // When current holding period began (packed)
    }

    /* Net Position Window Struct */
    struct NetPositionWindow {
        int256 netPosition; // Running net total (positive = net buying, negative = net selling)
        uint256 windowStartTime; // When current 24-hour window started
        uint256 lastUpdateTime; // Last transaction time for window management
    }

    struct TierInfo {
        uint8 currentTier;
        uint8 maxTierAchieved;
        uint256 timeInCurrentTier;
        string tierName;
        uint256 contiguousHoldingStart;
    }

    struct ProgressInfo {
        uint256 currentScore;
        uint256 nextTierThreshold;
        uint256 daysHeld;
        uint256 currentBalanceUSD;
        uint256 dailyScoreIncrease;
        uint256 estimatedDaysToNextTier;
    }

    /* Burst Detection Structs */
    struct BurstEvent {
        uint256[] transactionTimes;
        uint256[] transactionAmounts;
        uint256 startTime;
        uint256 endTime;
        uint256 totalVolumeUSD;
        bool isComplete;
    }

    struct WalletBurstTracking {
        uint256 lastTransactionTime;
        BurstEvent[10] completedBursts; // Fixed-size array (last 10)
        uint8 completedBurstIndex; // Circular buffer index
        BurstEvent activeBurst;
        bool inActiveBurst;
    }

    struct BurstStatistics {
        uint256 totalBursts;
        uint256 totalTransactions;
        uint256 totalVolumeUSD;
        uint256 averageBurstLength;
        uint256 lastBurstTime;
    }

    /* Errors */
    error MemerUSDTierManager__ExceedsTradeLimit(
        uint256 attemptedUSD, uint256 tierLimit, uint8 currentTier, string help
    );
    error MemerUSDTierManager__ExceedsDailyLimit(
        uint256 currentUsedUSD, uint256 attemptedUSD, uint256 dailyLimit, uint256 windowResetTime, string help
    );
    error MemerUSDTierManager__CooldownActive(
        uint256 remainingSeconds, uint256 lastTransactionTime, uint8 currentTier, string help
    );
    error MemerUSDTierManager__InsufficientTierForAmount(uint8 currentTier, uint256 attemptedUSD, uint8 requiredTier);
    error MemerUSDTierManager__InvalidTierConfig(string reason);

    /* Events */
    event ETHUSDPriceFeedUpdated(address indexed oldPriceFeed, address indexed newPriceFeed);
    event PoolAddressUpdated(address indexed oldPool, address indexed newPool);

    /* Burst Detection Events */
    event BurstTransactionDetected(address indexed wallet, uint256 timestamp, uint256 amountUSD, uint256 burstLength);
    event BurstCompleted(
        address indexed wallet, uint256 startTime, uint256 endTime, uint256 totalTransactions, uint256 totalVolumeUSD
    );
    event HighFrequencyAlert(
        address indexed wallet, uint256 transactionCount, uint256 timeSpan, uint256 totalVolumeUSD
    );

    /* Price Functions */
    function getETHUSDPrice() external view returns (uint256);
    function getMemerUSDPrice() external view returns (uint256);
    function getMemerUSDPriceForPool(address poolAddress) external view returns (uint256);
    function convertUSDToMEMER(uint256 usdAmount) external view returns (uint256);
    function convertMEMERToUSD(uint256 memerAmount) external view returns (uint256);

    /* Cooldown Functions */
    function validateCooldown(address wallet) external view returns (bool);
    function updateLastTransactionTime(address wallet) external;
    function getCooldownRemaining(address wallet) external view returns (uint256);
    function getLastTransactionTime(address wallet) external view returns (uint256);

    /* Daily Usage Tracking Functions */
    function updateDailyUsage(address wallet, uint256 usdAmount) external;
    function getDailyUsage(address wallet) external view returns (uint256);
    function validateDailyLimit(address wallet, uint256 usdAmount) external view returns (bool);

    /* Net Position Tracking Functions */
    function validateNetPositionLimit(address wallet, int256 positionChange) external view returns (bool);
    function updateNetPosition(address wallet, int256 positionChange) external;
    function getNetPosition(address wallet) external view returns (int256);
    function getNetPositionWindow(address wallet) external view returns (NetPositionWindow memory);

    /* Transfer Validation Functions */
    function validateAndUpdateTransferLimits(address wallet, uint256 amountUSD, int256 positionChange) external;
    function getUserTier(address wallet) external view returns (uint8);
    function getWalletActivity(address user)
        external
        view
        returns (
            int256 netBurstPosition,
            uint256 burstStartTime,
            int256 netDailyPosition,
            uint256 dailyStartTime,
            uint8 currentTier,
            uint256 lastTierEvalTime
        );

    /* Graduation Functions */
    function calculateGraduationScore(address wallet) external view returns (uint256);
    function evaluateAndUpgradeTier(address wallet) external;
    function updateContiguousHolding(address wallet, uint256 newBalance) external;

    /* Tier Configuration Functions */
    function setETHUSDPriceFeed(address newPriceFeed) external;
    function updateUSDTierConfig(uint8 tier, USDTierConfig memory newConfig) external;

    /* View Functions */
    function getUSDTierConfig(uint8 tier) external view returns (USDTierConfig memory);
    function getETHUSDPriceFeedAddress() external view returns (address);
    function getGraduationTracking(address wallet)
        external
        view
        returns (uint256 contiguousHoldingStart, uint8 maxTierAchieved);

    /* Frontend Helper Functions */
    function getTierInfo(address wallet) external view returns (TierInfo memory);

    function getProgressInfo(address wallet) external view returns (ProgressInfo memory);

    function previewTierAfterTransaction(address wallet, int256 transactionAmount)
        external
        view
        returns (uint8 newTier, uint256 graduationScore, uint256 daysUntilNextTier);

    function getCurrentTierLimits(address wallet)
        external
        view
        returns (
            uint256 maxTradeUSD,
            uint256 maxDailyUSD,
            uint256 usedDailyUSD,
            uint256 cooldownRemaining,
            uint256 globalLimitUSD
        );

    /* Burst Detection Functions */
    function updateBurstTracking(address wallet, uint256 amountUSD) external;
    function getBurstHistory(address wallet) external view returns (BurstEvent[10] memory);
    function getActiveBurst(address wallet) external view returns (BurstEvent memory, bool inActiveBurst);
    function getBurstStatistics(address wallet) external view returns (BurstStatistics memory);
    function shouldMonitorBurst(address wallet) external view returns (bool);

    /* Pool Management View Functions */
    function getPoolConfig(address poolAddress) external view returns (DEXPoolConfig memory);
    function getConfiguredPools() external view returns (address[] memory);
    function getPoolsByDEX(address dexRouter) external view returns (address[] memory);
    function getDefaultPool() external view returns (address);
    function getPoolLiquidity(address poolAddress) external view returns (uint256);
    function getPoolWeight(address poolAddress) external view returns (uint256);
}
