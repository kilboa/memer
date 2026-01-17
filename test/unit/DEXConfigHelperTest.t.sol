// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {DEXConfigHelper} from "../../script/DEXConfigHelper.s.sol";

// Helper contract to test library functions that revert
contract DEXConfigHelperWrapper {
    function logPreFlightValidation(
        string memory dexName,
        uint256 memerRequired,
        uint256 ethRequired,
        uint256 memerAvailable,
        uint256 ethAvailable
    ) external pure {
        DEXConfigHelper.logPreFlightValidation(dexName, memerRequired, ethRequired, memerAvailable, ethAvailable);
    }
}

contract DEXConfigHelperTest is Test {
    using DEXConfigHelper for uint256;

    DEXConfigHelperWrapper private wrapper;

    function setUp() public {
        wrapper = new DEXConfigHelperWrapper();
    }

    function test_formatTokenAmount_Zero() public pure {
        uint256 amount = 0;
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "0");
    }

    function test_formatTokenAmount_SmallAmount() public pure {
        uint256 amount = 500 * 1e18; // 500 tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "500 tokens");
    }

    function test_formatTokenAmount_Thousands() public pure {
        uint256 amount = 5_000 * 1e18; // 5K tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "5K");
    }

    function test_formatTokenAmount_ThousandsWithDecimal() public pure {
        uint256 amount = 5_500 * 1e18; // 5.5K tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "5.5K");
    }

    function test_formatTokenAmount_Millions() public pure {
        uint256 amount = 280_000_000 * 1e18; // 280M tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "280M");
    }

    function test_formatTokenAmount_MillionsWithDecimal() public pure {
        uint256 amount = 280_500_000 * 1e18; // 280.5M tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "280.5M");
    }

    function test_formatTokenAmount_Billions() public pure {
        uint256 amount = 1_000_000_000 * 1e18; // 1B tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "1B");
    }

    function test_formatTokenAmount_BillionsWithDecimal() public pure {
        uint256 amount = 1_500_000_000 * 1e18; // 1.5B tokens
        string memory formatted = DEXConfigHelper.formatTokenAmount(amount);
        assertEq(formatted, "1.5B");
    }

    function test_formatEthAmount_Zero() public pure {
        uint256 amount = 0;
        string memory formatted = DEXConfigHelper.formatEthAmount(amount);
        assertEq(formatted, "0 ETH");
    }

    function test_formatEthAmount_WholeNumber() public pure {
        uint256 amount = 1 ether;
        string memory formatted = DEXConfigHelper.formatEthAmount(amount);
        assertEq(formatted, "1 ETH");
    }

    function test_formatEthAmount_WithDecimals() public pure {
        uint256 amount = 1.05 ether;
        string memory formatted = DEXConfigHelper.formatEthAmount(amount);
        assertEq(formatted, "1.05 ETH");
    }

    function test_formatEthAmount_SmallDecimals() public pure {
        uint256 amount = 0.001 ether;
        string memory formatted = DEXConfigHelper.formatEthAmount(amount);
        assertEq(formatted, "0.001 ETH");
    }

    function test_formatEthAmount_TinyDecimals() public pure {
        uint256 amount = 0.0001 ether;
        string memory formatted = DEXConfigHelper.formatEthAmount(amount);
        assertEq(formatted, "0.000 ETH"); // Shows 3 decimal places, rounds to 0.000
    }

    function test_calculateNeededTransfer_Sufficient() public pure {
        uint256 needed = DEXConfigHelper.calculateNeededTransfer(100, 150);
        assertEq(needed, 0);
    }

    function test_calculateNeededTransfer_Exact() public pure {
        uint256 needed = DEXConfigHelper.calculateNeededTransfer(100, 100);
        assertEq(needed, 0);
    }

    function test_calculateNeededTransfer_Insufficient() public pure {
        uint256 needed = DEXConfigHelper.calculateNeededTransfer(150, 100);
        assertEq(needed, 50);
    }

    function test_validateSufficientBalance_True() public pure {
        bool sufficient = DEXConfigHelper.validateSufficientBalance(150, 100);
        assertTrue(sufficient);
    }

    function test_validateSufficientBalance_Exact() public pure {
        bool sufficient = DEXConfigHelper.validateSufficientBalance(100, 100);
        assertTrue(sufficient);
    }

    function test_validateSufficientBalance_False() public pure {
        bool sufficient = DEXConfigHelper.validateSufficientBalance(100, 150);
        assertFalse(sufficient);
    }

    function test_calculateMinAmount_DefaultSlippage() public pure {
        uint256 amount = 1000;
        uint256 minAmount = DEXConfigHelper.calculateMinAmount(amount, DEXConfigHelper.DEFAULT_SLIPPAGE_BPS);
        assertEq(minAmount, 995); // 0.5% slippage: 1000 * 9950 / 10000 = 995
    }

    function test_calculateMinAmount_OnePercentSlippage() public pure {
        uint256 amount = 1000;
        uint256 minAmount = DEXConfigHelper.calculateMinAmount(amount, 100); // 1% slippage
        assertEq(minAmount, 990); // 1000 * 9900 / 10000 = 990
    }

    function test_calculateMinAmount_ZeroSlippage() public pure {
        uint256 amount = 1000;
        uint256 minAmount = DEXConfigHelper.calculateMinAmount(amount, 0);
        assertEq(minAmount, 1000); // No slippage
    }

    function test_logPreFlightValidation_Sufficient() public pure {
        // This test verifies the function doesn't revert with sufficient funds
        // We can't easily test console output, but we can test it doesn't revert
        uint256 memerRequired = 100 * 1e18;
        uint256 ethRequired = 1 ether;
        uint256 memerAvailable = 200 * 1e18;
        uint256 ethAvailable = 2 ether;

        // Should not revert
        DEXConfigHelper.logPreFlightValidation("TestDEX", memerRequired, ethRequired, memerAvailable, ethAvailable);
    }

    function test_logPreFlightValidation_InsufficientMemer() public {
        uint256 memerRequired = 200 * 1e18;
        uint256 ethRequired = 1 ether;
        uint256 memerAvailable = 100 * 1e18; // Insufficient
        uint256 ethAvailable = 2 ether;

        // Should revert due to insufficient MEMER
        vm.expectRevert(DEXConfigHelper.DEXConfigHelper__InsufficientBalance.selector);
        wrapper.logPreFlightValidation("TestDEX", memerRequired, ethRequired, memerAvailable, ethAvailable);
    }

    function test_logPreFlightValidation_InsufficientEth() public {
        uint256 memerRequired = 100 * 1e18;
        uint256 ethRequired = 2 ether;
        uint256 memerAvailable = 200 * 1e18;
        uint256 ethAvailable = 1 ether; // Insufficient

        // Should revert due to insufficient ETH
        vm.expectRevert(DEXConfigHelper.DEXConfigHelper__InsufficientBalance.selector);
        wrapper.logPreFlightValidation("TestDEX", memerRequired, ethRequired, memerAvailable, ethAvailable);
    }

    function test_logTransfer_ZeroAmount() public view {
        // Should not revert with zero amount
        DEXConfigHelper.logTransfer("MEMER", 0, address(this), address(0x1));
    }

    function test_logTransfer_MemerAmount() public view {
        // Should not revert with MEMER amount
        DEXConfigHelper.logTransfer("MEMER", 100 * 1e18, address(this), address(0x1));
    }

    function test_logTransfer_EthAmount() public view {
        // Should not revert with ETH amount
        DEXConfigHelper.logTransfer("ETH", 1 ether, address(this), address(0x1));
    }

    function test_logBalanceValidation_Sufficient() public view {
        // Should not revert with sufficient balance
        DEXConfigHelper.logBalanceValidation(address(this), "MEMER", 100 * 1e18, 200 * 1e18);
    }

    function test_logBalanceValidation_Insufficient() public view {
        // Should not revert with insufficient balance (just logs)
        DEXConfigHelper.logBalanceValidation(address(this), "MEMER", 200 * 1e18, 100 * 1e18);
    }

    function test_logFinalResults_SinglePool() public pure {
        // Should not revert with single pool
        DEXConfigHelper.logFinalResults(
            "TestDEX",
            address(0x1),
            address(0), // No secondary pool
            100 * 1e18,
            1 ether,
            "Test info"
        );
    }

    function test_logFinalResults_DualPool() public pure {
        // Should not revert with dual pools (Uniswap case)
        DEXConfigHelper.logFinalResults(
            "Uniswap",
            address(0x1),
            address(0x2), // Secondary pool
            100 * 1e18,
            1 ether,
            "sqrtPriceX96: 123456"
        );
    }

    function test_logFinalResults_NoAdditionalInfo() public pure {
        // Should not revert with empty additional info
        DEXConfigHelper.logFinalResults("TestDEX", address(0x1), address(0), 100 * 1e18, 1 ether, "");
    }

    function test_DEFAULT_SLIPPAGE_BPS() public pure {
        // Verify the constant is set correctly
        assertEq(DEXConfigHelper.DEFAULT_SLIPPAGE_BPS, 50);
    }

    // Add fuzzing test with realistic bounds
    function testFuzz_logPreFlightValidation_RealisticValues(
        uint256 memerRequired,
        uint256 ethRequired,
        uint256 memerAvailable,
        uint256 ethAvailable
    ) public {
        // Bound inputs to realistic values
        memerRequired = bound(memerRequired, 1e18, 1_000_000_000 * 1e18); // 1 to 1B tokens
        ethRequired = bound(ethRequired, 0.001 ether, 1000 ether); // 0.001 to 1000 ETH
        memerAvailable = bound(memerAvailable, 0, 2_000_000_000 * 1e18); // 0 to 2B tokens
        ethAvailable = bound(ethAvailable, 0, 2000 ether); // 0 to 2000 ETH

        if (memerAvailable >= memerRequired && ethAvailable >= ethRequired) {
            // Should not revert with sufficient funds
            DEXConfigHelper.logPreFlightValidation("TestDEX", memerRequired, ethRequired, memerAvailable, ethAvailable);
        } else {
            // Should revert with insufficient funds
            vm.expectRevert(DEXConfigHelper.DEXConfigHelper__InsufficientBalance.selector);
            wrapper.logPreFlightValidation("TestDEX", memerRequired, ethRequired, memerAvailable, ethAvailable);
        }
    }
}
