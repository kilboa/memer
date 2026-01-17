// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";
import {TierManagementLib} from "../../src/libraries/TierManagementLib.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title MockMemerUSDTierManager
 * @notice A controllable mock implementation of IMemerUSDTierManager for testing
 * @dev Provides predictable behavior for testing MemerFeatures integration
 */
contract MockMemerUSDTierManager is IMemerUSDTierManager {
    /* State Variables */
    mapping(address => uint8) private mockTiers;
    mapping(address => uint256) private mockLastTxTime;
    mapping(address => uint256) private mockContiguousHoldingStart;
    mapping(address => uint256) private mockGraduationScores;
    mapping(uint8 => USDTierConfig) private mockTierConfigs;
    mapping(address => NetPositionWindow) private mockNetPositions;

    uint256 private mockETHUSDPrice = 2000 * 1e18; // $2000 ETH default
    uint256 private mockMemerUSDPrice = 1 * 1e15; // $0.001 MEMER default
    address private mockPoolAddress = address(0x1234);
    address private mockPriceFeedAddress = address(0x5678);

    /* Events */
    event MockTierSet(address indexed wallet, uint8 tier);
    event MockCooldownSet(uint8 tier, uint256 cooldownPeriod);
    event MockPriceSet(uint256 ethUsdPrice, uint256 memerUsdPrice);

    constructor() {
        // Initialize default tier configurations
        mockTierConfigs[0] = USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50
            maxDailyUSD: 250 * 1e18, // $250
            cooldownPeriod: 1 hours, // 1 hour
            graduationScore: 0 // Starting tier
        });

        mockTierConfigs[1] = USDTierConfig({
            maxTradeUSD: 200 * 1e18, // $200
            maxDailyUSD: 1000 * 1e18, // $1000
            cooldownPeriod: 30 minutes, // 30 minutes
            graduationScore: 250 // Days × USD Balance ≥ 250
        });

        mockTierConfigs[2] = USDTierConfig({
            maxTradeUSD: 1000 * 1e18, // $1000
            maxDailyUSD: 5000 * 1e18, // $5000
            cooldownPeriod: 0, // No cooldown
            graduationScore: 1250 // Days × USD Balance ≥ 1250
        });
    }

    /* Test Control Functions */
    function setUserTier(address wallet, uint8 tier) external {
        mockTiers[wallet] = tier;
        emit MockTierSet(wallet, tier);
    }

    function setCooldownPeriod(uint8 tier, uint256 cooldownPeriod) external {
        mockTierConfigs[tier].cooldownPeriod = cooldownPeriod;
        emit MockCooldownSet(tier, cooldownPeriod);
    }

    function setMockPrices(uint256 ethUsdPrice, uint256 memerUsdPrice) external {
        mockETHUSDPrice = ethUsdPrice;
        mockMemerUSDPrice = memerUsdPrice;
        emit MockPriceSet(ethUsdPrice, memerUsdPrice);
    }

    function setGraduationScore(address wallet, uint256 score) external {
        mockGraduationScores[wallet] = score;
    }

    function setContiguousHoldingStart(address wallet, uint256 timestamp) external {
        mockContiguousHoldingStart[wallet] = timestamp;
    }

    function setTierConfig(uint8 tier, USDTierConfig memory config) external {
        mockTierConfigs[tier] = config;
    }

    /* Price Functions */
    function getETHUSDPrice() external view override returns (uint256) {
        return mockETHUSDPrice;
    }

    function getMemerUSDPrice() external view override returns (uint256) {
        return mockMemerUSDPrice;
    }

    function convertUSDToMEMER(uint256 usdAmount) external view override returns (uint256) {
        if (mockMemerUSDPrice == 0) return 0;
        return (usdAmount * 1e18) / mockMemerUSDPrice;
    }

    function convertMEMERToUSD(uint256 memerAmount) external view override returns (uint256) {
        return (memerAmount * mockMemerUSDPrice) / 1e18;
    }

    /* Cooldown Functions */
    function validateCooldown(address wallet) external view override returns (bool) {
        uint8 tier = mockTiers[wallet];
        USDTierConfig memory tierConfig = mockTierConfigs[tier];

        // Institutional tier has no cooldown
        if (tierConfig.cooldownPeriod == 0) return true;

        uint256 lastTx = mockLastTxTime[wallet];
        // First transaction is always allowed
        if (lastTx == 0) return true;

        return block.timestamp >= lastTx + tierConfig.cooldownPeriod;
    }

    function updateLastTransactionTime(address wallet) external override {
        mockLastTxTime[wallet] = block.timestamp;
    }

    function getCooldownRemaining(address wallet) external view override returns (uint256) {
        uint8 tier = mockTiers[wallet];
        USDTierConfig memory tierConfig = mockTierConfigs[tier];

        // Institutional tier has no cooldown
        if (tierConfig.cooldownPeriod == 0) return 0;

        uint256 lastTx = mockLastTxTime[wallet];
        // First transaction has no cooldown
        if (lastTx == 0) return 0;

        uint256 elapsed = block.timestamp - lastTx;
        return elapsed >= tierConfig.cooldownPeriod ? 0 : tierConfig.cooldownPeriod - elapsed;
    }

    function getLastTransactionTime(address wallet) external view override returns (uint256) {
        return mockLastTxTime[wallet];
    }

    /* Graduation Functions */
    function calculateGraduationScore(address wallet) external view override returns (uint256) {
        // Return pre-set score for testing, or calculate simple version
        if (mockGraduationScores[wallet] > 0) {
            return mockGraduationScores[wallet];
        }

        // Simple calculation for testing
        uint256 holdingStart = mockContiguousHoldingStart[wallet];
        if (holdingStart == 0) return 0;

        uint256 daysHeld = (block.timestamp - holdingStart) / 1 days;
        // Assume 1000 MEMER balance for testing
        uint256 balanceUSD = 1000 * mockMemerUSDPrice / 1e18;

        return (daysHeld * balanceUSD) / 1e18;
    }

    function evaluateAndUpgradeTier(address wallet) external override {
        // Simple tier upgrade logic for testing
        uint256 score = this.calculateGraduationScore(wallet);
        uint8 currentTier = mockTiers[wallet];

        if (currentTier == 0 && score >= mockTierConfigs[1].graduationScore) {
            mockTiers[wallet] = 1;
        } else if (currentTier == 1 && score >= mockTierConfigs[2].graduationScore) {
            mockTiers[wallet] = 2;
        }
    }

    function updateContiguousHolding(address wallet, uint256 newBalance) external override {
        if (newBalance == 0) {
            mockContiguousHoldingStart[wallet] = 0;
        } else if (mockContiguousHoldingStart[wallet] == 0) {
            mockContiguousHoldingStart[wallet] = block.timestamp;
        }
    }

    /* Tier Configuration Functions */
    function setETHUSDPriceFeed(address newPriceFeed) external override {
        mockPriceFeedAddress = newPriceFeed;
    }

    function updateUSDTierConfig(uint8 tier, USDTierConfig memory newConfig) external override {
        mockTierConfigs[tier] = newConfig;
    }

    /* View Functions */
    function getUSDTierConfig(uint8 tier) external view override returns (USDTierConfig memory) {
        return mockTierConfigs[tier];
    }

    function getETHUSDPriceFeedAddress() external view override returns (address) {
        return mockPriceFeedAddress;
    }

    function getGraduationTracking(address wallet)
        external
        view
        override
        returns (uint256 contiguousHoldingStart, uint8 maxTierAchieved)
    {
        return (mockContiguousHoldingStart[wallet], mockTiers[wallet]);
    }

    /* Frontend Helper Functions */
    function previewTierAfterTransaction(
        address wallet,
        int256 /* transactionAmount */
    )
        external
        view
        override
        returns (uint8 newTier, uint256 graduationScore, uint256 daysUntilNextTier)
    {
        // Simplified for testing
        newTier = mockTiers[wallet];
        graduationScore = this.calculateGraduationScore(wallet);
        daysUntilNextTier = 0; // Simplified
    }

    function getCurrentTierLimits(address wallet)
        external
        view
        override
        returns (
            uint256 maxTradeUSD,
            uint256 maxDailyUSD,
            uint256 usedDailyUSD,
            uint256 cooldownRemaining,
            uint256 globalLimitUSD
        )
    {
        uint8 tier = mockTiers[wallet];
        USDTierConfig memory tierConfig = mockTierConfigs[tier];

        maxTradeUSD = tierConfig.maxTradeUSD;
        maxDailyUSD = tierConfig.maxDailyUSD;

        // Calculate actual cooldown remaining
        if (tierConfig.cooldownPeriod == 0) {
            cooldownRemaining = 0;
        } else {
            uint256 lastTx = mockLastTxTime[wallet];
            if (lastTx == 0) {
                cooldownRemaining = 0;
            } else {
                uint256 elapsed = block.timestamp - lastTx;
                cooldownRemaining = elapsed >= tierConfig.cooldownPeriod ? 0 : tierConfig.cooldownPeriod - elapsed;
            }
        }

        // Mock values for testing
        usedDailyUSD = 0;
        globalLimitUSD = 10000 * 1e18; // $10,000 mock global limit
    }

    function _getTierName(uint8 tier) internal pure returns (string memory) {
        return TierManagementLib.getTierName(tier);
    }

    /* Daily Usage Tracking Functions */
    function updateDailyUsage(address wallet, uint256 usdAmount) external override {
        // Mock implementation - no-op for testing
    }

    function getDailyUsage(
        address /* wallet */
    )
        external
        pure
        override
        returns (uint256)
    {
        // Mock implementation - return 0 for testing
        return 0;
    }

    function validateDailyLimit(
        address,
        /* wallet */
        uint256 /* usdAmount */
    )
        external
        pure
        override
        returns (bool)
    {
        // Mock implementation - always return true for testing
        return true;
    }

    /* Net Position Tracking Functions */
    function validateNetPositionLimit(
        address,
        /* wallet */
        int256 /* positionChange */
    )
        external
        pure
        override
        returns (bool)
    {
        // Mock implementation - always return true for testing
        return true;
    }

    function updateNetPosition(address wallet, int256 positionChange) external override {
        // Mock implementation - update mock tracking
        NetPositionWindow storage window = mockNetPositions[wallet];
        if (block.timestamp > window.windowStartTime + 24 hours) {
            window.netPosition = positionChange;
            window.windowStartTime = block.timestamp;
        } else {
            window.netPosition += positionChange;
        }
        window.lastUpdateTime = block.timestamp;
    }

    function getNetPosition(address wallet) external view override returns (int256) {
        NetPositionWindow memory window = mockNetPositions[wallet];

        // If more than 24 hours since window start, position is effectively 0
        if (block.timestamp > window.windowStartTime + 24 hours) {
            return 0;
        }

        return window.netPosition;
    }

    function getNetPositionWindow(address wallet) external view override returns (NetPositionWindow memory) {
        return mockNetPositions[wallet];
    }

    /* Transfer Validation Functions */
    function validateAndUpdateTransferLimits(
        address wallet,
        uint256,
        /* amountUSD */
        int256 positionChange
    )
        external
        override
    {
        // Mock implementation - update last transaction time and net position
        mockLastTxTime[wallet] = block.timestamp;
        this.updateNetPosition(wallet, positionChange);
    }

    function getUserTier(address wallet) external view override returns (uint8) {
        return mockTiers[wallet];
    }

    function getWalletActivity(address user)
        external
        view
        override
        returns (
            int256 netBurstPosition,
            uint256 burstStartTime,
            int256 netDailyPosition,
            uint256 dailyStartTime,
            uint8 currentTier,
            uint256 lastTierEvalTime
        )
    {
        return (
            0, // netBurstPosition - mock
            0, // burstStartTime - mock
            0, // netDailyPosition - mock
            block.timestamp / 1 days * 1 days, // dailyStartTime - start of current day
            mockTiers[user], // currentTier
            mockLastTxTime[user] // lastTierEvalTime
        );
    }

    /* Burst Detection Functions */
    function updateBurstTracking(
        address,
        /* wallet */
        uint256 /* amountUSD */
    )
        external
        override
    {
        // Mock implementation - no-op for testing
    }

    function getBurstHistory(
        address /* wallet */
    )
        external
        pure
        override
        returns (BurstEvent[10] memory)
    {
        // Mock implementation - return empty array
        BurstEvent[10] memory emptyHistory;
        return emptyHistory;
    }

    function getActiveBurst(
        address /* wallet */
    )
        external
        pure
        override
        returns (BurstEvent memory activeBurst, bool inActiveBurst)
    {
        // Mock implementation - return empty burst
        return (activeBurst, false);
    }

    function getBurstStatistics(
        address /* wallet */
    )
        external
        pure
        override
        returns (BurstStatistics memory)
    {
        // Mock implementation - return empty statistics
        return BurstStatistics({
            totalBursts: 0, totalTransactions: 0, totalVolumeUSD: 0, averageBurstLength: 0, lastBurstTime: 0
        });
    }

    function shouldMonitorBurst(address wallet) external view override returns (bool) {
        // Mock implementation - monitor institutional tier wallets
        return mockTiers[wallet] == 2; // Institutional tier
    }

    /* Pool Configuration Functions */
    function getConfiguredPools() external view override returns (address[] memory) {
        // Mock implementation - return single pool
        address[] memory pools = new address[](1);
        pools[0] = mockPoolAddress;
        return pools;
    }

    function getDefaultPool() external view override returns (address) {
        return mockPoolAddress;
    }

    function getMemerUSDPriceForPool(
        address /* poolAddress */
    )
        external
        view
        override
        returns (uint256)
    {
        return mockMemerUSDPrice;
    }

    function getPoolConfig(
        address /* poolAddress */
    )
        external
        pure
        override
        returns (DEXPoolConfig memory)
    {
        // Mock implementation - return empty config
        return DEXPoolConfig({dexRouter: address(0), dexName: "MockDEX"});
    }

    function getPoolLiquidity(
        address /* poolAddress */
    )
        external
        pure
        override
        returns (uint256)
    {
        // Mock implementation - return mock liquidity
        return 1000000 * 1e18;
    }

    function getPoolWeight(
        address /* poolAddress */
    )
        external
        pure
        override
        returns (uint256)
    {
        return 100;
    }

    function getPoolsByDEX(
        address /* dexRouter */
    )
        external
        view
        override
        returns (address[] memory)
    {
        // Mock implementation - return single pool
        address[] memory pools = new address[](1);
        pools[0] = mockPoolAddress;
        return pools;
    }

    function getProgressInfo(address wallet) external view override returns (ProgressInfo memory) {
        uint8 currentTier = mockTiers[wallet];
        uint256 score = this.calculateGraduationScore(wallet);
        uint256 holdingStart = mockContiguousHoldingStart[wallet];
        uint256 daysHeld = holdingStart > 0 ? (block.timestamp - holdingStart) / 1 days : 0;

        return ProgressInfo({
            currentScore: score,
            nextTierThreshold: currentTier < 2 ? mockTierConfigs[currentTier + 1].graduationScore : 0,
            daysHeld: daysHeld,
            currentBalanceUSD: 1000 * mockMemerUSDPrice / 1e18, // Mock 1000 MEMER balance
            dailyScoreIncrease: 1000 * mockMemerUSDPrice / 1e18, // Simplified
            estimatedDaysToNextTier: 0 // Simplified for mock
        });
    }

    function getTierInfo(address wallet) external view override returns (TierInfo memory) {
        uint8 tier = mockTiers[wallet];

        return TierInfo({
            currentTier: tier,
            maxTierAchieved: tier, // Simplified - assume current is max
            timeInCurrentTier: 0, // Mock value
            tierName: _getTierName(tier),
            contiguousHoldingStart: mockContiguousHoldingStart[wallet]
        });
    }
}
