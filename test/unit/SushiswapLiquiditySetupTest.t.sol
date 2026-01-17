// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {SushiswapLiquiditySetup} from "../../src/SushiswapLiquiditySetup.sol";
// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title SushiswapLiquiditySetupTest
 * @dev Comprehensive tests for the SushiswapLiquiditySetup contract
 */
contract SushiswapLiquiditySetupTest is Test {
    // Mock addresses
    address private constant MANAGER = address(0x1);
    address private constant NON_MANAGER = address(0x2);
    address private constant RECIPIENT = address(0x3);

    // Test variables
    SushiswapLiquiditySetup private liquiditySetup;
    MockERC20 private memerToken;
    MockERC20 private wethToken;
    MockSushiSwapRouter private sushiSwapRouter;

    // Test parameters
    uint256 private constant MEMER_AMOUNT = 1000 * 1e18;
    uint256 private constant ETH_AMOUNT = 2 * 1e18;
    uint256 private constant MEMER_MIN = 900 * 1e18;
    uint256 private constant ETH_MIN = 1.8 * 1e18;
    uint256 private DEADLINE;

    function setUp() public {
        // Deploy mock tokens and router
        memerToken = new MockERC20("Memer Token", "MEMER");
        wethToken = new MockERC20("Wrapped Ether", "WETH");
        sushiSwapRouter = new MockSushiSwapRouter();

        // Deploy SushiswapLiquiditySetup
        liquiditySetup =
            new SushiswapLiquiditySetup(address(memerToken), address(wethToken), address(sushiSwapRouter), MANAGER);

        // Fund the liquidity setup contract with tokens
        memerToken.mint(address(liquiditySetup), MEMER_AMOUNT * 2);
        wethToken.mint(address(liquiditySetup), ETH_AMOUNT * 2);

        // Set deadline for tests
        DEADLINE = block.timestamp + 1 hours;
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function testConstructor() public view {
        // Verify state variables
        assertEq(address(liquiditySetup.s_memerToken()), address(memerToken), "Memer token address mismatch");
        assertEq(address(liquiditySetup.s_baseWrappedEth()), address(wethToken), "WETH token address mismatch");
        assertEq(
            address(liquiditySetup.s_sushiSwapRouter()), address(sushiSwapRouter), "SushiSwap router address mismatch"
        );
        assertTrue(liquiditySetup.hasRole(liquiditySetup.LIQUIDITY_MANAGER_ROLE(), MANAGER), "Manager role not granted");
        assertTrue(liquiditySetup.hasRole(liquiditySetup.DEFAULT_ADMIN_ROLE(), address(this)), "Admin role not granted");
    }

    function testConstructorRevertInvalidMemerTokenAddress() public {
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidMemerTokenAddress.selector);
        new SushiswapLiquiditySetup(address(0), address(wethToken), address(sushiSwapRouter), MANAGER);
    }

    function testConstructorRevertInvalidWETHTokenAddress() public {
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidWETHTokenAddress.selector);
        new SushiswapLiquiditySetup(address(memerToken), address(0), address(sushiSwapRouter), MANAGER);
    }

    function testConstructorRevertInvalidSushiSwapRouterAddress() public {
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidSushiSwapRouterAddress.selector);
        new SushiswapLiquiditySetup(address(memerToken), address(wethToken), address(0), MANAGER);
    }

    function testConstructorRevertInvalidManagerAddress() public {
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidManagerAddress.selector);
        new SushiswapLiquiditySetup(address(memerToken), address(wethToken), address(sushiSwapRouter), address(0));
    }

    /*//////////////////////////////////////////////////////////////
                        APPROVE TOKENS TESTS
    //////////////////////////////////////////////////////////////*/

    function testApproveTokens() public {
        // Call approveTokens as manager
        vm.prank(MANAGER);
        liquiditySetup.approveTokens(MEMER_AMOUNT, ETH_AMOUNT);

        // Verify approvals
        assertEq(
            memerToken.allowance(address(liquiditySetup), address(sushiSwapRouter)),
            MEMER_AMOUNT,
            "Memer token approval mismatch"
        );
    }

    function testApproveTokensRevertNotManager() public {
        // Call approveTokens as non-manager
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.approveTokens(MEMER_AMOUNT, ETH_AMOUNT);
    }

    function testApproveTokensRevertZeroMemerAmount() public {
        // Call approveTokens with zero Memer amount
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__MemerApprovalAmountMustBePositive.selector);
        liquiditySetup.approveTokens(0, ETH_AMOUNT);
    }

    function testApproveTokensRevertZeroEthAmount() public {
        // Call approveTokens with zero ETH amount
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__WETHApprovalAmountMustBePositive.selector);
        liquiditySetup.approveTokens(MEMER_AMOUNT, 0);
    }

    function testApproveTokensMemerApprovalFailed() public {
        // Make the Memer token approval fail
        memerToken.setShouldApproveFail(true);

        // Call approveTokens
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__MemerApprovalFailed.selector);
        liquiditySetup.approveTokens(MEMER_AMOUNT, ETH_AMOUNT);
    }

    /*//////////////////////////////////////////////////////////////
                        ADD LIQUIDITY TESTS
    //////////////////////////////////////////////////////////////*/

    function testAddLiquidity() public {
        // Call addLiquidity as manager
        vm.prank(MANAGER);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);

        // Verify router was called with correct parameters
        (
            address tokenA,
            address tokenB,
            uint256 amountADesired,
            uint256 amountBDesired,
            uint256 amountAMin,
            uint256 amountBMin,
            address to,
            uint256 deadline
        ) = sushiSwapRouter.getLastAddLiquidityCall();

        assertEq(tokenA, address(memerToken), "Token A mismatch");
        assertEq(tokenB, address(wethToken), "Token B mismatch");
        assertEq(amountADesired, MEMER_AMOUNT, "Amount A desired mismatch");
        assertEq(amountBDesired, ETH_AMOUNT, "Amount B desired mismatch");
        assertEq(amountAMin, MEMER_MIN, "Amount A min mismatch");
        assertEq(amountBMin, ETH_MIN, "Amount B min mismatch");
        assertEq(to, address(liquiditySetup), "Recipient mismatch");
        assertEq(deadline, DEADLINE, "Deadline mismatch");
    }

    function testAddLiquidityRevertNotManager() public {
        // Call addLiquidity as non-manager
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityRevertZeroMemerAmount() public {
        // Call addLiquidity with zero Memer amount
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__MemerAmountMustBePositive.selector);
        liquiditySetup.addLiquidity(0, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityRevertZeroEthAmount() public {
        // Call addLiquidity with zero ETH amount
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__WETHAmountMustBePositive.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, 0, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityRevertInvalidDeadline() public {
        // Call addLiquidity with past deadline
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidDeadline.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, block.timestamp - 1);
    }

    function testAddLiquidityRevertInsufficientMemerBalance() public {
        // Burn all Memer tokens from the contract
        vm.startPrank(address(liquiditySetup));
        bool success = memerToken.transfer(address(0xdead), memerToken.balanceOf(address(liquiditySetup)));
        require(success, "Failed to burn MEMER tokens");
        vm.stopPrank();

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InsufficientMemerBalance.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityRevertInsufficientWETHBalance() public {
        // Burn all WETH tokens from the contract
        vm.startPrank(address(liquiditySetup));
        bool success = wethToken.transfer(address(0xdead), wethToken.balanceOf(address(liquiditySetup)));
        require(success, "Failed to burn WETH tokens");
        vm.stopPrank();

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InsufficientWETHBalance.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityMemerApprovalFailed() public {
        // Make the Memer token approval fail
        memerToken.setShouldApproveFail(true);

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__MemerApprovalFailed.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    function testAddLiquidityWETHApprovalFailed() public {
        // Make the WETH token approval fail
        wethToken.setShouldApproveFail(true);

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__WETHApprovalFailed.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, ETH_AMOUNT, MEMER_MIN, ETH_MIN, DEADLINE);
    }

    /*//////////////////////////////////////////////////////////////
                        TRANSFER TOKENS TESTS
    //////////////////////////////////////////////////////////////*/

    function testTransferTokens() public {
        // Call transferTokens as manager
        vm.prank(MANAGER);
        liquiditySetup.transferTokens(address(memerToken), RECIPIENT, MEMER_AMOUNT);

        // Verify transfer
        assertEq(memerToken.balanceOf(RECIPIENT), MEMER_AMOUNT, "Recipient balance mismatch");
    }

    function testTransferTokensRevertNotManager() public {
        // Call transferTokens as non-manager
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.transferTokens(address(memerToken), RECIPIENT, MEMER_AMOUNT);
    }

    function testTransferTokensRevertInvalidTokenAddress() public {
        // Call transferTokens with zero token address
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidTokenAddress.selector);
        liquiditySetup.transferTokens(address(0), RECIPIENT, MEMER_AMOUNT);
    }

    function testTransferTokensRevertInvalidRecipientAddress() public {
        // Call transferTokens with zero recipient address
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidRecipientAddress.selector);
        liquiditySetup.transferTokens(address(memerToken), address(0), MEMER_AMOUNT);
    }

    function testTransferTokensRevertZeroAmount() public {
        // Call transferTokens with zero amount
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__TransferAmountMustBePositive.selector);
        liquiditySetup.transferTokens(address(memerToken), RECIPIENT, 0);
    }

    function testTransferTokensRevertTransferFailed() public {
        // Make the token transfer fail
        memerToken.setShouldTransferFail(true);

        // Call transferTokens
        vm.prank(MANAGER);
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__TokenTransferFailed.selector);
        liquiditySetup.transferTokens(address(memerToken), RECIPIENT, MEMER_AMOUNT);
    }

    /*//////////////////////////////////////////////////////////////
                        RECOVER ERC20 TESTS
    //////////////////////////////////////////////////////////////*/

    function testRecoverERC20() public {
        // Call recoverERC20 as admin
        liquiditySetup.recoverERC20(address(memerToken), MEMER_AMOUNT);

        // Verify recovery
        assertEq(memerToken.balanceOf(address(this)), MEMER_AMOUNT, "Admin balance mismatch");
    }

    function testRecoverERC20RevertNotAdmin() public {
        // Call recoverERC20 as non-admin
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.recoverERC20(address(memerToken), MEMER_AMOUNT);
    }

    function testRecoverERC20RevertInvalidTokenAddress() public {
        // Call recoverERC20 with zero token address
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__InvalidTokenAddress.selector);
        liquiditySetup.recoverERC20(address(0), MEMER_AMOUNT);
    }

    function testRecoverERC20RevertZeroAmount() public {
        // Call recoverERC20 with zero amount
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__TransferAmountMustBePositive.selector);
        liquiditySetup.recoverERC20(address(memerToken), 0);
    }

    function testRecoverERC20RevertTransferFailed() public {
        // Make the token transfer fail
        memerToken.setShouldTransferFail(true);

        // Call recoverERC20
        vm.expectRevert(SushiswapLiquiditySetup.SushiswapLiquiditySetup__TokenTransferFailed.selector);
        liquiditySetup.recoverERC20(address(memerToken), MEMER_AMOUNT);
    }
}

/*//////////////////////////////////////////////////////////////
                        MOCK CONTRACTS
//////////////////////////////////////////////////////////////*/

contract MockERC20 is ERC20 {
    bool private s_shouldApproveFail;
    bool private s_shouldTransferFail;

    constructor(string memory name, string memory symbol) ERC20(name, symbol) {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function setShouldApproveFail(bool shouldFail) external {
        s_shouldApproveFail = shouldFail;
    }

    function setShouldTransferFail(bool shouldFail) external {
        s_shouldTransferFail = shouldFail;
    }

    function approve(address spender, uint256 amount) public override returns (bool) {
        if (s_shouldApproveFail) {
            return false;
        }
        return super.approve(spender, amount);
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        if (s_shouldTransferFail) {
            return false;
        }
        return super.transfer(to, amount);
    }
}

contract MockSushiSwapRouter {
    // Store the last addLiquidity call parameters
    address private s_lastTokenA;
    address private s_lastTokenB;
    uint256 private s_lastAmountADesired;
    uint256 private s_lastAmountBDesired;
    uint256 private s_lastAmountAMin;
    uint256 private s_lastAmountBMin;
    address private s_lastTo;
    uint256 private s_lastDeadline;

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity) {
        // Store parameters
        s_lastTokenA = tokenA;
        s_lastTokenB = tokenB;
        s_lastAmountADesired = amountADesired;
        s_lastAmountBDesired = amountBDesired;
        s_lastAmountAMin = amountAMin;
        s_lastAmountBMin = amountBMin;
        s_lastTo = to;
        s_lastDeadline = deadline;

        // Return values
        return (amountADesired, amountBDesired, amountADesired + amountBDesired);
    }

    function getLastAddLiquidityCall()
        external
        view
        returns (
            address tokenA,
            address tokenB,
            uint256 amountADesired,
            uint256 amountBDesired,
            uint256 amountAMin,
            uint256 amountBMin,
            address to,
            uint256 deadline
        )
    {
        return (
            s_lastTokenA,
            s_lastTokenB,
            s_lastAmountADesired,
            s_lastAmountBDesired,
            s_lastAmountAMin,
            s_lastAmountBMin,
            s_lastTo,
            s_lastDeadline
        );
    }
}
