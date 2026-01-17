// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IAerodromePoolBasic {
    function getReserves() external view returns (uint256 reserve0, uint256 reserve1, uint256 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

/**
 * @title AerodromeLiquidityLib
 * @dev Library containing mathematical and utility functions for Aerodrome liquidity management
 */
library AerodromeLiquidityLib {
    /**
     * @dev Estimate fees from pool reserves when direct fee query fails
     * @param pool Pool address to estimate fees for
     * @param lpBalance Our LP token balance
     * @param lpTotalSupply Total LP token supply
     * @return fee0 Estimated fees for token0
     * @return fee1 Estimated fees for token1
     */
    function estimateFeesFromReserves(address pool, uint256 lpBalance, uint256 lpTotalSupply)
        external
        view
        returns (uint256 fee0, uint256 fee1)
    {
        if (lpTotalSupply == 0 || lpBalance == 0) {
            return (0, 0);
        }

        // For Aerodrome, fees are typically 0.05% to 1% of trading volume
        // This is a conservative estimate - actual fees would be tracked by the pool
        (uint256 reserve0, uint256 reserve1,) = IAerodromePoolBasic(pool).getReserves();

        // Estimate based on 0.1% of our share of reserves (very conservative)
        uint256 sharePercentage = (lpBalance * 10000) / lpTotalSupply;
        fee0 = (reserve0 * sharePercentage * 10) / (10000 * 10000); // 0.1% of our share
        fee1 = (reserve1 * sharePercentage * 10) / (10000 * 10000); // 0.1% of our share
    }

    /**
     * @dev Convert fees to ETH equivalent for economic viability calculations
     * @param pool Pool address
     * @param fee0 Amount of token0 fees
     * @param fee1 Amount of token1 fees
     * @param baseToken Address of the base token (WETH)
     * @return feeValueETH Estimated ETH value of fees
     */
    function convertFeesToETH(address pool, uint256 fee0, uint256 fee1, address baseToken)
        external
        view
        returns (uint256 feeValueETH)
    {
        // Get pool reserves to calculate token prices
        (uint256 reserve0, uint256 reserve1,) = IAerodromePoolBasic(pool).getReserves();

        if (reserve0 == 0 || reserve1 == 0) {
            return 0;
        }

        // Determine which token is WETH/base token
        address token0 = IAerodromePoolBasic(pool).token0();
        address token1 = IAerodromePoolBasic(pool).token1();

        // If one of the tokens is our base token (WETH), use that for conversion
        if (token0 == baseToken) {
            // token0 is base token (WETH), convert token1 fees to base token equivalent
            uint256 token1ValueInBase = (fee1 * reserve0) / reserve1;
            feeValueETH = fee0 + token1ValueInBase;
        } else if (token1 == baseToken) {
            // token1 is base token (WETH), convert token0 fees to base token equivalent
            uint256 token0ValueInBase = (fee0 * reserve1) / reserve0;
            feeValueETH = fee1 + token0ValueInBase;
        } else {
            // Neither token is base token, estimate based on larger reserve
            if (reserve0 > reserve1) {
                // Assume token0 is more valuable, use it as reference
                feeValueETH = fee0 + (fee1 * reserve0) / reserve1;
            } else {
                // Assume token1 is more valuable, use it as reference
                feeValueETH = fee1 + (fee0 * reserve1) / reserve0;
            }
        }
    }

    /**
     * @dev Optimize token ratio for pool reinvestment
     * @param pool Pool address
     * @param token0Amount Available token0 amount
     * @param token1Amount Available token1 amount
     * @return optimalToken0 Optimal token0 amount for reinvestment
     * @return optimalToken1 Optimal token1 amount for reinvestment
     */
    function optimizeTokenRatioForPool(address pool, uint256 token0Amount, uint256 token1Amount)
        external
        view
        returns (uint256 optimalToken0, uint256 optimalToken1)
    {
        // Get current pool reserves to determine optimal ratio
        (uint256 reserve0, uint256 reserve1,) = IAerodromePoolBasic(pool).getReserves();

        if (reserve0 == 0 || reserve1 == 0) {
            // Pool has no liquidity, use all available tokens
            return (token0Amount, token1Amount);
        }

        // Calculate the optimal ratio based on current pool reserves
        // ratio = reserve1 / reserve0
        uint256 optimalRatio = (reserve1 * 1e18) / reserve0;

        // Calculate how much token1 we need for the available token0
        uint256 requiredToken1 = (token0Amount * optimalRatio) / 1e18;

        if (requiredToken1 <= token1Amount) {
            // We have enough token1, use all token0 and required token1
            optimalToken0 = token0Amount;
            optimalToken1 = requiredToken1;
        } else {
            // We don't have enough token1, calculate based on available token1
            uint256 requiredToken0 = (token1Amount * 1e18) / optimalRatio;
            optimalToken0 = requiredToken0;
            optimalToken1 = token1Amount;
        }
    }

    /**
     * @dev Calculate share percentage in basis points
     * @param lpBalance Our LP token balance
     * @param lpTotalSupply Total LP token supply
     * @return sharePercentage Share percentage in basis points (10000 = 100%)
     */
    function calculateSharePercentage(uint256 lpBalance, uint256 lpTotalSupply)
        external
        pure
        returns (uint256 sharePercentage)
    {
        if (lpTotalSupply == 0) {
            return 0;
        }
        return (lpBalance * 10000) / lpTotalSupply;
    }

    /**
     * @dev Calculate estimated token values based on LP share
     * @param reserve0 Pool reserve for token0
     * @param reserve1 Pool reserve for token1
     * @param sharePercentage Share percentage in basis points
     * @return estimatedValue0 Estimated value of token0
     * @return estimatedValue1 Estimated value of token1
     */
    function calculateEstimatedValues(uint256 reserve0, uint256 reserve1, uint256 sharePercentage)
        external
        pure
        returns (uint256 estimatedValue0, uint256 estimatedValue1)
    {
        if (sharePercentage == 0) {
            return (0, 0);
        }
        estimatedValue0 = (reserve0 * sharePercentage) / 10000;
        estimatedValue1 = (reserve1 * sharePercentage) / 10000;
    }

    /**
     * @dev Convert address to string for fallback symbol
     * @param addr Address to convert
     * @return Truncated address string
     */
    function addressToString(address addr) external pure returns (string memory) {
        bytes32 value = bytes32(uint256(uint160(addr)));
        bytes memory alphabet = "0123456789abcdef";
        bytes memory str = new bytes(10); // "0x" + 8 chars
        str[0] = "0";
        str[1] = "x";
        for (uint256 i = 0; i < 4; i++) {
            str[2 + i * 2] = alphabet[uint8(value[i + 12] >> 4)];
            str[3 + i * 2] = alphabet[uint8(value[i + 12] & 0x0f)];
        }
        return string(str);
    }
}
