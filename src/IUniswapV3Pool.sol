// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IUniswapV3Pool
 * @dev This file exists solely to generate ABI for UI consumption
 * @dev It imports the full Uniswap V3 Pool interface
 * @dev This creates out/IUniswapV3Pool.sol/IUniswapV3Pool.json for UI build scripts
 */
import {IUniswapV3Pool} from "lib/v3-core/contracts/interfaces/IUniswapV3Pool.sol";

// This file is never deployed - it only exists to force ABI compilation
// The import creates the ABI file that the UI build scripts expect to find
