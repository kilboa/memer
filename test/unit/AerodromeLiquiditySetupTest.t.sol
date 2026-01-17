// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {AerodromeLiquiditySetup} from "../../src/AerodromeLiquiditySetup.sol";
// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title AerodromeLiquiditySetupTest
 * @dev Comprehensive tests for the AerodromeLiquiditySetup contract
 */
contract AerodromeLiquiditySetupTest is Test {
    // Mock addresses
    address private constant MANAGER = address(0x1);
    address private constant NON_MANAGER = address(0x2);
    address private constant RECIPIENT = address(0x3);

    // Test variables
    AerodromeLiquiditySetup private liquiditySetup;
    MockERC20 private memerToken;
    MockERC20 private baseToken;
    MockAerodromeFactory private aerodromeFactory;

    // Test parameters
    uint256 private constant MEMER_AMOUNT = 1000 * 1e18;
    uint256 private constant BASE_AMOUNT = 2 * 1e18;
    uint256 private constant MEMER_MIN = 900 * 1e18;
    uint256 private constant BASE_MIN = 1.8 * 1e18;
    uint256 private DEADLINE;

    function setUp() public {
        // Deploy mock tokens and factory
        memerToken = new MockERC20("Memer Token", "MEMER");
        baseToken = new MockERC20("Base Token", "BASE");
        aerodromeFactory = new MockAerodromeFactory();

        // Deploy AerodromeLiquiditySetup
        liquiditySetup =
            new AerodromeLiquiditySetup(address(memerToken), address(baseToken), address(aerodromeFactory), MANAGER);

        // Fund the liquidity setup contract with tokens
        memerToken.mint(address(liquiditySetup), MEMER_AMOUNT * 2);
        baseToken.mint(address(liquiditySetup), BASE_AMOUNT * 2);

        // Set deadline for tests
        DEADLINE = block.timestamp + 1 hours;
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function testConstructor() public view {
        // Verify state variables
        assertEq(address(liquiditySetup.s_memerToken()), address(memerToken), "Memer token address mismatch");
        assertEq(address(liquiditySetup.s_baseToken()), address(baseToken), "Base token address mismatch");
        assertEq(address(liquiditySetup.s_aerodromeFactory()), address(aerodromeFactory), "Factory address mismatch");
        assertTrue(liquiditySetup.hasRole(liquiditySetup.LIQUIDITY_MANAGER_ROLE(), MANAGER), "Manager role not granted");
        assertTrue(liquiditySetup.hasRole(liquiditySetup.DEFAULT_ADMIN_ROLE(), address(this)), "Admin role not granted");
    }

    function testConstructorRevertInvalidMemerTokenAddress() public {
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidMemerTokenAddress.selector);
        new AerodromeLiquiditySetup(address(0), address(baseToken), address(aerodromeFactory), MANAGER);
    }

    function testConstructorRevertInvalidBaseTokenAddress() public {
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidBaseTokenAddress.selector);
        new AerodromeLiquiditySetup(address(memerToken), address(0), address(aerodromeFactory), MANAGER);
    }

    function testConstructorRevertInvalidAerodromeFactoryAddress() public {
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidAerodromeRouterAddress.selector);
        new AerodromeLiquiditySetup(address(memerToken), address(baseToken), address(0), MANAGER);
    }

    function testConstructorRevertInvalidManagerAddress() public {
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidManagerAddress.selector);
        new AerodromeLiquiditySetup(address(memerToken), address(baseToken), address(aerodromeFactory), address(0));
    }

    /*//////////////////////////////////////////////////////////////
                        APPROVE TOKENS TESTS
    //////////////////////////////////////////////////////////////*/

    function testApproveTokens() public {
        // Call approveTokens as manager (factory-based approach)
        vm.prank(MANAGER);
        liquiditySetup.approveTokens(MEMER_AMOUNT, BASE_AMOUNT);

        // Note: With factory-based approach, no actual approvals are made
        // This test verifies the function executes without reverting
        // The contract now uses direct transfers to pools instead of approvals
    }

    function testApproveTokensRevertNotManager() public {
        // Call approveTokens as non-manager
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.approveTokens(MEMER_AMOUNT, BASE_AMOUNT);
    }

    function testApproveTokensWithZeroAmounts() public {
        // Call approveTokens with zero amounts (should not revert in factory approach)
        vm.prank(MANAGER);
        liquiditySetup.approveTokens(0, 0);

        // Function should execute without reverting since it's now a legacy function
    }

    /*//////////////////////////////////////////////////////////////
                        ADD LIQUIDITY TESTS
    //////////////////////////////////////////////////////////////*/

    function testAddLiquidity() public {
        // Get initial token balances
        uint256 initialMemerBalance = memerToken.balanceOf(address(liquiditySetup));
        uint256 initialBaseBalance = baseToken.balanceOf(address(liquiditySetup));

        // Call addLiquidity as manager
        vm.prank(MANAGER);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);

        // Verify tokens were transferred from the contract (factory-based approach)
        assertEq(
            memerToken.balanceOf(address(liquiditySetup)),
            initialMemerBalance - MEMER_AMOUNT,
            "MEMER tokens not transferred"
        );
        assertEq(
            baseToken.balanceOf(address(liquiditySetup)),
            initialBaseBalance - BASE_AMOUNT,
            "Base tokens not transferred"
        );

        // Verify a pool was created (if it didn't exist)
        address pool = aerodromeFactory.getPool(address(memerToken), address(baseToken), false);
        assertTrue(pool != address(0), "Pool should exist after liquidity addition");
    }

    function testAddLiquidityRevertNotManager() public {
        // Call addLiquidity as non-manager
        vm.prank(NON_MANAGER);
        vm.expectRevert(); // AccessControl: account is missing role
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityRevertZeroMemerAmount() public {
        // Call addLiquidity with zero Memer amount
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__MemerAmtNotAboveZero.selector);
        liquiditySetup.addLiquidity(0, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityRevertZeroBaseAmount() public {
        // Call addLiquidity with zero base amount
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__BaseAmtNotAboveZero.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, 0, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityRevertInvalidDeadline() public {
        // Call addLiquidity with past deadline
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidDeadline.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, block.timestamp - 1);
    }

    function testAddLiquidityRevertInsufficientMemerBalance() public {
        // Burn all Memer tokens from the contract
        vm.startPrank(address(liquiditySetup));
        require(memerToken.transfer(address(0xdead), memerToken.balanceOf(address(liquiditySetup))), "Transfer failed");
        vm.stopPrank();

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InsufficientMemerBalance.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityRevertInsufficientBaseTokenBalance() public {
        // Burn all base tokens from the contract
        vm.startPrank(address(liquiditySetup));
        require(baseToken.transfer(address(0xdead), baseToken.balanceOf(address(liquiditySetup))), "Transfer failed");
        vm.stopPrank();

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InsufficientBaseTknBalance.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityMemerTransferFailed() public {
        // Make the Memer token transfer fail (factory-based approach uses transfers, not approvals)
        memerToken.setShouldTransferFail(true);

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__MemerApprFailed.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
    }

    function testAddLiquidityBaseTokenTransferFailed() public {
        // Make the base token transfer fail (factory-based approach uses transfers, not approvals)
        baseToken.setShouldTransferFail(true);

        // Call addLiquidity
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__BaseTknApprFailed.selector);
        liquiditySetup.addLiquidity(MEMER_AMOUNT, BASE_AMOUNT, MEMER_MIN, BASE_MIN, DEADLINE);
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
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidTokenAddress.selector);
        liquiditySetup.transferTokens(address(0), RECIPIENT, MEMER_AMOUNT);
    }

    function testTransferTokensRevertInvalidRecipientAddress() public {
        // Call transferTokens with zero recipient address
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidRecipientAddress.selector);
        liquiditySetup.transferTokens(address(memerToken), address(0), MEMER_AMOUNT);
    }

    function testTransferTokensRevertZeroAmount() public {
        // Call transferTokens with zero amount
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__TransferAmountMustBePositive.selector);
        liquiditySetup.transferTokens(address(memerToken), RECIPIENT, 0);
    }

    function testTransferTokensRevertTransferFailed() public {
        // Make the token transfer fail
        memerToken.setShouldTransferFail(true);

        // Call transferTokens
        vm.prank(MANAGER);
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__TransferFailed.selector);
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
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__InvalidTokenAddress.selector);
        liquiditySetup.recoverERC20(address(0), MEMER_AMOUNT);
    }

    function testRecoverERC20RevertZeroAmount() public {
        // Call recoverERC20 with zero amount
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__RecoveryAmountMustBePositive.selector);
        liquiditySetup.recoverERC20(address(memerToken), 0);
    }

    function testRecoverERC20RevertTransferFailed() public {
        // Make the token transfer fail
        memerToken.setShouldTransferFail(true);

        // Call recoverERC20
        vm.expectRevert(AerodromeLiquiditySetup.AerodromeLiquiditySetup__TransferFailed.selector);
        liquiditySetup.recoverERC20(address(memerToken), MEMER_AMOUNT);
    }

    /*//////////////////////////////////////////////////////////////
                        FEE MANAGEMENT TESTS
    //////////////////////////////////////////////////////////////*/

    // Note: These tests are simplified since we need enhanced mock contracts
    // for full fee management testing. For now, we'll test basic functionality.

    function testGetUnclaimedFeesBasic() public {
        // This test will be enhanced once we have proper mock contracts
        // For now, just test that the function exists and doesn't revert with invalid pool
        address nonExistentPool = address(0x999);

        vm.expectRevert("Pool not managed by this contract");
        liquiditySetup.getUnclaimedFees(nonExistentPool);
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

contract MockAerodromeFactory {
    mapping(address => mapping(address => mapping(bool => address))) private s_pools;
    address private s_lastCreatedPool;

    function createPool(address tokenA, address tokenB, bool stable) external returns (address pool) {
        // Create a mock pool address
        pool = address(uint160(uint256(keccak256(abi.encodePacked(tokenA, tokenB, stable)))));
        s_pools[tokenA][tokenB][stable] = pool;
        s_pools[tokenB][tokenA][stable] = pool;
        s_lastCreatedPool = pool;

        // Deploy a mock pool contract
        MockAerodromePool mockPool = new MockAerodromePool(tokenA, tokenB, stable);
        return address(mockPool);
    }

    function getPool(address tokenA, address tokenB, bool stable) external view returns (address pool) {
        return s_pools[tokenA][tokenB][stable];
    }

    function getLastCreatedPool() external view returns (address) {
        return s_lastCreatedPool;
    }
}

contract MockAerodromePool {
    address public token0;
    address public token1;
    bool public stable;
    uint256 private s_liquidityMinted;

    constructor(address _token0, address _token1, bool _stable) {
        token0 = _token0;
        token1 = _token1;
        stable = _stable;
    }

    function mint(
        address /*to*/
    )
        external
        returns (uint256 liquidity)
    {
        // Mock liquidity calculation
        liquidity = 1000 * 1e18;
        s_liquidityMinted = liquidity;
        return liquidity;
    }

    function getReserves() external view returns (uint256 reserve0, uint256 reserve1, uint256 blockTimestampLast) {
        return (1000 * 1e18, 2 * 1e18, block.timestamp);
    }

    function getLiquidityMinted() external view returns (uint256) {
        return s_liquidityMinted;
    }
}
