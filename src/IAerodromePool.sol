// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IPool} from "lib/contracts/contracts/interfaces/IPool.sol";

/**
 * @title IAerodromePool
 * @notice Re-export of Aerodrome's IPool interface with semantic naming for UI consumption
 * @dev This generates a complete ABI with all pool functions for UI integration
 * @dev Inherits all IPool functions including:
 *      - getReserves() - Returns current reserves and timestamp
 *      - token0() / token1() - Returns token addresses in the pool
 *      - metadata() - Returns decimals, reserves, stable flag, and token addresses
 *      - claimFees() - Claim accumulated but unclaimed fees
 *      - stable() - Returns true if stable pool, false if volatile
 *      - reserve0() / reserve1() - Individual reserve amounts
 *      - mint() / burn() / swap() - Core AMM functions
 *      - And 40+ more pool management and query functions
 */
interface IAerodromePool is IPool {
    // Inherits all IPool functions from lib/contracts/contracts/interfaces/IPool.sol
    // No additional functions needed - this interface serves as a semantic wrapper
    // for ABI generation and UI integration

    }
