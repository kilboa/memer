// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

interface IAerodromeFactory {
    function createPool(address tokenA, address tokenB, bool stable) external returns (address pool);
    function getPool(address tokenA, address tokenB, bool stable) external view returns (address pool);
}

interface IAerodromePool {
    function mint(address to) external returns (uint256 liquidity);
    function getReserves() external view returns (uint256 reserve0, uint256 reserve1, uint256 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function stable() external view returns (bool);
}

// Enhanced interfaces for fee management
interface IAerodromePoolExtended {
    function claimFees() external returns (uint256 claimed0, uint256 claimed1);
    function pendingFees() external view returns (uint256 fee0, uint256 fee1);
    function fees() external view returns (address feesContract);
}

interface IAerodromeGauge {
    function getReward(address account, address[] memory tokens) external;
    function earned(address token, address account) external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}

interface IAerodromeFees {
    function claimFeesFor(address recipient, uint256 amount0, uint256 amount1) external;
    function tokens() external view returns (address token0, address token1);
}

interface IERC20Extended {
    function symbol() external view returns (string memory);
    function name() external view returns (string memory);
    function decimals() external view returns (uint8);
}
