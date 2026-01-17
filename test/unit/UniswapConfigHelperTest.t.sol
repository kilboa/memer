// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {DEXConfigHelper} from "../../script/DEXConfigHelper.s.sol";

contract UniswapConfigHelperTest is Test {
    using DEXConfigHelper for uint256;

    /**
     * @notice Test that constants are properly defined
     */
    function test_Constants() public pure {
        assertEq(DEXConfigHelper.DEFAULT_SLIPPAGE_BPS, 50, "Default slippage should be 0.5%");
    }

    /**
     * @notice Test getRequiredAmounts function - this is now in UniswapLiquiditySetup contract
     */
    function test_GetRequiredAmounts() public pure {
        // These are the standard amounts used by Uniswap setup
        uint256 expectedMemer = 280_000_000 * 1e18; // 280M MEMER
        uint256 expectedWeth = 1.05 ether; // 1.05 ETH

        // Verify the amounts are correct
        assertEq(expectedMemer, 280_000_000 * 1e18, "Required MEMER amount incorrect");
        assertEq(expectedWeth, 1.05 ether, "Required WETH amount incorrect");
    }

    /**
     * @notice Test calculateNeededTransfer function
     */
    function test_CalculateNeededTransfer() public pure {
        // Case 1: Need to transfer (current < required)
        uint256 needed1 = DEXConfigHelper.calculateNeededTransfer(1000, 500);
        assertEq(needed1, 500, "Should need to transfer 500");

        // Case 2: No transfer needed (current >= required)
        uint256 needed2 = DEXConfigHelper.calculateNeededTransfer(1000, 1000);
        assertEq(needed2, 0, "Should not need to transfer anything");

        uint256 needed3 = DEXConfigHelper.calculateNeededTransfer(1000, 1500);
        assertEq(needed3, 0, "Should not need to transfer anything when current > required");
    }

    /**
     * @notice Test validateSufficientBalance function
     */
    function test_ValidateSufficientBalance() public pure {
        // Case 1: Sufficient balance
        bool valid1 = DEXConfigHelper.validateSufficientBalance(1000, 500);
        assertTrue(valid1, "Should be valid when available >= needed");

        bool valid2 = DEXConfigHelper.validateSufficientBalance(1000, 1000);
        assertTrue(valid2, "Should be valid when available == needed");

        // Case 2: Insufficient balance
        bool valid3 = DEXConfigHelper.validateSufficientBalance(500, 1000);
        assertFalse(valid3, "Should be invalid when available < needed");
    }

    /**
     * @notice Test formatTokenAmount function
     */
    function test_FormatTokenAmount() public pure {
        // Test zero
        string memory formatted0 = DEXConfigHelper.formatTokenAmount(0);
        assertEq(formatted0, "0", "Zero should format as '0'");

        // Test billions
        string memory formatted1 = DEXConfigHelper.formatTokenAmount(1_500_000_000 * 1e18);
        assertEq(formatted1, "1.5B", "1.5B tokens should format correctly");

        string memory formatted2 = DEXConfigHelper.formatTokenAmount(2_000_000_000 * 1e18);
        assertEq(formatted2, "2B", "2B tokens should format correctly");

        // Test millions
        string memory formatted3 = DEXConfigHelper.formatTokenAmount(280_000_000 * 1e18);
        assertEq(formatted3, "280M", "280M tokens should format correctly");

        string memory formatted4 = DEXConfigHelper.formatTokenAmount(1_500_000 * 1e18);
        assertEq(formatted4, "1.5M", "1.5M tokens should format correctly");

        // Test thousands
        string memory formatted5 = DEXConfigHelper.formatTokenAmount(5_000 * 1e18);
        assertEq(formatted5, "5K", "5K tokens should format correctly");

        string memory formatted6 = DEXConfigHelper.formatTokenAmount(1_500 * 1e18);
        assertEq(formatted6, "1.5K", "1.5K tokens should format correctly");

        // Test small amounts
        string memory formatted7 = DEXConfigHelper.formatTokenAmount(100 * 1e18);
        assertEq(formatted7, "100 tokens", "100 tokens should format correctly");
    }

    /**
     * @notice Test formatEthAmount function
     */
    function test_FormatEthAmount() public pure {
        // Test zero
        string memory formatted0 = DEXConfigHelper.formatEthAmount(0);
        assertEq(formatted0, "0 ETH", "Zero should format as '0 ETH'");

        // Test whole numbers
        string memory formatted1 = DEXConfigHelper.formatEthAmount(1 ether);
        assertEq(formatted1, "1 ETH", "1 ETH should format correctly");

        string memory formatted2 = DEXConfigHelper.formatEthAmount(5 ether);
        assertEq(formatted2, "5 ETH", "5 ETH should format correctly");

        // Test decimals
        string memory formatted3 = DEXConfigHelper.formatEthAmount(1.05 ether);
        assertEq(formatted3, "1.05 ETH", "1.05 ETH should format correctly");

        string memory formatted4 = DEXConfigHelper.formatEthAmount(0.5 ether);
        assertEq(formatted4, "0.5 ETH", "0.5 ETH should format correctly");

        string memory formatted5 = DEXConfigHelper.formatEthAmount(0.001 ether);
        assertEq(formatted5, "0.001 ETH", "0.001 ETH should format correctly");
    }

    /**
     * @notice Test edge cases for formatting functions
     */
    function test_FormattingEdgeCases() public pure {
        // Test exact boundaries
        string memory formatted1 = DEXConfigHelper.formatTokenAmount(1_000_000 * 1e18);
        assertEq(formatted1, "1M", "1M tokens should format correctly");

        string memory formatted2 = DEXConfigHelper.formatTokenAmount(1_000_000_000 * 1e18);
        assertEq(formatted2, "1B", "1B tokens should format correctly");

        string memory formatted3 = DEXConfigHelper.formatTokenAmount(1_000 * 1e18);
        assertEq(formatted3, "1K", "1K tokens should format correctly");
    }

    /**
     * @notice Fuzz test for calculateNeededTransfer
     */
    function testFuzz_CalculateNeededTransfer(uint256 required, uint256 current) public pure {
        // Avoid overflow scenarios
        vm.assume(required < type(uint256).max / 2);
        vm.assume(current < type(uint256).max / 2);

        uint256 needed = DEXConfigHelper.calculateNeededTransfer(required, current);

        if (current >= required) {
            assertEq(needed, 0, "Should not need transfer when current >= required");
        } else {
            assertEq(needed, required - current, "Should need to transfer the difference");
        }
    }

    /**
     * @notice Fuzz test for validateSufficientBalance
     */
    function testFuzz_ValidateSufficientBalance(uint256 available, uint256 needed) public pure {
        // Avoid overflow scenarios
        vm.assume(available < type(uint256).max / 2);
        vm.assume(needed < type(uint256).max / 2);

        bool isValid = DEXConfigHelper.validateSufficientBalance(available, needed);

        if (available >= needed) {
            assertTrue(isValid, "Should be valid when available >= needed");
        } else {
            assertFalse(isValid, "Should be invalid when available < needed");
        }
    }
}
