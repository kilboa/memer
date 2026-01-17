// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/* Interfaces */

// Minimal WETH interface
interface IWETH {
    function deposit() external payable;
    function withdraw(uint256) external;
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

// Uniswap V3 SwapRouter02 interface (simplified)
interface ISwapRouter02 {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }

    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/**
 * @title SwapHelper
 * @notice Helper contract for testing tier system with Uniswap V3 swaps on Anvil
 * @dev This is a testing utility - not for production use
 *
 * Purpose: Execute swaps through Uniswap to trigger tier validation in MemerCore
 * Note: Completely independent - doesn't modify any existing contracts
 */
contract SwapHelper {
    using SafeERC20 for IERC20;

    /* Errors */
    error SwapHelper__InsufficientOutput();
    error SwapHelper__TransferFailed();
    error SwapHelper__InvalidAmount();

    /* State Variables */
    ISwapRouter02 public immutable swapRouter;
    IWETH public immutable weth;

    /* Events */
    event SwapExecuted(
        address indexed user, address indexed tokenIn, address indexed tokenOut, uint256 amountIn, uint256 amountOut
    );

    /**
     * @notice Constructor
     * @param _swapRouter Uniswap V3 SwapRouter02 address
     * @param _weth WETH address on Base
     * @dev SECURITY: Only deployable on Anvil (chain ID 31337) for testing
     */
    constructor(address _swapRouter, address _weth) {
        // CRITICAL SECURITY CHECK: Prevent deployment on mainnet
        require(block.chainid == 31337, "SwapHelper: Only deployable on Anvil testnet (chain ID 31337)");

        swapRouter = ISwapRouter02(_swapRouter);
        weth = IWETH(_weth);
    }

    /**
     * @notice Swap ETH for MEMER tokens via Uniswap V3
     * @dev This triggers tier validation when MEMER is transferred to recipient
     *
     * Flow:
     * 1. Wrap ETH to WETH
     * 2. Approve Uniswap Router
     * 3. Execute swap via Router
     * 4. MEMER transfers to msg.sender
     * 5. MemerCore._update() is called
     * 6. MemerController.validateTransfer() validates tier limits
     *
     * @param memer MEMER token address
     * @param poolFee Pool fee tier (3000 = 0.3%)
     * @param minAmountOut Minimum MEMER tokens expected (slippage protection)
     * @return amountOut Actual MEMER tokens received
     */
    function swapETHForMEMER(address memer, uint24 poolFee, uint256 minAmountOut)
        external
        payable
        returns (uint256 amountOut)
    {
        if (msg.value == 0) revert SwapHelper__InvalidAmount();

        // Step 1: Wrap ETH to WETH
        weth.deposit{value: msg.value}();

        // Step 2: Approve Uniswap Router to spend WETH
        IERC20(address(weth)).forceApprove(address(swapRouter), msg.value);

        // Step 3: Set up swap parameters
        ISwapRouter02.ExactInputSingleParams memory params = ISwapRouter02.ExactInputSingleParams({
            tokenIn: address(weth),
            tokenOut: memer,
            fee: poolFee,
            recipient: msg.sender, // Send MEMER directly to caller
            amountIn: msg.value,
            amountOutMinimum: minAmountOut,
            sqrtPriceLimitX96: 0 // No price limit
        });

        // Step 4: Execute swap
        amountOut = swapRouter.exactInputSingle(params);

        // Step 5: Verify minimum output
        if (amountOut < minAmountOut) {
            revert SwapHelper__InsufficientOutput();
        }

        emit SwapExecuted(msg.sender, address(weth), memer, msg.value, amountOut);

        return amountOut;
    }

    /**
     * @notice Swap MEMER tokens for ETH via Uniswap V3
     * @dev This also triggers tier validation when MEMER is transferred from user
     *
     * Flow:
     * 1. Transfer MEMER from user to this contract
     * 2. Approve Uniswap Router
     * 3. Execute swap via Router (receives WETH)
     * 4. Unwrap WETH to ETH
     * 5. Send ETH to user
     *
     * @param memer MEMER token address
     * @param poolFee Pool fee tier (3000 = 0.3%)
     * @param amountIn Amount of MEMER to swap
     * @param minAmountOut Minimum ETH expected (slippage protection)
     * @return amountOut Actual ETH received
     */
    function swapMEMERForETH(address memer, uint24 poolFee, uint256 amountIn, uint256 minAmountOut)
        external
        returns (uint256 amountOut)
    {
        if (amountIn == 0) revert SwapHelper__InvalidAmount();

        // Step 1: Transfer MEMER from user to this contract
        // This triggers tier validation!
        IERC20(memer).safeTransferFrom(msg.sender, address(this), amountIn);

        // Step 2: Approve Uniswap Router to spend MEMER
        IERC20(memer).forceApprove(address(swapRouter), amountIn);

        // Step 3: Set up swap parameters
        ISwapRouter02.ExactInputSingleParams memory params = ISwapRouter02.ExactInputSingleParams({
            tokenIn: memer,
            tokenOut: address(weth),
            fee: poolFee,
            recipient: address(this), // Receive WETH here
            amountIn: amountIn,
            amountOutMinimum: minAmountOut,
            sqrtPriceLimitX96: 0 // No price limit
        });

        // Step 4: Execute swap
        amountOut = swapRouter.exactInputSingle(params);

        // Step 5: Verify minimum output
        if (amountOut < minAmountOut) {
            revert SwapHelper__InsufficientOutput();
        }

        // Step 6: Unwrap WETH to ETH
        weth.withdraw(amountOut);

        // Step 7: Send ETH to user
        (bool success,) = msg.sender.call{value: amountOut}("");
        if (!success) revert SwapHelper__TransferFailed();

        emit SwapExecuted(msg.sender, memer, address(weth), amountIn, amountOut);

        return amountOut;
    }

    /**
     * @notice Get the expected amount of MEMER for a given ETH input
     * @dev This is an estimate - actual amount may vary due to slippage
     * @param ethAmount Amount of ETH to swap
     * @return Estimated MEMER tokens (this would need a price oracle in production)
     */
    function estimateMEMEROutput(uint256 ethAmount) external pure returns (uint256) {
        // For testing: rough estimate based on pool prices
        // In production, this would query the pool or use a TWAP oracle
        // Assuming ~$3600/ETH and price from pool analysis
        // This is just for reference - actual swap uses pool state
        return ethAmount * 3467000000000000000000 / 0.013 ether;
    }

    /**
     * @notice Get the expected amount of ETH for a given MEMER input
     * @dev This is an estimate - actual amount may vary due to slippage
     * @param memerAmount Amount of MEMER to swap
     * @return Estimated ETH
     */
    function estimateETHOutput(uint256 memerAmount) external pure returns (uint256) {
        // Inverse of above calculation
        return memerAmount * 0.013 ether / 3467000000000000000000;
    }

    /**
     * @notice Emergency function to recover stuck tokens
     * @dev Only needed if something goes wrong during testing
     * @param token Token address to recover
     * @param amount Amount to recover
     * @param recipient Where to send recovered tokens
     */
    function recoverTokens(address token, uint256 amount, address recipient) external {
        IERC20(token).safeTransfer(recipient, amount);
    }

    /**
     * @notice Emergency function to recover stuck ETH
     * @param recipient Where to send recovered ETH
     */
    function recoverETH(address payable recipient) external {
        uint256 balance = address(this).balance;
        (bool success,) = recipient.call{value: balance}("");
        if (!success) revert SwapHelper__TransferFailed();
    }

    /**
     * @notice Allow contract to receive ETH (needed for WETH unwrapping)
     */
    receive() external payable {}
}
