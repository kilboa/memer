// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@ozupgradeable/contracts/access/OwnableUpgradeable.sol";
import {IMemerUSDTierManager} from "./interfaces/IMemerUSDTierManager.sol";
import {BurstDetectionLib} from "./libraries/BurstDetectionLib.sol";
import {DEXPricingLib, DEXPoolConfig} from "./libraries/DEXPricingLib.sol";
import {TierManagementLib} from "./libraries/TierManagementLib.sol";
import {console} from "forge-std/console.sol";
import {
    AggregatorV3Interface
} from "lib/chainlink-brownie-contracts/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title MemerUSDTierManager
 * @dev Manages USD-based tier system with Chainlink price feeds
 */
contract MemerUSDTierManager is IMemerUSDTierManager, UUPSUpgradeable, OwnableUpgradeable {
    /* Error Codes */
    error MemerUSDTierManager__PriceFeedFailed();
    error MemerUSDTierManager__InvalidPriceFeed();
    error MemerUSDTierManager__PoolNotSet();
    error MemerUSDTierManager__InvalidPool();
    error MemerUSDTierManager__InvalidTier();
    // error MemerUSDTierManager__InvalidParams(); // Deprecated
    error MemerUSDTierManager__ScoreDecrease();
    error MemerUSDTierManager__InvalidMemerCore();
    error MemerUSDTierManager__Unauthorized();

    // Errors defined in IMemerUSDTierManager are inherited and should not be redefined here:
    // - MemerUSDTierManager__ExceedsTradeLimit
    // - MemerUSDTierManager__ExceedsDailyLimit
    // - MemerUSDTierManager__CooldownActive
    // - MemerUSDTierManager__InsufficientTierForAmount
    // - MemerUSDTierManager__InvalidTierConfig

    error MemerUSDTierManager__ParamTooHigh(string parameter, uint256 value, uint256 maximum);
    error MemerUSDTierManager__InvalidAddress();

    /* Constants */
    uint8 private constant TIER_RETAIL = 0;
    uint8 private constant TIER_VERIFIED = 1;
    uint8 private constant TIER_INSTITUTIONAL = 2;
    uint8 private constant MAX_TIERS = 3;

    /* Burst Detection Constants */
    uint256 private constant BURST_WINDOW = 30; // seconds
    uint256 private constant MAX_BURST_DURATION = 600; // 10 minutes
    uint8 private constant MAX_STORED_BURSTS = 10;

    /* NEW: Configurable Safety Bounds for Governance */
    uint256 private s_maxTradeLimit = 10000 * 1e18; // $10K max per trade (configurable)
    uint256 private s_maxDailyLimit = 50000 * 1e18; // $50K max per day (configurable)
    uint256 private s_maxCooldownPeriod = 24 hours; // 24 hour max cooldown (configurable)

    /* NEW: Pool-Based Pricing Configuration */
    mapping(address => DEXPoolConfig) private s_poolConfigs; // poolAddress => config
    // SECURITY NOTE: This mapping is intentionally not explicitly initialized
    // Solidity mappings are auto-initialized with empty arrays for each key
    // It's populated via configurePool() -> _addPoolToDEX() and actively used throughout the contract
    // Slither Detection: Flags as "uninitialized" but this is standard Solidity pattern
    mapping(address => address[]) private s_dexToPoolsMap; // dexRouter => pools[]
    address[] private s_configuredPools; // All configured pool addresses
    address private s_defaultPool; // Fallback pool address
    address private s_wethAddress; // WETH address for balanceOf() calls

    /* State Variables */
    IERC20 private s_memerCore;
    AggregatorV3Interface private s_ethUsdPriceFeed;
    bool private s_isProductionNetwork; // NEW: Environment-based validation flag
    mapping(uint8 => USDTierConfig) private s_usdTierConfigs;
    mapping(address => GraduationTracking) private s_graduationTracking;
    mapping(address => uint256) private s_lastTransactionTime; // Cooldown tracking
    mapping(address => NetPositionWindow) private s_netPositions; // 24-hour rolling net position tracking
    mapping(address => WalletBurstTracking) private s_burstTracking; // Burst detection tracking
    address private s_memerFeatures; // Authorized caller
    address private s_memerController; // Authorized caller

    // Storage gap for upgrade safety
    uint256[40] private __gap; // Reduced by 10 for new mappings

    /* Events */
    event MemerFeaturesUpdated(address indexed oldFeatures, address indexed newFeatures);
    event MemerControllerUpdated(address indexed oldController, address indexed newController);

    // Enhanced governance events
    event USDTierConfigUpdatedEnhanced(
        uint8 indexed tier,
        uint256 maxTradeUSD,
        uint256 maxDailyUSD,
        uint256 cooldownPeriod,
        uint256 graduationScore,
        address indexed updater,
        uint256 timestamp
    );

    event SafetyBoundsUpdated(
        uint256 oldMaxTrade,
        uint256 oldMaxDaily,
        uint256 oldMaxCooldown,
        uint256 newMaxTrade,
        uint256 newMaxDaily,
        uint256 newMaxCooldown
    );

    // NEW: Pool-specific pricing events
    event PoolConfigured(address indexed poolAddress, address indexed dexRouter, string dexName);
    event DefaultPoolUpdated(address indexed oldDefault, address indexed newDefault);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initializes the contract
     * @param _memerCore Address of the MemerCore contract
     * @param _memerFeatures Address of the MemerFeatures contract
     * @param _wethAddress Address of WETH token for the network
     * @param _chainlinkEthUsdFeed Address of Chainlink ETH/USD price feed for the network
     * @param initialOwner Initial owner of the contract
     */
    function initialize(
        address _memerCore,
        address _memerFeatures,
        address _wethAddress,
        address _chainlinkEthUsdFeed,
        address initialOwner
    ) public initializer {
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();

        if (_memerCore == address(0)) revert MemerUSDTierManager__InvalidMemerCore();
        if (_memerFeatures == address(0)) revert MemerUSDTierManager__Unauthorized();
        if (_chainlinkEthUsdFeed == address(0)) revert MemerUSDTierManager__InvalidPriceFeed();

        s_memerCore = IERC20(_memerCore);
        s_memerFeatures = _memerFeatures;

        // Set Chainlink price feed from parameter
        s_ethUsdPriceFeed = AggregatorV3Interface(_chainlinkEthUsdFeed);

        // Set production network flag based on chain ID
        // Base Mainnet (8453) or Base Sepolia (84532) = production networks
        s_isProductionNetwork = (block.chainid == 8453 || block.chainid == 84532);

        // Initialize safety bounds for governance
        s_maxTradeLimit = 10000 * 1e18; // $10K max per trade (configurable)
        s_maxDailyLimit = 50000 * 1e18; // $50K max per day (configurable)
        s_maxCooldownPeriod = 24 hours; // 24 hour max cooldown (configurable)

        // Set WETH address from parameter (supports all networks)
        s_wethAddress = _wethAddress;

        // Initialize USD-based tier system
        _initializeUSDTierSystem();
    }

    /**
     * @dev Initialize USD-based tier system with Chainlink integration
     */
    function _initializeUSDTierSystem() private {
        // Note: Chainlink price feed is now set in initialize() from deployment config
        // This eliminates hardcoded addresses and supports multiple networks

        // Configure USD-based tier parameters
        s_usdTierConfigs[TIER_RETAIL] = USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50 per trade
            maxDailyUSD: 250 * 1e18, // $250 per day
            cooldownPeriod: 1 hours, // 1 hour cooldown
            graduationScore: 0 // Starting tier, no graduation needed
        });

        s_usdTierConfigs[TIER_VERIFIED] = USDTierConfig({
            maxTradeUSD: 200 * 1e18, // $200 per trade
            maxDailyUSD: 1000 * 1e18, // $1000 per day
            cooldownPeriod: 30 minutes, // 30 minute cooldown
            graduationScore: 250 // Days × USD Balance ≥ 250
        });

        s_usdTierConfigs[TIER_INSTITUTIONAL] = USDTierConfig({
            maxTradeUSD: 1000 * 1e18, // $1000 per trade
            maxDailyUSD: 5000 * 1e18, // $5000 per day
            cooldownPeriod: 0, // No cooldown
            graduationScore: 1250 // Days × USD Balance ≥ 1250
        });
    }

    /* Modifiers */
    modifier onlyAuthorized() {
        if (msg.sender != s_memerFeatures && msg.sender != s_memerController && msg.sender != owner()) {
            revert MemerUSDTierManager__Unauthorized();
        }
        _;
    }

    /* Price Functions */
    function getETHUSDPrice() public view returns (uint256) {
        if (address(s_ethUsdPriceFeed) == address(0)) {
            revert MemerUSDTierManager__InvalidPriceFeed();
        }

        // SECURITY FIX: Properly handle all return values from Chainlink price feed
        try s_ethUsdPriceFeed.latestRoundData() returns (
            uint80 roundId, int256 price, uint256, /* startedAt */ uint256 updatedAt, uint80 answeredInRound
        ) {
            // Always validate price > 0 (critical for all environments)
            if (price <= 0) revert MemerUSDTierManager__PriceFeedFailed();

            // Apply strict validation only on production networks (Base Mainnet/Sepolia)
            if (s_isProductionNetwork) {
                if (updatedAt == 0) revert MemerUSDTierManager__PriceFeedFailed();
                if (roundId == 0) revert MemerUSDTierManager__PriceFeedFailed();
                if (answeredInRound < roundId) revert MemerUSDTierManager__PriceFeedFailed();
                if (block.timestamp - updatedAt > 3600) revert MemerUSDTierManager__PriceFeedFailed(); // 1 hour staleness check
            }
            // For local/test environments (chainId 31337), skip strict validation

            return uint256(price) * 1e10; // Convert from 8 to 18 decimals
        } catch {
            revert MemerUSDTierManager__PriceFeedFailed();
        }
    }

    function getMemerUSDPrice() public view returns (uint256) {
        // Use dynamic weighted average across all configured pools
        return _calculateDynamicWeightedPrice();
    }

    /**
     * @notice Calculate dynamic liquidity-weighted price across all pools
     * @return USD price of MEMER token (18 decimals)
     */
    function _calculateDynamicWeightedPrice() internal view returns (uint256) {
        uint256 totalValue = 0;
        uint256 totalLiquidity = 0;

        for (uint256 i = 0; i < s_configuredPools.length; i++) {
            address pool = s_configuredPools[i];

            // Get token balances using ERC20 balanceOf()
            uint256 memerBalance = s_memerCore.balanceOf(pool);
            uint256 wethBalance = IERC20(s_wethAddress).balanceOf(pool);

            // Skip pools with no liquidity (self-excluding)
            if (memerBalance == 0 || wethBalance == 0) continue;

            // Calculate USD liquidity for this pool
            uint256 ethUsdPrice = getETHUSDPrice();
            uint256 poolLiquidityUSD = (wethBalance * ethUsdPrice) / 1e18;

            // Calculate MEMER/USD price from this pool
            // Price = (WETH balance × ETH/USD price) / MEMER balance
            uint256 poolPrice = (wethBalance * ethUsdPrice) / memerBalance;

            // Add weighted contribution
            totalValue += poolPrice * poolLiquidityUSD;
            totalLiquidity += poolLiquidityUSD;
        }

        // Fallback if all pools are empty or not configured
        if (totalLiquidity == 0) {
            require(s_defaultPool != address(0), "No default pool set");
            return _calculatePriceFromPool(s_defaultPool);
        }

        return totalValue / totalLiquidity;
    }

    /**
     * @notice Get MEMER/USD price from a specific pool
     * @param poolAddress Address of the pool to get price from
     * @return USD price of MEMER token (18 decimals)
     */
    function getMemerUSDPriceForPool(address poolAddress) public view returns (uint256) {
        return _calculatePriceFromPool(poolAddress);
    }

    /**
     * @notice Internal function to calculate price from a specific pool
     * @param poolAddress Address of the pool to calculate price from
     * @return USD price of MEMER token (18 decimals)
     */
    function _calculatePriceFromPool(address poolAddress) internal view returns (uint256) {
        return DEXPricingLib.calculatePriceFromPool(poolAddress, s_memerCore, this.getETHUSDPrice);
    }

    function convertUSDToMEMER(uint256 usdAmount) external view returns (uint256) {
        uint256 memerUsdPrice = getMemerUSDPrice();
        // SECURITY NOTE: This comparison is LEGITIMATE and SECURE because:
        // 1. We use <= instead of == to handle dust amounts and invalid prices
        // 2. This protects against division by zero and invalid price data
        // 3. 1e12 threshold (0.000001 USD) is a reasonable dust limit for price validation
        if (memerUsdPrice <= 1e12) return 0; // Below 0.000001 USD considered invalid
        return (usdAmount * 1e18) / memerUsdPrice;
    }

    function convertMEMERToUSD(uint256 memerAmount) public view returns (uint256) {
        uint256 memerUsdPrice = getMemerUSDPrice();
        return (memerAmount * memerUsdPrice) / 1e18;
    }

    /* Net Position Tracking Functions */
    /**
     * @notice Validate if a transaction would exceed 24-hour net position limits
     * @param wallet Address to validate for
     * @param positionChange Position change in USD (positive for buying, negative for selling)
     * @return true if transaction is within 24-hour net position limits
     */
    function validateNetPositionLimit(address wallet, int256 positionChange) public view returns (bool) {
        return TierManagementLib.validateNetPositionLimit(
            wallet, positionChange, s_graduationTracking, s_usdTierConfigs, s_netPositions
        );
    }

    /**
     * @notice Update net position tracking for 24-hour rolling window
     * @param wallet Address to update tracking for
     * @param positionChange Position change in USD (positive for buying, negative for selling)
     */
    function updateNetPosition(address wallet, int256 positionChange) public onlyAuthorized {
        TierManagementLib.updateNetPosition(wallet, positionChange, s_netPositions);
    }

    /**
     * @notice Get current net position for a wallet
     * @param wallet Address to get net position for
     * @return Current net position in USD (positive = net buyer, negative = net seller)
     */
    function getNetPosition(address wallet) external view returns (int256) {
        NetPositionWindow memory window = s_netPositions[wallet];

        // If more than 24 hours since window start, position is effectively 0
        if (block.timestamp > window.windowStartTime + 24 hours) {
            return 0;
        }

        return window.netPosition;
    }

    /**
     * @notice Get complete net position window information
     * @param wallet Address to get window info for
     * @return window Complete NetPositionWindow struct
     */
    function getNetPositionWindow(address wallet) external view returns (NetPositionWindow memory) {
        return s_netPositions[wallet];
    }

    /**
     * @notice Helper function to get absolute value of signed integer
     * @param value Signed integer value
     * @return Absolute value as unsigned integer
     */
    function _abs(int256 value) internal pure returns (uint256) {
        return value >= 0 ? uint256(value) : uint256(-value);
    }

    /* Legacy Functions for Compatibility */
    /**
     * @notice Get current daily usage for a wallet (legacy compatibility)
     * @param wallet Address to check daily usage for
     * @return Current daily usage in USD (absolute value of net position)
     */
    function getDailyUsage(address wallet) external view returns (uint256) {
        return _abs(this.getNetPosition(wallet));
    }

    /**
     * @notice Update daily usage for a wallet (legacy compatibility)
     * @param wallet Address to update usage for
     * @param usdAmount USD amount to add to daily usage
     */
    function updateDailyUsage(address wallet, uint256 usdAmount) external onlyAuthorized {
        // Legacy compatibility - convert to net position update
        // Assume this is a sell transaction (negative position change)
        this.updateNetPosition(wallet, -int256(usdAmount));
    }

    /**
     * @notice Validate if a transaction would exceed daily limits (legacy compatibility)
     * @param wallet Address to validate for
     * @param usdAmount USD amount of the proposed transaction
     * @return true if transaction is within daily limits
     */
    function validateDailyLimit(address wallet, uint256 usdAmount) external view returns (bool) {
        // For legacy compatibility, assume this is a sell transaction (negative position change)
        return this.validateNetPositionLimit(wallet, -int256(usdAmount));
    }

    /* Cooldown Functions */
    /**
     * @notice Validate if a wallet can make a transaction based on cooldown period
     * @param wallet Address to check cooldown for
     * @return true if wallet can transact, false if still in cooldown
     */
    function validateCooldown(address wallet) public view returns (bool) {
        return TierManagementLib.validateCooldown(wallet, s_graduationTracking, s_usdTierConfigs, s_lastTransactionTime);
    }

    /**
     * @notice Update the last transaction time for a wallet
     * @param wallet Address to update transaction time for
     */
    function updateLastTransactionTime(address wallet) public onlyAuthorized {
        s_lastTransactionTime[wallet] = block.timestamp;
    }

    /**
     * @notice Get remaining cooldown time for a wallet
     * @param wallet Address to check cooldown remaining for
     * @return Remaining cooldown time in seconds, 0 if no cooldown
     */
    function getCooldownRemaining(address wallet) external view returns (uint256) {
        GraduationTracking storage tracking = s_graduationTracking[wallet];
        USDTierConfig memory tierConfig = s_usdTierConfigs[tracking.maxTierAchieved];

        // Institutional tier has no cooldown
        if (tierConfig.cooldownPeriod == 0) return 0;

        uint256 lastTx = s_lastTransactionTime[wallet];
        // First transaction has no cooldown
        if (lastTx == 0) return 0;

        uint256 elapsed = block.timestamp - lastTx;
        return elapsed >= tierConfig.cooldownPeriod ? 0 : tierConfig.cooldownPeriod - elapsed;
    }

    /**
     * @notice Get the last transaction time for a wallet
     * @param wallet Address to get last transaction time for
     * @return Last transaction timestamp
     */
    function getLastTransactionTime(address wallet) external view returns (uint256) {
        return s_lastTransactionTime[wallet];
    }

    /* Graduation Functions */
    function calculateGraduationScore(address wallet) public view returns (uint256) {
        return
            TierManagementLib.calculateGraduationScore(
                wallet, s_memerCore, s_graduationTracking, this.convertMEMERToUSD
            );
    }

    function evaluateAndUpgradeTier(address wallet) public onlyAuthorized {
        TierManagementLib.evaluateAndUpgradeTier(
            wallet, s_memerCore, s_graduationTracking, s_usdTierConfigs, this.convertMEMERToUSD
        );
    }

    function updateContiguousHolding(address wallet, uint256 newBalance) public onlyAuthorized {
        TierManagementLib.updateContiguousHolding(wallet, newBalance, s_graduationTracking);
    }

    /* Transfer Validation Functions */
    /**
     * @notice Complete transfer validation and tracking update
     * @param wallet Address to validate and update
     * @param amountUSD USD amount of the transaction
     * @param positionChange Position change for tracking (positive for buying, negative for selling)
     */
    function validateAndUpdateTransferLimits(address wallet, uint256 amountUSD, int256 positionChange)
        external
        onlyAuthorized
    {
        // Update tier evaluation first
        evaluateAndUpgradeTier(wallet);

        // Validate transaction limits
        _validateTransactionLimits(wallet, amountUSD, positionChange);

        // Update all tracking
        _updateAllTracking(wallet, amountUSD, positionChange);
    }

    /**
     * @notice Internal function to validate transaction limits
     * @param wallet Address to validate
     * @param amountUSD USD amount of the transaction
     * @param positionChange Position change for tracking
     */
    function _validateTransactionLimits(address wallet, uint256 amountUSD, int256 positionChange) internal view {
        TierManagementLib.validateTransactionLimits(
            wallet,
            amountUSD,
            positionChange,
            s_graduationTracking,
            s_usdTierConfigs,
            s_netPositions,
            s_lastTransactionTime
        );
    }

    /**
     * @notice Internal function to update all tracking
     * @param wallet Address to update tracking for
     * @param positionChange Position change for tracking
     *
     * @dev Burst tracking is NOT done here because this function is called during validation,
     * before we know if the transaction will succeed. Burst tracking happens in
     * MemerController._monitorBurstActivity() which is only called AFTER validation succeeds.
     * This ensures only successful transactions are counted in burst detection.
     */
    function _updateAllTracking(
        address wallet,
        uint256,
        /* amountUSD */
        int256 positionChange
    )
        internal
    {
        // Update state tracking (net position, time, holding)
        updateNetPosition(wallet, positionChange);
        updateLastTransactionTime(wallet);
        updateContiguousHolding(wallet, s_memerCore.balanceOf(wallet));

        // NOTE: Burst tracking intentionally NOT here - see function @dev comment above
    }

    /**
     * @notice Get user's current tier
     * @param wallet Address to get tier for
     * @return Current tier of the user
     */
    function getUserTier(address wallet) external view returns (uint8) {
        return s_graduationTracking[wallet].maxTierAchieved;
    }

    /**
     * @notice Get wallet activity information including burst tracking
     * @param user Address to get activity for
     * @return netBurstPosition Current burst volume (0 if no active burst)
     * @return burstStartTime Start time of active burst (0 if no active burst)
     * @return netDailyPosition Current daily net position in USD
     * @return dailyStartTime Current day timestamp
     * @return currentTier User's current tier
     * @return lastTierEvalTime Last transaction time
     */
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
        )
    {
        // Cache storage reads to reduce stack usage
        NetPositionWindow memory window = s_netPositions[user];
        GraduationTracking storage tracking = s_graduationTracking[user];

        // Get current net position (0 if window expired)
        netDailyPosition = block.timestamp > window.windowStartTime + 24 hours ? int256(0) : window.netPosition;

        // Get burst information - inline to reduce variables
        if (s_burstTracking[user].inActiveBurst) {
            netBurstPosition = int256(s_burstTracking[user].activeBurst.totalVolumeUSD);
            burstStartTime = s_burstTracking[user].activeBurst.startTime;
        } else {
            netBurstPosition = 0;
            burstStartTime = 0;
        }

        return (
            netBurstPosition,
            burstStartTime,
            netDailyPosition,
            window.windowStartTime,
            tracking.maxTierAchieved,
            s_lastTransactionTime[user]
        );
    }

    /* Tier Configuration Functions */
    function setETHUSDPriceFeed(address newPriceFeed) external onlyOwner {
        if (newPriceFeed == address(0)) {
            revert MemerUSDTierManager__InvalidPriceFeed();
        }

        // SECURITY FIX: Properly handle all return values from Chainlink price feed validation
        try AggregatorV3Interface(newPriceFeed).latestRoundData() returns (
            uint80 roundId, int256 price, uint256, /* startedAt */ uint256 updatedAt, uint80 answeredInRound
        ) {
            // Always validate price > 0 (critical for all environments)
            if (price <= 0) revert MemerUSDTierManager__PriceFeedFailed();

            // Apply strict validation only on production networks (Base Mainnet/Sepolia)
            if (s_isProductionNetwork) {
                if (updatedAt == 0) revert MemerUSDTierManager__PriceFeedFailed();
                if (roundId == 0) revert MemerUSDTierManager__PriceFeedFailed();
                if (answeredInRound < roundId) revert MemerUSDTierManager__PriceFeedFailed();
                if (block.timestamp - updatedAt > 3600) revert MemerUSDTierManager__PriceFeedFailed(); // 1 hour staleness check
            }
            // For local/test environments (chainId 31337), skip strict validation
        } catch {
            revert MemerUSDTierManager__PriceFeedFailed();
        }

        address oldPriceFeed = address(s_ethUsdPriceFeed);
        s_ethUsdPriceFeed = AggregatorV3Interface(newPriceFeed);

        emit ETHUSDPriceFeedUpdated(oldPriceFeed, newPriceFeed);
    }

    function updateUSDTierConfig(uint8 tier, USDTierConfig memory newConfig) external onlyOwner {
        // Existing validations (preserved)
        if (tier >= MAX_TIERS) {
            revert MemerUSDTierManager__InvalidTier();
        }

        if (newConfig.maxTradeUSD == 0 || newConfig.maxDailyUSD == 0) {
            revert MemerUSDTierManager__InvalidTierConfig("Limits must be greater than zero");
        }

        if (newConfig.maxDailyUSD < newConfig.maxTradeUSD) {
            revert MemerUSDTierManager__InvalidTierConfig("Daily limit must be >= trade limit");
        }

        USDTierConfig storage currentConfig = s_usdTierConfigs[tier];
        if (newConfig.graduationScore < currentConfig.graduationScore) {
            revert MemerUSDTierManager__ScoreDecrease();
        }

        // NEW: Simple bounds checking for safety
        if (newConfig.maxTradeUSD > s_maxTradeLimit) {
            revert MemerUSDTierManager__ParamTooHigh("maxTradeUSD", newConfig.maxTradeUSD, s_maxTradeLimit);
        }
        if (newConfig.maxDailyUSD > s_maxDailyLimit) {
            revert MemerUSDTierManager__ParamTooHigh("maxDailyUSD", newConfig.maxDailyUSD, s_maxDailyLimit);
        }
        if (newConfig.cooldownPeriod > s_maxCooldownPeriod) {
            revert MemerUSDTierManager__ParamTooHigh("cooldownPeriod", newConfig.cooldownPeriod, s_maxCooldownPeriod);
        }

        // Update configuration
        s_usdTierConfigs[tier] = newConfig;

        // Enhanced event with change details
        emit USDTierConfigUpdatedEnhanced(
            tier,
            newConfig.maxTradeUSD,
            newConfig.maxDailyUSD,
            newConfig.cooldownPeriod,
            newConfig.graduationScore,
            msg.sender,
            block.timestamp
        );
    }

    /* View Functions */
    function getUSDTierConfig(uint8 tier) external view returns (USDTierConfig memory) {
        if (tier >= MAX_TIERS) {
            revert MemerUSDTierManager__InvalidTier();
        }
        return s_usdTierConfigs[tier];
    }

    function getETHUSDPriceFeedAddress() external view returns (address) {
        return address(s_ethUsdPriceFeed);
    }

    function getGraduationTracking(address wallet)
        external
        view
        returns (uint256 contiguousHoldingStart, uint8 maxTierAchieved)
    {
        GraduationTracking storage tracking = s_graduationTracking[wallet];
        return (tracking.contiguousHoldingStart, tracking.maxTierAchieved);
    }

    /* Frontend Helper Functions */
    function previewTierAfterTransaction(address wallet, int256 transactionAmount)
        external
        view
        returns (uint8 newTier, uint256 graduationScore, uint256 daysUntilNextTier)
    {
        return TierManagementLib.previewTierAfterTransaction(
            wallet, transactionAmount, s_memerCore, s_graduationTracking, s_usdTierConfigs, this.convertMEMERToUSD
        );
    }

    function getCurrentTierLimits(address wallet)
        external
        view
        returns (
            uint256 maxTradeUSD,
            uint256 maxDailyUSD,
            uint256 usedDailyUSD,
            uint256 cooldownRemaining,
            uint256 globalLimitUSD
        )
    {
        uint8 tier = s_graduationTracking[wallet].maxTierAchieved;
        USDTierConfig memory tierConfig = s_usdTierConfigs[tier];

        maxTradeUSD = tierConfig.maxTradeUSD;
        maxDailyUSD = tierConfig.maxDailyUSD;

        // Use existing getter instead of duplicating logic
        cooldownRemaining = this.getCooldownRemaining(wallet);

        // Use existing getter for daily usage
        usedDailyUSD = this.getDailyUsage(wallet);

        // Get global limit from MemerFeatures if available
        if (s_memerFeatures != address(0)) {
            try IMemerFeatures(s_memerFeatures).getTransferLimits() returns (
                IMemerFeatures.TransferLimits memory limits
            ) {
                // Convert maxTransferAmount (in tokens) to USD
                globalLimitUSD = convertMEMERToUSD(limits.maxTransferAmount);
            } catch {
                globalLimitUSD = 0;
            }
        } else {
            globalLimitUSD = 0;
        }
    }

    function getTierInfo(address wallet) external view returns (TierInfo memory) {
        GraduationTracking storage tracking = s_graduationTracking[wallet];
        uint8 currentTier = tracking.maxTierAchieved;

        return TierInfo({
            currentTier: currentTier,
            maxTierAchieved: tracking.maxTierAchieved,
            timeInCurrentTier: tracking.contiguousHoldingStart > 0
                ? block.timestamp - tracking.contiguousHoldingStart
                : 0,
            tierName: _getTierName(currentTier),
            contiguousHoldingStart: tracking.contiguousHoldingStart
        });
    }

    function getProgressInfo(address wallet) external view returns (ProgressInfo memory) {
        GraduationTracking storage tracking = s_graduationTracking[wallet];
        uint8 currentTier = tracking.maxTierAchieved;

        uint256 currentScore = calculateGraduationScore(wallet);
        uint256 currentBalanceUSD = convertMEMERToUSD(s_memerCore.balanceOf(wallet));
        uint256 daysHeld =
            tracking.contiguousHoldingStart > 0 ? (block.timestamp - tracking.contiguousHoldingStart) / 1 days : 0;
        uint256 dailyIncrease = currentBalanceUSD / 1e18;

        uint256 nextThreshold = 0;
        uint256 estimatedDays = 0;
        if (currentTier < TIER_INSTITUTIONAL) {
            nextThreshold = s_usdTierConfigs[currentTier + 1].graduationScore;
            if (dailyIncrease > 0 && nextThreshold > currentScore) {
                estimatedDays = (nextThreshold - currentScore) / dailyIncrease;
            }
        }

        return ProgressInfo({
            currentScore: currentScore,
            nextTierThreshold: nextThreshold,
            daysHeld: daysHeld,
            currentBalanceUSD: currentBalanceUSD,
            dailyScoreIncrease: dailyIncrease,
            estimatedDaysToNextTier: estimatedDays
        });
    }

    function updateBurstTracking(address wallet, uint256 amountUSD) external onlyAuthorized {
        // Only monitor institutional tier and whitelisted wallets
        if (!this.shouldMonitorBurst(wallet)) return;
        BurstDetectionLib.updateBurstTracking(s_burstTracking[wallet], amountUSD, wallet);
    }

    function _getTierName(uint8 tier) internal pure returns (string memory) {
        return TierManagementLib.getTierName(tier);
    }

    /* Burst Detection Functions */
    /**
     * @notice Get burst history for a wallet
     * @param wallet Address to get burst history for
     * @return Array of last 10 completed bursts
     */
    function getBurstHistory(address wallet) external view returns (BurstEvent[10] memory) {
        return s_burstTracking[wallet].completedBursts;
    }

    /**
     * @notice Get active burst information for a wallet
     * @param wallet Address to get active burst for
     * @return activeBurst Current active burst
     * @return inActiveBurst Whether wallet is currently in an active burst
     */
    function getActiveBurst(address wallet) external view returns (BurstEvent memory activeBurst, bool inActiveBurst) {
        WalletBurstTracking storage tracking = s_burstTracking[wallet];
        return (tracking.activeBurst, tracking.inActiveBurst);
    }

    /**
     * @notice Get burst statistics for a wallet
     * @param wallet Address to get statistics for
     * @return statistics Aggregated burst statistics
     */
    function getBurstStatistics(address wallet) external view returns (BurstStatistics memory statistics) {
        return BurstDetectionLib.getBurstStatistics(s_burstTracking[wallet]);
    }

    /**
     * @notice Check if a wallet should be monitored for burst detection
     * @param wallet Address to check
     * @return true if wallet should be monitored
     */
    function shouldMonitorBurst(address wallet) public view returns (bool) {
        // Monitor all institutional tier wallets
        uint8 tier = s_graduationTracking[wallet].maxTierAchieved;
        if (tier == TIER_INSTITUTIONAL) {
            return true;
        }

        // Also monitor whitelisted wallets (for testing and special cases)
        if (s_memerFeatures != address(0)) {
            try IMemerFeatures(s_memerFeatures).whitelist(wallet) returns (bool isWhitelisted) {
                if (isWhitelisted) {
                    return true;
                }
            } catch {
                // If call fails, continue with other checks
            }
        }

        return false;
    }

    /* Pool Management Functions */
    /**
     * @notice Configure a pool for price calculations
     * @param poolAddress Address of the MEMER/WETH pool
     * @param dexRouter Address of the DEX router (metadata for grouping)
     * @param dexName Human-readable name for UI display
     */
    function configurePool(address poolAddress, address dexRouter, string memory dexName) external onlyOwner {
        require(poolAddress != address(0), "Invalid pool address");
        require(dexRouter != address(0), "Invalid DEX router");

        // Validate pool contains MEMER token
        DEXPricingLib.validatePoolContainsMemer(poolAddress, s_memerCore);

        // Get old config to check if DEX changed
        DEXPoolConfig storage oldConfig = s_poolConfigs[poolAddress];
        address oldRouter = oldConfig.dexRouter;

        // Update pool configuration
        s_poolConfigs[poolAddress] = DEXPoolConfig({dexRouter: dexRouter, dexName: dexName});

        // Update DEX-to-pools mapping
        if (oldRouter != address(0) && oldRouter != dexRouter) {
            // Remove from old DEX's pool list
            _removePoolFromDEX(oldRouter, poolAddress);
        }

        if (dexRouter != address(0)) {
            // Add to new DEX's pool list (if not already there)
            _addPoolToDEX(dexRouter, poolAddress);
        }

        // Add to configured pools list if not already there
        bool exists = false;
        for (uint256 i = 0; i < s_configuredPools.length; i++) {
            if (s_configuredPools[i] == poolAddress) {
                exists = true;
                break;
            }
        }
        if (!exists) {
            s_configuredPools.push(poolAddress);
        }

        emit PoolConfigured(poolAddress, dexRouter, dexName);
    }

    /**
     * @notice Set the default pool for fallback price calculations
     * @param poolAddress Address of the pool to use as default
     */
    function setDefaultPool(address poolAddress) external onlyOwner {
        require(poolAddress != address(0), "Invalid pool address");
        require(s_poolConfigs[poolAddress].dexRouter != address(0), "Pool not configured");

        address oldDefault = s_defaultPool;
        s_defaultPool = poolAddress;

        emit DefaultPoolUpdated(oldDefault, poolAddress);
    }

    /**
     * @notice Get configuration for a specific pool
     * @param poolAddress Address of the pool
     * @return Pool configuration
     */
    function getPoolConfig(address poolAddress) external view returns (DEXPoolConfig memory) {
        return s_poolConfigs[poolAddress];
    }

    /**
     * @notice Get all configured pool addresses
     * @return Array of configured pool addresses
     */
    function getConfiguredPools() external view returns (address[] memory) {
        return s_configuredPools;
    }

    /**
     * @notice Get all pools configured for a specific DEX
     * @param dexRouter Address of the DEX router
     * @return Array of pool addresses for this DEX
     */
    function getPoolsByDEX(address dexRouter) external view returns (address[] memory) {
        return s_dexToPoolsMap[dexRouter];
    }

    /**
     * @notice Get the current default pool address
     * @return Address of the default pool
     */
    function getDefaultPool() external view returns (address) {
        return s_defaultPool;
    }

    /**
     * @notice Internal helper to calculate pool liquidity
     * @param poolAddress Address of the pool
     * @return USD value of liquidity in pool (18 decimals)
     */
    function _getPoolLiquidityInternal(address poolAddress) internal view returns (uint256) {
        uint256 memerBalance = s_memerCore.balanceOf(poolAddress);
        uint256 wethBalance = IERC20(s_wethAddress).balanceOf(poolAddress);

        if (memerBalance == 0 || wethBalance == 0) return 0;

        uint256 ethUsdPrice = getETHUSDPrice();
        return (wethBalance * ethUsdPrice) / 1e18;
    }

    /**
     * @notice Get USD liquidity for a specific pool (external wrapper)
     * @param poolAddress Address of the pool
     * @return USD value of liquidity in pool (18 decimals)
     */
    function getPoolLiquidity(address poolAddress) external view returns (uint256) {
        return _getPoolLiquidityInternal(poolAddress);
    }

    /**
     * @notice Calculate a pool's weight based on its liquidity share
     * @param poolAddress Address of the pool to calculate weight for
     * @return Weight as basis points (10000 = 100%)
     */
    function getPoolWeight(address poolAddress) external view returns (uint256) {
        uint256 poolLiquidity = _getPoolLiquidityInternal(poolAddress);

        if (poolLiquidity == 0) return 0;

        // Calculate total liquidity across all pools
        uint256 totalLiquidity = 0;
        for (uint256 i = 0; i < s_configuredPools.length; i++) {
            uint256 liquidity = _getPoolLiquidityInternal(s_configuredPools[i]);
            totalLiquidity += liquidity;
        }

        if (totalLiquidity == 0) return 0;

        // Return weight in basis points (10000 = 100%)
        return (poolLiquidity * 10000) / totalLiquidity;
    }

    /**
     * @notice Add a pool to a DEX's pool list
     * @param dexRouter DEX router address
     * @param poolAddress Pool address to add
     */
    function _addPoolToDEX(address dexRouter, address poolAddress) internal {
        address[] storage pools = s_dexToPoolsMap[dexRouter];

        // Check if already exists
        for (uint256 i = 0; i < pools.length; i++) {
            if (pools[i] == poolAddress) {
                return; // Already in list
            }
        }

        // Add to list
        pools.push(poolAddress);
    }

    /**
     * @notice Remove a pool from a DEX's pool list
     * @param dexRouter DEX router address
     * @param poolAddress Pool address to remove
     */
    function _removePoolFromDEX(address dexRouter, address poolAddress) internal {
        address[] storage pools = s_dexToPoolsMap[dexRouter];

        for (uint256 i = 0; i < pools.length; i++) {
            if (pools[i] == poolAddress) {
                // Move last element to current position and pop
                pools[i] = pools[pools.length - 1];
                pools.pop();
                break;
            }
        }
    }

    /* Governance Functions */
    /**
     * @notice Update safety bounds for tier configuration limits
     * @param newMaxTrade New maximum trade limit in USD (18 decimals)
     * @param newMaxDaily New maximum daily limit in USD (18 decimals)
     * @param newMaxCooldown New maximum cooldown period in seconds
     */
    function updateSafetyBounds(uint256 newMaxTrade, uint256 newMaxDaily, uint256 newMaxCooldown) external onlyOwner {
        // Absolute upper limits to prevent completely removing safety
        require(newMaxTrade <= 1000000 * 1e18, "Trade limit too high"); // $1M absolute max
        require(newMaxDaily <= 5000000 * 1e18, "Daily limit too high"); // $5M absolute max
        require(newMaxCooldown <= 7 days, "Cooldown too long"); // 1 week absolute max
        require(newMaxDaily >= newMaxTrade, "Daily must be >= trade"); // Basic sanity check

        uint256 oldMaxTrade = s_maxTradeLimit;
        uint256 oldMaxDaily = s_maxDailyLimit;
        uint256 oldMaxCooldown = s_maxCooldownPeriod;

        s_maxTradeLimit = newMaxTrade;
        s_maxDailyLimit = newMaxDaily;
        s_maxCooldownPeriod = newMaxCooldown;

        emit SafetyBoundsUpdated(oldMaxTrade, oldMaxDaily, oldMaxCooldown, newMaxTrade, newMaxDaily, newMaxCooldown);
    }

    /**
     * @notice Get current safety bounds
     * @return maxTradeLimit Current maximum trade limit
     * @return maxDailyLimit Current maximum daily limit
     * @return maxCooldownPeriod Current maximum cooldown period
     */
    function getSafetyBounds()
        external
        view
        returns (uint256 maxTradeLimit, uint256 maxDailyLimit, uint256 maxCooldownPeriod)
    {
        return (s_maxTradeLimit, s_maxDailyLimit, s_maxCooldownPeriod);
    }

    function updateMemerFeatures(address newMemerFeatures) external onlyOwner {
        if (newMemerFeatures == address(0)) revert MemerUSDTierManager__InvalidAddress();
        address oldFeatures = s_memerFeatures;
        s_memerFeatures = newMemerFeatures;
        emit MemerFeaturesUpdated(oldFeatures, newMemerFeatures);
    }

    function updateMemerController(address newMemerController) external onlyOwner {
        if (newMemerController == address(0)) revert MemerUSDTierManager__InvalidAddress();
        address oldController = s_memerController;
        s_memerController = newMemerController;
        emit MemerControllerUpdated(oldController, newMemerController);
    }

    /* Testing Functions */
    /**
     * @notice Set user tier for testing purposes only
     * @param wallet Address to set tier for
     * @param tier Tier to set (0=RETAIL, 1=VERIFIED, 2=INSTITUTIONAL)
     */
    function setUserTierForTesting(address wallet, uint8 tier) external onlyOwner {
        require(tier < MAX_TIERS, "Invalid tier");
        s_graduationTracking[wallet].maxTierAchieved = tier;

        // Initialize contiguous holding start if not set
        if (s_graduationTracking[wallet].contiguousHoldingStart == 0) {
            s_graduationTracking[wallet].contiguousHoldingStart = uint248(block.timestamp);
        }
    }

    /**
     * @notice Reset burst tracking for testing purposes only
     * @param wallet Address to reset burst tracking for
     */
    function resetBurstTrackingForTesting(address wallet) external onlyOwner {
        delete s_burstTracking[wallet];
    }

    /* Upgrade Control */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}

// Simple interface for DEX pair interaction
interface IUniswapV2Pair {
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

// Simple interface for MemerFeatures interaction
interface IMemerFeatures {
    struct TransferLimits {
        uint256 maxTransferAmount;
        uint256 maxWalletAmount;
        uint256 maxTransferAmountInitial;
        uint256 maxTransferAmountFinal;
        uint256 transferAmountGrowthInterval;
        uint256 lastTransferAmountGrowthTime;
    }

    function whitelist(address account) external view returns (bool);
    function getTransferLimits() external view returns (TransferLimits memory);
}
