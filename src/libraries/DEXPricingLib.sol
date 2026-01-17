// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @title Contains 512-bit math functions
/// @notice Facilitates multiplication and division that can have overflow of an intermediate value without any loss of precision
/// @dev Handles "phantom overflow" i.e., allows multiplication and division where an intermediate value overflows 256 bits
library FullMath {
    /* Errors */
    error FullMath__DivisionByZero();
    error FullMath__DenominatorTooSmall();

    /// @notice Calculates floor(a×b÷denominator) with full precision. Throws if result overflows a uint256 or denominator == 0
    /// @param a The multiplicand
    /// @param b The multiplier
    /// @param denominator The divisor
    /// @return result The 256-bit result
    /// @dev Credit to Remco Bloemen under MIT license https://xn--2-umb.com/21/muldiv
    function mulDiv(uint256 a, uint256 b, uint256 denominator) internal pure returns (uint256 result) {
        unchecked {
            // 512-bit multiply [prod1 prod0] = a * b
            // Compute the product mod 2**256 and mod 2**256 - 1
            // then use the Chinese Remainder Theorem to reconstruct
            // the 512 bit result. The result is stored in two 256
            // variables such that product = prod1 * 2**256 + prod0
            uint256 prod0; // Least significant 256 bits of the product
            uint256 prod1; // Most significant 256 bits of the product
            assembly {
                let mm := mulmod(a, b, not(0))
                prod0 := mul(a, b)
                prod1 := sub(sub(mm, prod0), lt(mm, prod0))
            }

            // Handle non-overflow cases, 256 by 256 division
            if (prod1 == 0) {
                if (denominator == 0) revert FullMath__DivisionByZero();
                assembly {
                    result := div(prod0, denominator)
                }
                return result;
            }

            // Make sure the result is less than 2**256.
            // Also prevents denominator == 0
            if (denominator <= prod1) revert FullMath__DenominatorTooSmall();

            ///////////////////////////////////////////////
            // Acceptable inline assembly: required for 512-bit math overflow protection
            // This is a rare, acceptable case where assembly provides critical safety guarantees
            // not achievable with Solidity alone
            ///////////////////////////////////////////////

            // Make division exact by subtracting the remainder from [prod1 prod0]
            // Compute remainder using mulmod
            uint256 remainder;
            assembly {
                remainder := mulmod(a, b, denominator)
            }
            // Subtract 256 bit number from 512 bit number
            assembly {
                prod1 := sub(prod1, gt(remainder, prod0))
                prod0 := sub(prod0, remainder)
            }

            // Factor powers of two out of denominator
            // Compute largest power of two divisor of denominator.
            // Always >= 1.
            uint256 twos = (0 - denominator) & denominator;

            // Divide denominator by power of two
            assembly {
                denominator := div(denominator, twos)
            }

            // Divide [prod1 prod0] by the factors of two
            assembly {
                prod0 := div(prod0, twos)
            }

            // Shift in bits from prod1 into prod0. For this we need
            // to flip `twos` such that it is 2**256 / twos.
            // If twos is zero, then it becomes one
            assembly {
                twos := add(div(sub(0, twos), twos), 1)
            }
            prod0 |= prod1 * twos;

            // Invert denominator mod 2**256
            // Now that denominator is an odd number, it has an inverse
            // modulo 2**256 such that denominator * inv = 1 mod 2**256.
            // Compute the inverse by starting with a seed that is correct
            // correct for four bits. That is, denominator * inv = 1 mod 2**4
            uint256 inv = (3 * denominator) ^ 2;

            // Now use Newton-Raphson iteration to improve the precision.
            // Thanks to Hensel's lifting lemma, this also works in modular
            // arithmetic, doubling the correct bits in each step.
            inv *= 2 - denominator * inv; // inverse mod 2**8
            inv *= 2 - denominator * inv; // inverse mod 2**16
            inv *= 2 - denominator * inv; // inverse mod 2**32
            inv *= 2 - denominator * inv; // inverse mod 2**64
            inv *= 2 - denominator * inv; // inverse mod 2**128
            inv *= 2 - denominator * inv; // inverse mod 2**256

            // Because the division is now exact we can divide by multiplying
            // with the modular inverse of denominator. This will give us the
            // correct result modulo 2**256. Since the preconditions guarantee
            // that the outcome is less than 2**256, this is the final result.
            // We don't need to compute the high bits of the result and prod1
            // is no longer required.
            result = prod0 * inv;
            return result;
        }
    }
}

// DEX Pool Configuration Struct
// REFACTORED: Pool address now used as mapping key (not in struct)
// Removed: isActive (zero liquidity pools auto-excluded)
// Removed: lastPriceUpdate (not used)
// Removed: priceWeight (calculated dynamically from liquidity)
struct DEXPoolConfig {
    address dexRouter; // Metadata: which DEX family (Uniswap, Aerodrome, etc.)
    string dexName; // Metadata: UI display name
}

/**
 * @title DEXPricingLib
 * @dev Library for multi-DEX pricing calculations and pool management
 * @notice Supports both Uniswap V2 and V3 pools with proper overflow protection
 */
library DEXPricingLib {
    /* Constants */
    uint256 private constant Q96 = 0x1000000000000000000000000; // 2**96
    uint256 private constant Q192 = 0x1000000000000000000000000000000000000000000000000; // 2**192

    /* Events */
    event DEXPriceCalculated(address indexed dexRouter, uint256 price, uint256 timestamp);
    event WeightedAveragePriceCalculated(uint256 price, uint256 totalWeight, uint256 timestamp);

    /* Errors */
    error DEXPricingLib__PoolNotSet();
    error DEXPricingLib__InvalidPool();
    error DEXPricingLib__DivisionByZero();
    error DEXPricingLib__DenominatorTooSmall();

    /**
     * @notice Calculate MEMER/USD price from a specific pool (internal helper)
     * @dev Supports both Uniswap V2 and V3 pools with proper overflow handling
     * @param poolAddress Address of the DEX pool
     * @param memerCore MEMER token contract
     * @param getETHUSDPrice Function pointer to get ETH/USD price
     * @return USD price of MEMER token (18 decimals)
     */
    function _calculatePriceFromPoolInternal(
        address poolAddress,
        IERC20 memerCore,
        function() external view returns (uint256) getETHUSDPrice
    ) internal view returns (uint256) {
        if (poolAddress == address(0)) {
            revert DEXPricingLib__PoolNotSet();
        }

        uint256 ethUsdPrice = getETHUSDPrice();
        if (ethUsdPrice == 0) return 0;

        // Get token addresses (same interface for V2 and V3)
        address token0 = IUniswapV2Pair(poolAddress).token0();
        address token1 = IUniswapV2Pair(poolAddress).token1();

        // Determine which token is MEMER
        bool memerIsToken0 = (token0 == address(memerCore));
        bool memerIsToken1 = (token1 == address(memerCore));

        if (!memerIsToken0 && !memerIsToken1) {
            revert DEXPricingLib__InvalidPool();
        }

        // Try V2 getReserves() first
        try IUniswapV2Pair(poolAddress).getReserves() returns (uint112 reserve0, uint112 reserve1, uint32) {
            // V2 pool - use reserves
            uint256 memerReserve = memerIsToken0 ? uint256(reserve0) : uint256(reserve1);
            uint256 ethReserve = memerIsToken0 ? uint256(reserve1) : uint256(reserve0);

            if (memerReserve == 0) return 0;

            // MEMER/USD = (ETH/MEMER) * (USD/ETH)
            return (ethReserve * ethUsdPrice) / memerReserve;
        } catch {
            // V2 failed, try V3 slot0()
            try IUniswapV3Pool(poolAddress).slot0() returns (
                uint160 sqrtPriceX96, int24, uint16, uint16, uint16, uint8, bool
            ) {
                if (sqrtPriceX96 == 0) return 0;

                // V3 pool - calculate price from sqrtPriceX96
                // sqrtPriceX96 represents: sqrt(token1/token0) * 2^96
                // So: token1/token0 = (sqrtPriceX96 / 2^96)^2 = sqrtPriceX96^2 / 2^192

                uint256 priceX192 = uint256(sqrtPriceX96) * uint256(sqrtPriceX96);

                if (memerIsToken0) {
                    // MEMER is token0, ETH is token1
                    // token1/token0 = ETH/MEMER
                    // MEMER/USD = (ETH/MEMER) * (USD/ETH) = (priceX192 / Q192) * ethUsdPrice

                    // Use FullMath to handle potential overflow
                    return FullMath.mulDiv(priceX192, ethUsdPrice, Q192);
                } else {
                    // MEMER is token1, ETH is token0
                    // token1/token0 = MEMER/ETH
                    // We need: MEMER/USD = (ETH/MEMER) * (USD/ETH)

                    // Calculate price ratio: MEMER/ETH (in WAD - 18 decimals)
                    uint256 memerPerEth = FullMath.mulDiv(priceX192, 1e18, Q192);

                    // Now calculate: USD/MEMER = (USD/ETH) / (MEMER/ETH)
                    // Both values have 18 decimals, result will have 18 decimals
                    return FullMath.mulDiv(ethUsdPrice, 1e18, memerPerEth);
                }
            } catch {
                // Both V2 and V3 failed
                revert DEXPricingLib__InvalidPool();
            }
        }
    }

    // REMOVED: getMemerUSDPriceForDEX() - Replaced by pool-based queries
    // REMOVED: getMemerUSDPriceWeightedAverage() - Replaced by dynamic weighting in MemerUSDTierManager

    /**
     * @notice Calculate MEMER/USD price from a specific pool (external wrapper)
     * @param poolAddress Address of the DEX pool
     * @param memerCore MEMER token contract
     * @param getETHUSDPrice Function pointer to get ETH/USD price
     * @return USD price of MEMER token (18 decimals)
     */
    function calculatePriceFromPool(
        address poolAddress,
        IERC20 memerCore,
        function() external view returns (uint256) getETHUSDPrice
    ) external view returns (uint256) {
        return _calculatePriceFromPoolInternal(poolAddress, memerCore, getETHUSDPrice);
    }

    /**
     * @notice Validate that a pool contains the MEMER token
     * @param poolAddress Address of the pool to validate
     * @param memerCore MEMER token contract
     */
    function validatePoolContainsMemer(address poolAddress, IERC20 memerCore) external view {
        try IUniswapV2Pair(poolAddress).token0() returns (address token0) {
            try IUniswapV2Pair(poolAddress).token1() returns (address token1) {
                if (token0 != address(memerCore) && token1 != address(memerCore)) {
                    revert DEXPricingLib__InvalidPool();
                }
            } catch {
                revert DEXPricingLib__InvalidPool();
            }
        } catch {
            revert DEXPricingLib__InvalidPool();
        }
    }

    /**
     * @notice Remove a DEX router from the active DEX list
     * @param activeDEXList Storage reference to active DEX list
     * @param dexRouter Address of the DEX router to remove
     */
    function removeFromActiveDEXList(address[] storage activeDEXList, address dexRouter) external {
        for (uint256 i = 0; i < activeDEXList.length; i++) {
            if (activeDEXList[i] == dexRouter) {
                // Move last element to current position and pop
                activeDEXList[i] = activeDEXList[activeDEXList.length - 1];
                activeDEXList.pop();
                break;
            }
        }
    }
}

// Simple interface for DEX pair interaction (V2 and V3 token getters)
interface IUniswapV2Pair {
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

// Uniswap V3 Pool interface
interface IUniswapV3Pool {
    function slot0()
        external
        view
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint16 observationIndex,
            uint16 observationCardinality,
            uint16 observationCardinalityNext,
            uint8 feeProtocol,
            bool unlocked
        );
    function token0() external view returns (address);
    function token1() external view returns (address);
    function liquidity() external view returns (uint128);
}
