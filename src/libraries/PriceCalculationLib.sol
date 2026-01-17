// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title PriceCalculationLib
 * @notice Centralized price calculation library for consistent pricing across all DEXes
 * @dev Ensures all DEXes use identical price calculations to prevent arbitrage opportunities
 */
library PriceCalculationLib {
    /* Custom Errors */
    error PriceCalculationLib__ZeroAmount();
    error PriceCalculationLib__PriceOverflow();
    error PriceCalculationLib__InvalidTokenOrder();
    error PriceCalculationLib__ArrayLengthMismatch();
    error PriceCalculationLib__InsufficientDEXCount();
    error PriceCalculationLib__SlippageExceedsLimit();

    /* Constants */
    uint256 private constant PRECISION = 1e18;
    uint256 private constant Q96 = 2 ** 96;

    /**
     * @notice Calculate the base price ratio (MEMER per WETH)
     * @dev This is the fundamental price calculation used by all DEXes
     * @dev FIXED: Corrected for Uniswap V3 token ordering where WETH=token0, MEMER=token1
     * @param memerAmount Amount of MEMER tokens (token1 in Uniswap V3)
     * @param wethAmount Amount of WETH tokens (token0 in Uniswap V3)
     * @return priceRatio Price ratio scaled by 1e18 (MEMER per WETH)
     */
    function calculateBasePriceRatio(uint256 memerAmount, uint256 wethAmount)
        internal
        pure
        returns (uint256 priceRatio)
    {
        if (memerAmount == 0 || wethAmount == 0) {
            revert PriceCalculationLib__ZeroAmount();
        }

        // FIXED: Price = MEMER / WETH (how many MEMER per 1 WETH)
        // This matches Uniswap V3 token ordering: WETH (0x4200...) = token0, MEMER (0x89eF...) = token1
        // Price ratio = token1/token0 = MEMER/WETH
        priceRatio = (memerAmount * PRECISION) / wethAmount;

        if (priceRatio == 0) {
            revert PriceCalculationLib__PriceOverflow();
        }

        return priceRatio;
    }

    /**
     * @notice Calculate sqrtPriceX96 for Uniswap V3 pool initialization
     * @dev Uses the same base ratio as V2 DEXes to ensure price consistency
     * @param memerAmount Amount of MEMER tokens (assuming MEMER < WETH in address ordering)
     * @param wethAmount Amount of WETH tokens
     * @return sqrtPriceX96 Encoded sqrt price for Uniswap V3
     */
    function calculateSqrtPriceX96(uint256 memerAmount, uint256 wethAmount)
        internal
        pure
        returns (uint160 sqrtPriceX96)
    {
        // Get the base price ratio
        uint256 priceRatio = calculateBasePriceRatio(memerAmount, wethAmount);

        // Calculate sqrt(price) * 2^96
        uint256 sqrtPrice = sqrt(priceRatio);
        sqrtPriceX96 = uint160((sqrtPrice * Q96) / sqrt(PRECISION));

        return sqrtPriceX96;
    }

    /**
     * @notice Validate price consistency across multiple DEXes
     * @dev Ensures all DEXes have the same price ratio within tolerance
     * @param memerAmounts Array of MEMER amounts for each DEX
     * @param wethAmounts Array of WETH amounts for each DEX
     * @param toleranceBps Tolerance in basis points (100 = 1%)
     * @return isConsistent True if all prices are within tolerance
     */
    function validatePriceConsistency(uint256[] memory memerAmounts, uint256[] memory wethAmounts, uint256 toleranceBps)
        internal
        pure
        returns (bool isConsistent)
    {
        if (memerAmounts.length != wethAmounts.length) {
            revert PriceCalculationLib__ArrayLengthMismatch();
        }
        if (memerAmounts.length < 2) {
            revert PriceCalculationLib__InsufficientDEXCount();
        }

        // Calculate base price ratio from first DEX
        uint256 basePriceRatio = calculateBasePriceRatio(memerAmounts[0], wethAmounts[0]);
        uint256 tolerance = (basePriceRatio * toleranceBps) / 10000;

        // Compare all other DEXes to the base ratio
        for (uint256 i = 1; i < memerAmounts.length; i++) {
            uint256 currentRatio = calculateBasePriceRatio(memerAmounts[i], wethAmounts[i]);
            uint256 difference =
                currentRatio > basePriceRatio ? currentRatio - basePriceRatio : basePriceRatio - currentRatio;

            if (difference > tolerance) {
                return false;
            }
        }

        return true;
    }

    /**
     * @notice Calculate minimum amounts with slippage protection
     * @dev Uses consistent slippage calculation across all DEXes
     * @param amount Original amount
     * @param slippageBps Slippage in basis points (50 = 0.5%)
     * @return minAmount Minimum amount after slippage
     */
    function calculateMinAmountWithSlippage(uint256 amount, uint256 slippageBps)
        internal
        pure
        returns (uint256 minAmount)
    {
        if (slippageBps > 10000) {
            revert PriceCalculationLib__SlippageExceedsLimit();
        }
        return (amount * (10000 - slippageBps)) / 10000;
    }

    /**
     * @notice Integer square root function (Babylonian method)
     * @dev More gas efficient than using exponentiation
     * @param x Input value
     * @return result Square root of x
     */
    function sqrt(uint256 x) internal pure returns (uint256 result) {
        if (x == 0) return 0;

        // Initial guess
        uint256 z = (x + 1) / 2;
        result = x;

        // Babylonian method iteration
        while (z < result) {
            result = z;
            z = (x / z + z) / 2;
        }
    }

    /**
     * @notice Get price information for debugging/monitoring
     * @param memerAmount Amount of MEMER tokens
     * @param wethAmount Amount of WETH tokens
     * @return priceInfo Struct containing all price calculations
     */
    function getPriceInfo(uint256 memerAmount, uint256 wethAmount) internal pure returns (PriceInfo memory priceInfo) {
        priceInfo.memerAmount = memerAmount;
        priceInfo.wethAmount = wethAmount;
        priceInfo.priceRatio = calculateBasePriceRatio(memerAmount, wethAmount);
        priceInfo.sqrtPriceX96 = calculateSqrtPriceX96(memerAmount, wethAmount);
        priceInfo.memerPerWeth = (memerAmount * PRECISION) / wethAmount;
    }

    /* Structs */
    struct PriceInfo {
        uint256 memerAmount; // MEMER tokens
        uint256 wethAmount; // WETH tokens
        uint256 priceRatio; // WETH per MEMER (scaled by 1e18)
        uint160 sqrtPriceX96; // Uniswap V3 sqrt price
        uint256 memerPerWeth; // MEMER per WETH (scaled by 1e18)
    }
}
