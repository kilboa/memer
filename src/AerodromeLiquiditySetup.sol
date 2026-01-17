// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@aerodrome/lib/openzeppelin-contracts/contracts/security/ReentrancyGuard.sol";
import {console} from "forge-std/console.sol";
import {AerodromeLiquidityLib} from "./libraries/AerodromeLiquidityLib.sol";
import {
    IAerodromeFactory,
    IAerodromePool,
    IAerodromePoolExtended,
    IAerodromeGauge,
    IAerodromeFees,
    IERC20Extended
} from "./interfaces/IAerodromeInterfaces.sol";

/**
 * @title AerodromeLiquiditySetup
 * @dev Contract for managing liquidity provisioning for MEMER token on Aerodrome
 */
contract AerodromeLiquiditySetup is AccessControl, ReentrancyGuard {
    /* Data Structures */
    struct PoolHealth {
        address pool;
        address token0;
        address token1;
        uint256 reserve0;
        uint256 reserve1;
        uint256 lpBalance;
        uint256 lpTotalSupply;
        uint256 sharePercentage; // Our share of the pool (basis points)
        uint256 estimatedValue0; // Our estimated token0 value
        uint256 estimatedValue1; // Our estimated token1 value
        uint256 unclaimedFees0;
        uint256 unclaimedFees1;
        bool isStable;
        uint256 lastUpdated;
    }

    struct PortfolioSummary {
        uint256 totalPools;
        uint256 totalLPTokens;
        uint256 totalValueETH;
        uint256 totalUnclaimedFeesETH;
        uint256 averagePoolShare; // Average share across all pools
        uint256 lastUpdated;
    }

    struct AutoCompoundConfig {
        bool enabled;
        uint256 minFeeThresholdETH; // Minimum fee value to trigger compounding
        uint256 gasMultiplier; // Minimum multiple of gas costs (e.g., 3)
        uint256 minCompoundInterval; // Minimum time between compounds (e.g., 1 day)
        uint256 maxSlippageBps; // Maximum slippage in basis points (e.g., 100 = 1%)
        address targetPool; // Pool to reinvest fees into (can be different from source)
        uint256 lastCompoundTime; // Timestamp of last compound
    }

    /* Custom Errors */
    error AerodromeLiquiditySetup__InvalidMemerTokenAddress();
    error AerodromeLiquiditySetup__InvalidBaseTokenAddress();
    error AerodromeLiquiditySetup__InvalidAerodromeRouterAddress();
    error AerodromeLiquiditySetup__InvalidManagerAddress();
    error AerodromeLiquiditySetup__MemerApprAmtNotAboveZero();
    error AerodromeLiquiditySetup__BaseTknApprAmtNotAboveZero();
    error AerodromeLiquiditySetup__MemerApprFailed();
    error AerodromeLiquiditySetup__BaseTknApprFailed();
    error AerodromeLiquiditySetup__MemerAmtNotAboveZero();
    error AerodromeLiquiditySetup__BaseAmtNotAboveZero();
    error AerodromeLiquiditySetup__InvalidDeadline();
    error AerodromeLiquiditySetup__InsufficientMemerBalance();
    error AerodromeLiquiditySetup__InsufficientBaseTknBalance();
    error AerodromeLiquiditySetup__InvalidTokenAddress();
    error AerodromeLiquiditySetup__InvalidRecipientAddress();
    error AerodromeLiquiditySetup__TransferAmountMustBePositive();
    error AerodromeLiquiditySetup__TransferFailed();
    error AerodromeLiquiditySetup__RecoveryAmountMustBePositive();

    bytes32 public constant LIQUIDITY_MANAGER_ROLE = keccak256("LIQUIDITY_MANAGER_ROLE");

    IERC20 public s_memerToken;
    IERC20 public s_baseToken;
    IAerodromeFactory public s_aerodromeFactory;

    /* LP Token Tracking */
    mapping(address => uint256) private s_lpTokenBalances; // pool -> LP balance
    address[] private s_poolsWithLiquidity;
    mapping(address => bool) private s_poolExists; // track if pool is in array

    /* Fee Management State */
    mapping(address => AutoCompoundConfig) public s_autoCompoundConfigs;
    uint256 public s_globalLastCompoundTime;

    /* Events */
    event LiquidityAdded(uint256 memerAmount, uint256 baseAmount, uint256 liquidity);
    event TokensApproved(address indexed token, address indexed spender, uint256 amount);
    event TokensTransferred(address indexed token, address indexed recipient, uint256 amount);
    event ERC20Recovered(address indexed token, uint256 amount);

    // Fee management events
    event FeesCollected(address indexed pool, uint256 amount0, uint256 amount1, uint256 timestamp);
    event FeesReinvested(
        address indexed pool, uint256 amount0, uint256 amount1, uint256 liquidityAdded, uint256 timestamp
    );
    event AllFeesCollected(uint256 totalAmount0, uint256 totalAmount1, uint256 timestamp);
    event AutoCompoundExecuted(address indexed pool, uint256 feeValueETH, uint256 liquidityAdded, uint256 timestamp);

    // Configuration events
    event AutoCompoundingEnabled(address indexed pool, uint256 threshold, uint256 gasMultiplier, uint256 interval);
    event AutoCompoundingDisabled(address indexed pool);
    event AutoCompoundConfigUpdated(address indexed pool, uint256 newThreshold, uint256 newInterval);

    // Pool management events
    event PoolHealthUpdated(address indexed pool, uint256 newSharePercentage, uint256 estimatedValueETH);
    event LiquidityOptimized(address indexed fromPool, address indexed toPool, uint256 amount);

    // Operational events
    event CallerIncentivePaid(address indexed caller, address indexed pool, uint256 incentiveAmount);
    event EmergencyWithdrawal(address indexed pool, uint256 lpAmount, address recipient);

    constructor(address _memerToken, address _baseToken, address _aerodromeFactory, address initialManager) {
        // Comprehensive address validation
        if (_memerToken == address(0)) {
            revert AerodromeLiquiditySetup__InvalidMemerTokenAddress();
        }
        if (_baseToken == address(0)) {
            revert AerodromeLiquiditySetup__InvalidBaseTokenAddress();
        }
        if (_aerodromeFactory == address(0)) {
            revert AerodromeLiquiditySetup__InvalidAerodromeRouterAddress();
        }
        if (initialManager == address(0)) {
            revert AerodromeLiquiditySetup__InvalidManagerAddress();
        }

        s_memerToken = IERC20(_memerToken);
        s_baseToken = IERC20(_baseToken);
        s_aerodromeFactory = IAerodromeFactory(_aerodromeFactory);

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(LIQUIDITY_MANAGER_ROLE, initialManager);
    }

    /*//////////////////////////////////////////////////////////////
                        FEE MANAGEMENT FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Get unclaimed fees for a specific pool
     * @param pool Address of the Aerodrome pool
     * @return fee0 Unclaimed fees for token0
     * @return fee1 Unclaimed fees for token1
     */
    function getUnclaimedFees(address pool) external view returns (uint256 fee0, uint256 fee1) {
        require(s_poolExists[pool], "Pool not managed by this contract");

        try IAerodromePoolExtended(pool).pendingFees() returns (uint256 _fee0, uint256 _fee1) {
            return (_fee0, _fee1);
        } catch {
            // Fallback: estimate based on LP share and pool reserves
            return _estimateFeesFromReserves(pool);
        }
    }

    /**
     * @notice Get total unclaimed fees across all pools
     * @return totalFee0 Total unclaimed fees for all token0s
     * @return totalFee1 Total unclaimed fees for all token1s
     */
    function getTotalUnclaimedFees() external view returns (uint256 totalFee0, uint256 totalFee1) {
        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            (uint256 fee0, uint256 fee1) = this.getUnclaimedFees(s_poolsWithLiquidity[i]);
            totalFee0 += fee0;
            totalFee1 += fee1;
        }
    }

    /**
     * @notice Check if fee collection is economically viable for a pool
     * @param pool Pool address to check
     * @param gasThresholdMultiplier Minimum multiple of gas costs (e.g., 3)
     * @return isViable True if fees justify gas costs
     * @return feeValueETH Estimated ETH value of fees
     */
    function isFeeCollectionViable(address pool, uint256 gasThresholdMultiplier)
        external
        view
        returns (bool isViable, uint256 feeValueETH)
    {
        (uint256 fee0, uint256 fee1) = this.getUnclaimedFees(pool);

        // Convert fees to ETH equivalent using pool reserves
        feeValueETH = _convertFeesToETH(pool, fee0, fee1);

        // Estimate gas costs (claim + reinvest ≈ 150k gas for Aerodrome)
        uint256 estimatedGasCost = 150000 * tx.gasprice;

        isViable = feeValueETH >= (estimatedGasCost * gasThresholdMultiplier);
    }

    /**
     * @notice Collect fees from a specific pool
     * @param pool Address of the pool to collect fees from
     * @return claimed0 Amount of token0 fees collected
     * @return claimed1 Amount of token1 fees collected
     */
    function collectPoolFees(address pool)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        nonReentrant
        returns (uint256 claimed0, uint256 claimed1)
    {
        require(s_poolExists[pool], "Pool not managed by this contract");

        // Get balances before claiming
        address token0 = IAerodromePool(pool).token0();
        address token1 = IAerodromePool(pool).token1();
        uint256 balance0Before = IERC20(token0).balanceOf(address(this));
        uint256 balance1Before = IERC20(token1).balanceOf(address(this));

        // Claim fees from pool
        try IAerodromePoolExtended(pool).claimFees() returns (uint256 _claimed0, uint256 _claimed1) {
            claimed0 = _claimed0;
            claimed1 = _claimed1;
        } catch {
            // Fallback: manual fee collection if direct method fails
            (claimed0, claimed1) = _manualFeeCollection(pool);
        }

        // Verify fees were actually received
        uint256 balance0After = IERC20(token0).balanceOf(address(this));
        uint256 balance1After = IERC20(token1).balanceOf(address(this));

        uint256 actualClaimed0 = balance0After - balance0Before;
        uint256 actualClaimed1 = balance1After - balance1Before;

        emit FeesCollected(pool, actualClaimed0, actualClaimed1, block.timestamp);

        return (actualClaimed0, actualClaimed1);
    }

    /**
     * @notice Collect fees from all managed pools
     * @return totalClaimed0 Total token0 fees collected across all pools
     * @return totalClaimed1 Total token1 fees collected across all pools
     */
    function collectAllFees()
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        nonReentrant
        returns (uint256 totalClaimed0, uint256 totalClaimed1)
    {
        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            (uint256 claimed0, uint256 claimed1) = this.collectPoolFees(s_poolsWithLiquidity[i]);
            totalClaimed0 += claimed0;
            totalClaimed1 += claimed1;
        }

        emit AllFeesCollected(totalClaimed0, totalClaimed1, block.timestamp);
    }

    /**
     * @notice Collect and reinvest fees back into a specific pool
     * @param pool Pool to reinvest fees into
     * @param minToken0 Minimum token0 for slippage protection
     * @param minToken1 Minimum token1 for slippage protection
     * @return liquidityAdded Amount of LP tokens received from reinvestment
     */
    function collectAndReinvestFees(address pool, uint256 minToken0, uint256 minToken1)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        nonReentrant
        returns (uint256 liquidityAdded)
    {
        // Step 1: Collect fees from the pool
        (uint256 collectedToken0, uint256 collectedToken1) = this.collectPoolFees(pool);

        // Step 2: Optimize token ratio for reinvestment
        (uint256 optimalToken0, uint256 optimalToken1) =
            _optimizeTokenRatioForPool(pool, collectedToken0, collectedToken1);

        // Step 3: Add liquidity back to the pool
        liquidityAdded = _addLiquidityToPool(pool, optimalToken0, optimalToken1, minToken0, minToken1);

        emit FeesReinvested(pool, optimalToken0, optimalToken1, liquidityAdded, block.timestamp);
    }

    /*//////////////////////////////////////////////////////////////
                        POOL HEALTH MONITORING
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Get comprehensive health metrics for a specific pool
     * @param pool Address of the pool to analyze
     * @return health Complete health data for the pool
     */
    function getPoolHealth(address pool) external view returns (PoolHealth memory health) {
        require(s_poolExists[pool], "Pool not managed");

        // Get basic pool info
        health.pool = pool;
        health.token0 = IAerodromePool(pool).token0();
        health.token1 = IAerodromePool(pool).token1();
        health.isStable = IAerodromePool(pool).stable();

        // Get reserves and LP info
        (health.reserve0, health.reserve1,) = IAerodromePool(pool).getReserves();
        health.lpBalance = s_lpTokenBalances[pool];
        health.lpTotalSupply = IERC20(pool).totalSupply();

        // Calculate our share percentage (in basis points)
        if (health.lpTotalSupply > 0) {
            health.sharePercentage = (health.lpBalance * 10000) / health.lpTotalSupply;
        }

        // Estimate our token values based on LP share
        if (health.sharePercentage > 0) {
            health.estimatedValue0 = (health.reserve0 * health.sharePercentage) / 10000;
            health.estimatedValue1 = (health.reserve1 * health.sharePercentage) / 10000;
        }

        // Get unclaimed fees
        (health.unclaimedFees0, health.unclaimedFees1) = this.getUnclaimedFees(pool);

        health.lastUpdated = block.timestamp;
    }

    /**
     * @notice Get health metrics for all managed pools
     * @return healthArray Array of health data for all pools
     */
    function getAllPoolsHealth() external view returns (PoolHealth[] memory healthArray) {
        healthArray = new PoolHealth[](s_poolsWithLiquidity.length);

        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            healthArray[i] = this.getPoolHealth(s_poolsWithLiquidity[i]);
        }
    }

    /**
     * @notice Get comprehensive portfolio summary
     * @return summary Complete portfolio overview
     */
    function getPortfolioSummary() external view returns (PortfolioSummary memory summary) {
        summary.totalPools = s_poolsWithLiquidity.length;
        summary.lastUpdated = block.timestamp;

        uint256 totalShareSum = 0;

        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            PoolHealth memory health = this.getPoolHealth(s_poolsWithLiquidity[i]);

            summary.totalLPTokens += health.lpBalance;
            totalShareSum += health.sharePercentage;

            // Convert values to ETH equivalent for total calculation
            uint256 poolValueETH = _convertPoolValueToETH(health.pool, health.estimatedValue0, health.estimatedValue1);
            summary.totalValueETH += poolValueETH;

            // Add unclaimed fees value
            uint256 feesValueETH = _convertFeesToETH(health.pool, health.unclaimedFees0, health.unclaimedFees1);
            summary.totalUnclaimedFeesETH += feesValueETH;
        }

        // Calculate average pool share
        if (summary.totalPools > 0) {
            summary.averagePoolShare = totalShareSum / summary.totalPools;
        }
    }

    /*//////////////////////////////////////////////////////////////
                        AUTO-COMPOUND SYSTEM
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Enable automatic fee compounding for a pool
     * @param pool Pool to enable auto-compounding for
     * @param minFeeThresholdETH Minimum ETH value of fees before compounding
     * @param gasMultiplier Minimum multiple of gas costs
     * @param minInterval Minimum seconds between compounds
     * @param targetPool Pool to reinvest fees into (use pool address for same pool)
     */
    function enableAutoCompounding(
        address pool,
        uint256 minFeeThresholdETH,
        uint256 gasMultiplier,
        uint256 minInterval,
        address targetPool
    ) external onlyRole(LIQUIDITY_MANAGER_ROLE) {
        require(s_poolExists[pool], "Pool not managed");
        require(targetPool != address(0), "Invalid target pool");
        require(minFeeThresholdETH > 0, "Threshold must be positive");
        require(gasMultiplier >= 2, "Gas multiplier too low");
        require(minInterval >= 3600, "Minimum interval is 1 hour");

        s_autoCompoundConfigs[pool] = AutoCompoundConfig({
            enabled: true,
            minFeeThresholdETH: minFeeThresholdETH,
            gasMultiplier: gasMultiplier,
            minCompoundInterval: minInterval,
            maxSlippageBps: 100, // 1% max slippage
            targetPool: targetPool,
            lastCompoundTime: block.timestamp
        });

        emit AutoCompoundingEnabled(pool, minFeeThresholdETH, gasMultiplier, minInterval);
    }

    /**
     * @notice Disable automatic fee compounding for a pool
     * @param pool Pool to disable auto-compounding for
     */
    function disableAutoCompounding(address pool) external onlyRole(LIQUIDITY_MANAGER_ROLE) {
        require(s_autoCompoundConfigs[pool].enabled, "Auto-compounding not enabled");

        s_autoCompoundConfigs[pool].enabled = false;

        emit AutoCompoundingDisabled(pool);
    }

    /**
     * @notice Update auto-compound configuration for a pool
     * @param pool Pool to update configuration for
     * @param newThreshold New minimum fee threshold in ETH
     * @param newInterval New minimum interval between compounds
     */
    function updateAutoCompoundConfig(address pool, uint256 newThreshold, uint256 newInterval)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
    {
        require(s_autoCompoundConfigs[pool].enabled, "Auto-compounding not enabled");
        require(newThreshold > 0, "Threshold must be positive");
        require(newInterval >= 3600, "Minimum interval is 1 hour");

        s_autoCompoundConfigs[pool].minFeeThresholdETH = newThreshold;
        s_autoCompoundConfigs[pool].minCompoundInterval = newInterval;

        emit AutoCompoundConfigUpdated(pool, newThreshold, newInterval);
    }

    /**
     * @notice Auto-compound fees when they reach economic threshold
     * @param pool Pool to check and compound
     * @param feeThresholdETH Minimum ETH value of fees before compounding
     * @param gasMultiplier Minimum multiple of gas costs (recommended: 3)
     * @return compounded True if fees were compounded
     * @return liquidityAdded Amount of liquidity added
     */
    function autoCompoundFees(address pool, uint256 feeThresholdETH, uint256 gasMultiplier)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        returns (bool compounded, uint256 liquidityAdded)
    {
        // Check if fee collection is economically viable
        (bool isViable, uint256 feeValueETH) = this.isFeeCollectionViable(pool, gasMultiplier);

        if (!isViable || feeValueETH < feeThresholdETH) {
            return (false, 0);
        }

        // Perform auto-compounding with minimal slippage (1%)
        uint256 minToken0 = (feeValueETH * 49) / 100; // ~49% token0 (accounting for price impact)
        uint256 minToken1 = 0; // token1 minimum can be 0 for fee reinvestment

        liquidityAdded = this.collectAndReinvestFees(pool, minToken0, minToken1);

        emit AutoCompoundExecuted(pool, feeValueETH, liquidityAdded, block.timestamp);
        return (true, liquidityAdded);
    }

    /**
     * @notice Public function to trigger auto-compounding (can be called by anyone)
     * @param pool Pool to attempt auto-compounding for
     * @return success True if auto-compounding was executed
     * @return liquidityAdded Amount of liquidity added
     * @dev SECURITY: nonReentrant prevents reentrancy attacks during state updates
     */
    function triggerAutoCompound(address pool) external nonReentrant returns (bool success, uint256 liquidityAdded) {
        AutoCompoundConfig storage config = s_autoCompoundConfigs[pool];
        require(config.enabled, "Auto-compounding disabled for pool");

        // Check time-based constraints
        require(block.timestamp >= config.lastCompoundTime + config.minCompoundInterval, "Too soon to compound");

        // Execute auto-compounding
        (success, liquidityAdded) = this.autoCompoundFees(pool, config.minFeeThresholdETH, config.gasMultiplier);

        if (success) {
            config.lastCompoundTime = block.timestamp;
            s_globalLastCompoundTime = block.timestamp;

            // Optional: Provide small incentive to caller (0.1% of fees)
            _provideCallerIncentive(msg.sender, pool, liquidityAdded);
        }
    }

    /**
     * @notice Get auto-compound configuration for a pool
     * @param pool Pool to get configuration for
     * @return config Auto-compound configuration
     */
    function getAutoCompoundConfig(address pool) external view returns (AutoCompoundConfig memory config) {
        return s_autoCompoundConfigs[pool];
    }

    /**
     * @notice Check if auto-compounding is ready to be triggered for a pool
     * @param pool Pool to check
     * @return isReady True if auto-compounding can be triggered
     * @return timeUntilReady Seconds until auto-compounding is ready (0 if ready)
     * @return feeValueETH Current estimated fee value in ETH
     */
    function isAutoCompoundReady(address pool)
        external
        view
        returns (bool isReady, uint256 timeUntilReady, uint256 feeValueETH)
    {
        AutoCompoundConfig memory config = s_autoCompoundConfigs[pool];

        if (!config.enabled) {
            return (false, type(uint256).max, 0);
        }

        // Check time constraint
        uint256 timeSinceLastCompound = block.timestamp - config.lastCompoundTime;
        if (timeSinceLastCompound < config.minCompoundInterval) {
            timeUntilReady = config.minCompoundInterval - timeSinceLastCompound;
            return (false, timeUntilReady, 0);
        }

        // Check economic viability
        (bool isViable, uint256 _feeValueETH) = this.isFeeCollectionViable(pool, config.gasMultiplier);
        feeValueETH = _feeValueETH;

        isReady = isViable && feeValueETH >= config.minFeeThresholdETH;
        timeUntilReady = isReady ? 0 : type(uint256).max;
    }

    /*//////////////////////////////////////////////////////////////
                        UI SUPPORT FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    struct DetailedPoolInfo {
        address pool;
        address token0;
        address token1;
        string token0Symbol;
        string token1Symbol;
        bool isStable;
        uint256 reserve0;
        uint256 reserve1;
        uint256 lpBalance;
        uint256 lpTotalSupply;
        uint256 sharePercentage;
        uint256 estimatedValue0;
        uint256 estimatedValue1;
        uint256 unclaimedFees0;
        uint256 unclaimedFees1;
        bool autoCompoundEnabled;
        uint256 lastCompoundTime;
        uint256 estimatedValueETH;
        uint256 unclaimedFeesETH;
    }

    struct PortfolioOverview {
        uint256 totalPools;
        uint256 totalLPTokens;
        uint256 totalValueETH;
        uint256 totalUnclaimedFeesETH;
        uint256 averagePoolShare;
        DetailedPoolInfo[] pools;
        uint256 lastUpdated;
        uint256 autoCompoundingPools;
        uint256 readyToCompoundPools;
    }

    /**
     * @notice Get detailed information for a specific pool (UI-friendly)
     * @param pool Address of the pool
     * @return info Comprehensive pool information structure
     */
    function getDetailedPoolInfo(address pool) external view returns (DetailedPoolInfo memory info) {
        require(s_poolExists[pool], "Pool not managed");

        info.pool = pool;
        info.token0 = IAerodromePool(pool).token0();
        info.token1 = IAerodromePool(pool).token1();
        info.token0Symbol = _getTokenSymbol(info.token0);
        info.token1Symbol = _getTokenSymbol(info.token1);
        info.isStable = IAerodromePool(pool).stable();

        (info.reserve0, info.reserve1,) = IAerodromePool(pool).getReserves();
        info.lpBalance = s_lpTokenBalances[pool];
        info.lpTotalSupply = IERC20(pool).totalSupply();

        // Calculate derived values
        if (info.lpTotalSupply > 0) {
            info.sharePercentage = (info.lpBalance * 10000) / info.lpTotalSupply;
            info.estimatedValue0 = (info.reserve0 * info.sharePercentage) / 10000;
            info.estimatedValue1 = (info.reserve1 * info.sharePercentage) / 10000;
        }

        (info.unclaimedFees0, info.unclaimedFees1) = this.getUnclaimedFees(pool);
        info.autoCompoundEnabled = s_autoCompoundConfigs[pool].enabled;
        info.lastCompoundTime = s_autoCompoundConfigs[pool].lastCompoundTime;

        // Calculate ETH values for UI display
        info.estimatedValueETH = _convertPoolValueToETH(pool, info.estimatedValue0, info.estimatedValue1);
        info.unclaimedFeesETH = _convertFeesToETH(pool, info.unclaimedFees0, info.unclaimedFees1);
    }

    /**
     * @notice Get portfolio overview for dashboard display
     * @return overview Complete portfolio data for UI
     */
    function getPortfolioOverview() external view returns (PortfolioOverview memory overview) {
        overview.totalPools = s_poolsWithLiquidity.length;
        overview.pools = new DetailedPoolInfo[](overview.totalPools);

        uint256 totalShareSum = 0;
        uint256 autoCompoundingCount = 0;
        uint256 readyToCompoundCount = 0;

        for (uint256 i = 0; i < overview.totalPools; i++) {
            overview.pools[i] = this.getDetailedPoolInfo(s_poolsWithLiquidity[i]);

            // Aggregate totals
            overview.totalLPTokens += overview.pools[i].lpBalance;
            overview.totalValueETH += overview.pools[i].estimatedValueETH;
            overview.totalUnclaimedFeesETH += overview.pools[i].unclaimedFeesETH;
            totalShareSum += overview.pools[i].sharePercentage;

            // Count auto-compounding pools
            if (overview.pools[i].autoCompoundEnabled) {
                autoCompoundingCount++;

                // Check if ready to compound
                (bool isReady,,) = this.isAutoCompoundReady(s_poolsWithLiquidity[i]);
                if (isReady) {
                    readyToCompoundCount++;
                }
            }
        }

        // Calculate averages
        if (overview.totalPools > 0) {
            overview.averagePoolShare = totalShareSum / overview.totalPools;
        }

        overview.autoCompoundingPools = autoCompoundingCount;
        overview.readyToCompoundPools = readyToCompoundCount;
        overview.lastUpdated = block.timestamp;
    }

    /**
     * @notice Get pools that are ready for auto-compounding
     * @return readyPools Array of pool addresses ready for compounding
     * @return feeValues Array of estimated fee values in ETH for each ready pool
     */
    function getPoolsReadyForCompounding()
        external
        view
        returns (address[] memory readyPools, uint256[] memory feeValues)
    {
        // First pass: count ready pools
        uint256 readyCount = 0;
        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            (bool isReady,,) = this.isAutoCompoundReady(s_poolsWithLiquidity[i]);
            if (isReady) {
                readyCount++;
            }
        }

        // Second pass: populate arrays
        readyPools = new address[](readyCount);
        feeValues = new uint256[](readyCount);
        uint256 index = 0;

        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            (bool isReady,, uint256 feeValueETH) = this.isAutoCompoundReady(s_poolsWithLiquidity[i]);
            if (isReady) {
                readyPools[index] = s_poolsWithLiquidity[i];
                feeValues[index] = feeValueETH;
                index++;
            }
        }
    }

    /**
     * @notice Get summary statistics for dashboard
     */
    function getDashboardStats()
        external
        view
        returns (
            uint256 totalPools,
            uint256 totalValueETH,
            uint256 totalUnclaimedFeesETH,
            uint256 autoCompoundingPools,
            uint256 readyToCompoundPools,
            uint256 lastGlobalCompoundTime
        )
    {
        totalPools = s_poolsWithLiquidity.length;
        lastGlobalCompoundTime = s_globalLastCompoundTime;

        uint256 autoCompoundingCount = 0;
        uint256 readyToCompoundCount = 0;

        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            address pool = s_poolsWithLiquidity[i];

            // Get pool health for value calculation
            PoolHealth memory health = this.getPoolHealth(pool);
            totalValueETH += _convertPoolValueToETH(pool, health.estimatedValue0, health.estimatedValue1);
            totalUnclaimedFeesETH += _convertFeesToETH(pool, health.unclaimedFees0, health.unclaimedFees1);

            // Count auto-compounding status
            if (s_autoCompoundConfigs[pool].enabled) {
                autoCompoundingCount++;

                (bool isReady,,) = this.isAutoCompoundReady(pool);
                if (isReady) {
                    readyToCompoundCount++;
                }
            }
        }

        autoCompoundingPools = autoCompoundingCount;
        readyToCompoundPools = readyToCompoundCount;
    }

    /*//////////////////////////////////////////////////////////////
                        EXISTING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Legacy function - no longer needed with factory-based approach
     * @dev Tokens are transferred directly to pools, no approvals needed
     * @param memerAmount Amount of MEMER tokens (ignored)
     * @param baseAmount Amount of base tokens (ignored)
     */
    function approveTokens(uint256 memerAmount, uint256 baseAmount) external onlyRole(LIQUIDITY_MANAGER_ROLE) {
        console.log("AerodromeLiquiditySetup.approveTokens called (factory-based approach)");
        console.log("  Note: Token approvals not needed with direct pool transfers");
        console.log("  memerAmount:", memerAmount);
        console.log("  baseAmount:", baseAmount);
        console.log("  caller:", msg.sender);

        // With factory-based approach, we transfer tokens directly to pools
        // No approvals needed - this function is kept for compatibility
        console.log("  Factory-based approach: tokens transferred directly to pools");

        emit TokensApproved(address(s_memerToken), address(s_aerodromeFactory), memerAmount);
    }

    /**
     * @dev Adds liquidity to the Aerodrome pool using factory-based approach
     * @param memerAmount Desired amount of MEMER tokens to add
     * @param baseAmount Desired amount of base tokens to add
     * @param memerMin Minimum amount of MEMER tokens to add
     * @param baseMin Minimum amount of base tokens to add
     * @param deadline Timestamp by which the transaction must complete
     */
    function addLiquidity(uint256 memerAmount, uint256 baseAmount, uint256 memerMin, uint256 baseMin, uint256 deadline)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        nonReentrant
    {
        if (memerAmount == 0) {
            revert AerodromeLiquiditySetup__MemerAmtNotAboveZero();
        }
        if (baseAmount == 0) {
            revert AerodromeLiquiditySetup__BaseAmtNotAboveZero();
        }
        if (deadline <= block.timestamp) {
            revert AerodromeLiquiditySetup__InvalidDeadline();
        }
        if (s_memerToken.balanceOf(address(this)) < memerAmount) {
            revert AerodromeLiquiditySetup__InsufficientMemerBalance();
        }
        if (s_baseToken.balanceOf(address(this)) < baseAmount) {
            revert AerodromeLiquiditySetup__InsufficientBaseTknBalance();
        }

        console.log("AerodromeLiquiditySetup.addLiquidity called with factory-based approach");
        console.log("  MEMER amount:", memerAmount);
        console.log("  Base amount:", baseAmount);
        console.log("  MEMER min:", memerMin);
        console.log("  Base min:", baseMin);

        // Note: With factory-based approach, slippage protection is limited
        // We validate minimum amounts but can't guarantee exact ratios like routers
        if (memerAmount < memerMin) {
            revert AerodromeLiquiditySetup__MemerAmtNotAboveZero();
        }
        if (baseAmount < baseMin) {
            revert AerodromeLiquiditySetup__BaseAmtNotAboveZero();
        }

        // Get or create pool using factory
        address pool = s_aerodromeFactory.getPool(
            address(s_memerToken),
            address(s_baseToken),
            false // volatile pool for MEMER-WETH
        );

        if (pool == address(0)) {
            console.log("Pool doesn't exist, creating new pool");
            pool = s_aerodromeFactory.createPool(address(s_memerToken), address(s_baseToken), false);
            console.log("Created pool at:", pool);
        } else {
            console.log("Using existing pool at:", pool);
        }

        // Transfer tokens directly to pool
        console.log("Transferring tokens to pool");
        bool memerSuccess = s_memerToken.transfer(pool, memerAmount);
        bool baseSuccess = s_baseToken.transfer(pool, baseAmount);

        if (!memerSuccess) {
            revert AerodromeLiquiditySetup__MemerApprFailed();
        }
        if (!baseSuccess) {
            revert AerodromeLiquiditySetup__BaseTknApprFailed();
        }

        // Mint LP tokens to this contract
        console.log("Minting LP tokens");
        uint256 liquidity = IAerodromePool(pool).mint(address(this));

        // Track LP tokens received
        s_lpTokenBalances[pool] += liquidity;
        if (!s_poolExists[pool]) {
            s_poolsWithLiquidity.push(pool);
            s_poolExists[pool] = true;
        }

        console.log("Liquidity added successfully:");
        console.log("  MEMER used:", memerAmount);
        console.log("  Base used:", baseAmount);
        console.log("  LP tokens received:", liquidity);
        console.log("  Total LP tokens for pool:", s_lpTokenBalances[pool]);

        emit LiquidityAdded(memerAmount, baseAmount, liquidity);
    }

    /**
     * @dev Transfers tokens to a specified address
     * @param token The address of the token to transfer
     * @param recipient The address of the recipient
     * @param amount The amount to transfer
     */
    function transferTokens(address token, address recipient, uint256 amount)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
    {
        if (token == address(0)) {
            revert AerodromeLiquiditySetup__InvalidTokenAddress();
        }
        if (recipient == address(0)) {
            revert AerodromeLiquiditySetup__InvalidRecipientAddress();
        }
        if (amount == 0) {
            revert AerodromeLiquiditySetup__TransferAmountMustBePositive();
        }

        // Use try-catch to handle tokens that don't return a boolean or revert
        try IERC20(token).transfer(recipient, amount) returns (bool success) {
            if (!success) {
                revert AerodromeLiquiditySetup__TransferFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = token.call(abi.encodeWithSignature("transfer(address,uint256)", recipient, amount));
            if (!callSuccess) {
                revert AerodromeLiquiditySetup__TransferFailed();
            }
        }

        emit TokensTransferred(token, recipient, amount);
    }

    /**
     * @dev Recovers ERC20 tokens accidentally sent to this contract
     * @param token The address of the token to recover
     * @param amount The amount to recover
     */
    function recoverERC20(address token, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (token == address(0)) {
            revert AerodromeLiquiditySetup__InvalidTokenAddress();
        }
        if (amount == 0) {
            revert AerodromeLiquiditySetup__RecoveryAmountMustBePositive();
        }

        // Use try-catch to handle tokens that don't return a boolean or revert
        try IERC20(token).transfer(msg.sender, amount) returns (bool success) {
            if (!success) {
                revert AerodromeLiquiditySetup__TransferFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = token.call(abi.encodeWithSignature("transfer(address,uint256)", msg.sender, amount));
            if (!callSuccess) {
                revert AerodromeLiquiditySetup__TransferFailed();
            }
        }

        emit ERC20Recovered(token, amount);
    }

    /**
     * @dev Get LP token balance for a specific pool
     * @param pool Address of the pool to query
     * @return LP token balance for the specified pool
     */
    function getLPTokenBalance(address pool) external view returns (uint256) {
        return s_lpTokenBalances[pool];
    }

    /**
     * @dev Get all pools that have liquidity
     * @return Array of pool addresses with liquidity
     */
    function getPoolsWithLiquidity() external view returns (address[] memory) {
        return s_poolsWithLiquidity;
    }

    /**
     * @dev Get total LP tokens across all pools
     * @return total Total LP token balance across all pools
     */
    function getTotalLPTokens() external view returns (uint256 total) {
        for (uint256 i = 0; i < s_poolsWithLiquidity.length; i++) {
            total += s_lpTokenBalances[s_poolsWithLiquidity[i]];
        }
        return total;
    }

    /**
     * @dev Get the number of pools with liquidity
     * @return Number of pools that have received liquidity
     */
    function getPoolCount() external view returns (uint256) {
        return s_poolsWithLiquidity.length;
    }

    /*//////////////////////////////////////////////////////////////
                        INTERNAL HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Estimate fees from pool reserves when direct fee query fails
     * @param pool Pool address to estimate fees for
     * @return fee0 Estimated fees for token0
     * @return fee1 Estimated fees for token1
     */
    function _estimateFeesFromReserves(address pool) internal view returns (uint256 fee0, uint256 fee1) {
        return AerodromeLiquidityLib.estimateFeesFromReserves(pool, s_lpTokenBalances[pool], IERC20(pool).totalSupply());
    }

    /**
     * @dev Convert fees to ETH equivalent for economic viability calculations
     * @param pool Pool address
     * @param fee0 Amount of token0 fees
     * @param fee1 Amount of token1 fees
     * @return feeValueETH Estimated ETH value of fees
     */
    function _convertFeesToETH(address pool, uint256 fee0, uint256 fee1) internal view returns (uint256 feeValueETH) {
        return AerodromeLiquidityLib.convertFeesToETH(pool, fee0, fee1, address(s_baseToken));
    }

    /**
     * @dev Manual fee collection fallback when direct claimFees fails
     * @param pool Pool address
     * @return claimed0 Amount of token0 fees claimed
     * @return claimed1 Amount of token1 fees claimed
     */
    function _manualFeeCollection(address pool) internal returns (uint256 claimed0, uint256 claimed1) {
        // For Aerodrome, manual fee collection might involve:
        // 1. Checking if there's a separate fees contract
        // 2. Calling gauge rewards if the pool is staked
        // 3. Or simply returning 0 if no alternative method exists

        try IAerodromePoolExtended(pool).fees() returns (address feesContract) {
            if (feesContract != address(0)) {
                // Try to claim from fees contract
                try IAerodromeFees(feesContract).claimFeesFor(address(this), type(uint256).max, type(uint256).max) {
                    // Fees claimed successfully, but we don't know the amounts
                    // Return 0 and let the calling function calculate actual amounts received
                    return (0, 0);
                } catch {
                    // Fees contract call failed
                    return (0, 0);
                }
            }
        } catch {
            // No fees contract or call failed
            return (0, 0);
        }

        return (0, 0);
    }

    /**
     * @dev Optimize token ratio for pool reinvestment
     * @param pool Pool address
     * @param token0Amount Available token0 amount
     * @param token1Amount Available token1 amount
     * @return optimalToken0 Optimal token0 amount for reinvestment
     * @return optimalToken1 Optimal token1 amount for reinvestment
     */
    function _optimizeTokenRatioForPool(address pool, uint256 token0Amount, uint256 token1Amount)
        internal
        view
        returns (uint256 optimalToken0, uint256 optimalToken1)
    {
        return AerodromeLiquidityLib.optimizeTokenRatioForPool(pool, token0Amount, token1Amount);
    }

    /**
     * @dev Add liquidity to a specific pool
     * @param pool Pool address
     * @param token0Amount Amount of token0 to add
     * @param token1Amount Amount of token1 to add
     * @param minToken0 Minimum token0 for slippage protection
     * @param minToken1 Minimum token1 for slippage protection
     * @return liquidityAdded Amount of LP tokens received
     */
    function _addLiquidityToPool(
        address pool,
        uint256 token0Amount,
        uint256 token1Amount,
        uint256 minToken0,
        uint256 minToken1
    ) internal returns (uint256 liquidityAdded) {
        // Validate minimum amounts
        require(token0Amount >= minToken0, "Insufficient token0 amount");
        require(token1Amount >= minToken1, "Insufficient token1 amount");

        // Get token addresses
        address token0 = IAerodromePool(pool).token0();
        address token1 = IAerodromePool(pool).token1();

        // Transfer tokens to pool
        bool success0 = IERC20(token0).transfer(pool, token0Amount);
        bool success1 = IERC20(token1).transfer(pool, token1Amount);

        require(success0 && success1, "Token transfer failed");

        // Mint LP tokens
        liquidityAdded = IAerodromePool(pool).mint(address(this));

        // Update our LP token balance tracking
        s_lpTokenBalances[pool] += liquidityAdded;

        return liquidityAdded;
    }

    /**
     * @dev Convert pool value to ETH equivalent for portfolio calculations
     * @param pool Pool address
     * @param value0 Amount of token0 value
     * @param value1 Amount of token1 value
     * @return valueETH Estimated ETH value
     */
    function _convertPoolValueToETH(address pool, uint256 value0, uint256 value1)
        internal
        view
        returns (uint256 valueETH)
    {
        // Reuse the same logic as fee conversion
        return _convertFeesToETH(pool, value0, value1);
    }

    /**
     * @dev Provide small incentive to caller for triggering auto-compound
     * @param caller Address of the caller to incentivize
     * @param pool Pool that was compounded
     * @param liquidityAdded Amount of liquidity that was added
     */
    function _provideCallerIncentive(address caller, address pool, uint256 liquidityAdded) internal {
        // Calculate incentive as 0.1% of the liquidity value
        // This is a very small incentive to encourage public participation
        uint256 incentiveAmount = liquidityAdded / 1000; // 0.1%

        if (incentiveAmount > 0) {
            // Transfer a small amount of LP tokens as incentive
            // In practice, this could be MEMER tokens or base tokens instead
            try IERC20(pool).transfer(caller, incentiveAmount) returns (bool success) {
                // SECURITY FIX: Check return value explicitly
                if (success) {
                    // Update our tracking
                    s_lpTokenBalances[pool] -= incentiveAmount;

                    emit CallerIncentivePaid(caller, pool, incentiveAmount);
                }
                // If success is false, fall through without updating tracking
            } catch {
                // If incentive transfer fails, just continue without incentive
                // This ensures auto-compounding still works even if incentive fails
            }
        }
    }

    /**
     * @dev Get token symbol for UI display
     * @param token Token address to get symbol for
     * @return symbol Token symbol string
     */
    function _getTokenSymbol(address token) internal view returns (string memory symbol) {
        // Try to get symbol from token contract
        try IERC20Extended(token).symbol() returns (string memory _symbol) {
            return _symbol;
        } catch {
            // Fallback: return truncated address if symbol call fails
            return _addressToString(token);
        }
    }

    /**
     * @dev Convert address to string for fallback symbol
     * @param addr Address to convert
     * @return Truncated address string
     */
    function _addressToString(address addr) internal pure returns (string memory) {
        return AerodromeLiquidityLib.addressToString(addr);
    }
}
