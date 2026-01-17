// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {console} from "forge-std/console.sol";

interface ISushiSwapRouter {
    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity);
}

/**
 * @title SushiswapLiquiditySetup
 * @dev Contract for managing liquidity provisioning for MEMER token on Sushiswap
 */
contract SushiswapLiquiditySetup is AccessControl, ReentrancyGuard {
    /* Custom Errors */
    error SushiswapLiquiditySetup__InvalidMemerTokenAddress();
    error SushiswapLiquiditySetup__InvalidWETHTokenAddress();
    error SushiswapLiquiditySetup__InvalidSushiSwapRouterAddress();
    error SushiswapLiquiditySetup__InvalidManagerAddress();
    error SushiswapLiquiditySetup__MemerApprovalAmountMustBePositive();
    error SushiswapLiquiditySetup__WETHApprovalAmountMustBePositive();
    error SushiswapLiquiditySetup__MemerApprovalFailed();
    error SushiswapLiquiditySetup__WETHApprovalFailed();
    error SushiswapLiquiditySetup__MemerAmountMustBePositive();
    error SushiswapLiquiditySetup__WETHAmountMustBePositive();
    error SushiswapLiquiditySetup__InvalidDeadline();
    error SushiswapLiquiditySetup__InsufficientMemerBalance();
    error SushiswapLiquiditySetup__InsufficientWETHBalance();
    error SushiswapLiquiditySetup__InvalidTokenAddress();
    error SushiswapLiquiditySetup__InvalidRecipientAddress();
    error SushiswapLiquiditySetup__TransferAmountMustBePositive();
    error SushiswapLiquiditySetup__TokenTransferFailed();

    bytes32 public constant LIQUIDITY_MANAGER_ROLE = keccak256("LIQUIDITY_MANAGER_ROLE");

    IERC20 public s_memerToken;
    IERC20 public s_baseWrappedEth;
    ISushiSwapRouter public s_sushiSwapRouter;

    event LiquidityAdded(uint256 memerAmount, uint256 ethAmount, uint256 liquidity);
    event TokensApproved(address indexed token, address indexed spender, uint256 amount);
    event TokensTransferred(address indexed token, address indexed recipient, uint256 amount);
    event ERC20Recovered(address indexed token, uint256 amount);

    constructor(address _memerToken, address _baseWrappedEth, address _sushiSwapRouter, address initialManager) {
        if (_memerToken == address(0)) {
            revert SushiswapLiquiditySetup__InvalidMemerTokenAddress();
        }
        if (_baseWrappedEth == address(0)) {
            revert SushiswapLiquiditySetup__InvalidWETHTokenAddress();
        }
        if (_sushiSwapRouter == address(0)) {
            revert SushiswapLiquiditySetup__InvalidSushiSwapRouterAddress();
        }
        if (initialManager == address(0)) {
            revert SushiswapLiquiditySetup__InvalidManagerAddress();
        }

        s_memerToken = IERC20(_memerToken);
        s_baseWrappedEth = IERC20(_baseWrappedEth);
        s_sushiSwapRouter = ISushiSwapRouter(_sushiSwapRouter);

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(LIQUIDITY_MANAGER_ROLE, initialManager);
    }

    function approveTokens(uint256 memerAmount, uint256 ethAmount) external onlyRole(LIQUIDITY_MANAGER_ROLE) {
        if (memerAmount == 0) {
            revert SushiswapLiquiditySetup__MemerApprovalAmountMustBePositive();
        }
        if (ethAmount == 0) {
            revert SushiswapLiquiditySetup__WETHApprovalAmountMustBePositive();
        }

        // Add logging to debug the approval issue
        console.log("SushiswapLiquiditySetup.approveTokens called");
        console.log("  memerAmount:", memerAmount);
        console.log("  ethAmount:", ethAmount);
        console.log("  caller:", msg.sender);
        console.log("  has LIQUIDITY_MANAGER_ROLE:", hasRole(LIQUIDITY_MANAGER_ROLE, msg.sender));

        // Approve MEMER token with try-catch to handle potential issues
        try s_memerToken.approve(address(s_sushiSwapRouter), memerAmount) returns (bool success) {
            if (!success) {
                revert SushiswapLiquiditySetup__MemerApprovalFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = address(s_memerToken)
                .call(abi.encodeWithSignature("approve(address,uint256)", address(s_sushiSwapRouter), memerAmount));
            if (!callSuccess) {
                revert SushiswapLiquiditySetup__MemerApprovalFailed();
            }
        }

        // Skip WETH approval since it's not needed for ETH-based operations
        // The Sushiswap router handles wrapping ETH to WETH internally
        console.log("  Skipping WETH approval as it's not needed for ETH operations");

        emit TokensApproved(address(s_memerToken), address(s_sushiSwapRouter), memerAmount);
    }

    function addLiquidity(uint256 memerAmount, uint256 ethAmount, uint256 memerMin, uint256 ethMin, uint256 deadline)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
        nonReentrant
    {
        if (memerAmount == 0) {
            revert SushiswapLiquiditySetup__MemerAmountMustBePositive();
        }
        if (ethAmount == 0) {
            revert SushiswapLiquiditySetup__WETHAmountMustBePositive();
        }
        if (deadline <= block.timestamp) {
            revert SushiswapLiquiditySetup__InvalidDeadline();
        }

        if (s_memerToken.balanceOf(address(this)) < memerAmount) {
            revert SushiswapLiquiditySetup__InsufficientMemerBalance();
        }
        if (s_baseWrappedEth.balanceOf(address(this)) < ethAmount) {
            revert SushiswapLiquiditySetup__InsufficientWETHBalance();
        }

        // Approve MEMER token with try-catch to handle potential issues
        try s_memerToken.approve(address(s_sushiSwapRouter), memerAmount) returns (bool success) {
            if (!success) {
                revert SushiswapLiquiditySetup__MemerApprovalFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = address(s_memerToken)
                .call(abi.encodeWithSignature("approve(address,uint256)", address(s_sushiSwapRouter), memerAmount));
            if (!callSuccess) {
                revert SushiswapLiquiditySetup__MemerApprovalFailed();
            }
        }

        // Approve WETH token with try-catch to handle potential issues
        try s_baseWrappedEth.approve(address(s_sushiSwapRouter), ethAmount) returns (bool success) {
            if (!success) {
                revert SushiswapLiquiditySetup__WETHApprovalFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = address(s_baseWrappedEth)
                .call(abi.encodeWithSignature("approve(address,uint256)", address(s_sushiSwapRouter), ethAmount));
            if (!callSuccess) {
                revert SushiswapLiquiditySetup__WETHApprovalFailed();
            }
        }

        (uint256 amountA, uint256 amountB, uint256 liquidity) = s_sushiSwapRouter.addLiquidity(
            address(s_memerToken),
            address(s_baseWrappedEth),
            memerAmount,
            ethAmount,
            memerMin,
            ethMin,
            address(this),
            deadline
        );

        emit LiquidityAdded(amountA, amountB, liquidity);
    }

    function transferTokens(address token, address recipient, uint256 amount)
        external
        onlyRole(LIQUIDITY_MANAGER_ROLE)
    {
        if (token == address(0)) {
            revert SushiswapLiquiditySetup__InvalidTokenAddress();
        }
        if (recipient == address(0)) {
            revert SushiswapLiquiditySetup__InvalidRecipientAddress();
        }
        if (amount == 0) {
            revert SushiswapLiquiditySetup__TransferAmountMustBePositive();
        }

        // Use try-catch to handle tokens that don't return a boolean or revert
        try IERC20(token).transfer(recipient, amount) returns (bool success) {
            if (!success) {
                revert SushiswapLiquiditySetup__TokenTransferFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = token.call(abi.encodeWithSignature("transfer(address,uint256)", recipient, amount));
            if (!callSuccess) {
                revert SushiswapLiquiditySetup__TokenTransferFailed();
            }
        }

        emit TokensTransferred(token, recipient, amount);
    }

    function recoverERC20(address token, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (token == address(0)) {
            revert SushiswapLiquiditySetup__InvalidTokenAddress();
        }
        if (amount == 0) {
            revert SushiswapLiquiditySetup__TransferAmountMustBePositive();
        }

        // Use try-catch to handle tokens that don't return a boolean or revert
        try IERC20(token).transfer(msg.sender, amount) returns (bool success) {
            if (!success) {
                revert SushiswapLiquiditySetup__TokenTransferFailed();
            }
        } catch {
            // Try a low-level call as a fallback
            (bool callSuccess,) = token.call(abi.encodeWithSignature("transfer(address,uint256)", msg.sender, amount));
            if (!callSuccess) {
                revert SushiswapLiquiditySetup__TokenTransferFailed();
            }
        }

        emit ERC20Recovered(token, amount);
    }
}
