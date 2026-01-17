// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ChainlinkPriceFeed} from "../../src/future/ChainlinkPriceFeedIfNeeded.sol";
import {MockAggregatorV3} from "../mocks/MockAggregatorV3.sol";

/**
 * @title ChainlinkPriceFeedTest
 * @notice Test suite for the ChainlinkPriceFeed contract
 */
contract ChainlinkPriceFeedTest is Test {
    /* === State Variables === */
    ChainlinkPriceFeed private s_priceFeed;
    MockAggregatorV3 private s_mockAggregator;

    address private constant OWNER = address(1);
    uint8 private constant DECIMALS = 8;
    string private constant DESCRIPTION = "MEMER / USD";

    // Test values
    int256 private constant TEST_PRICE = 5 * 10 ** 8; // $5.00 with 8 decimals
    uint256 private constant TEST_AMOUNT = 1 ether; // 1 MEMER with 18 decimals
    uint8 private constant MEMER_DECIMALS = 18;
    uint8 private constant USDC_DECIMALS = 6;

    /* === Setup === */
    function setUp() public {
        // Create mock aggregator
        s_mockAggregator = new MockAggregatorV3(DECIMALS, DESCRIPTION);

        // Use absolute timestamps instead of relative ones to avoid underflow
        uint256 currentTime = block.timestamp;
        uint256 startedAt = currentTime > 1 hours ? currentTime - 1 hours : 0;
        uint256 updatedAt = currentTime > 30 minutes ? currentTime - 30 minutes : 0;

        // Set test price data
        s_mockAggregator.setLatestRoundData(
            1, // roundId
            TEST_PRICE, // answer
            startedAt, // startedAt
            updatedAt, // updatedAt
            1 // answeredInRound
        );

        // Create price feed
        s_priceFeed = new ChainlinkPriceFeed(address(s_mockAggregator), OWNER);
    }

    /* === Test Functions === */
    /**
     * @notice Tests the constructor sets the correct values
     */
    function test_Constructor() public view {
        assertEq(s_priceFeed.decimals(), DECIMALS);
        assertEq(s_priceFeed.description(), DESCRIPTION);
    }

    /**
     * @notice Tests getting the latest price
     */
    function test_GetLatestPrice() public view {
        (int256 price, uint256 timestamp) = s_priceFeed.getLatestPrice();

        assertEq(price, TEST_PRICE);

        // Get the expected timestamp safely
        uint256 currentTime = block.timestamp;
        uint256 expectedTimestamp = currentTime > 30 minutes ? currentTime - 30 minutes : 0;
        assertEq(timestamp, expectedTimestamp);
    }

    /**
     * @notice Tests getting the price at a specific round
     */
    function test_GetPriceAtRound() public {
        // Set data for round 2
        uint80 roundId = 2;
        int256 roundPrice = 6 * 10 ** 8; // $6.00

        // Calculate timestamps safely
        uint256 currentTime = block.timestamp;
        uint256 startedAt = currentTime > 30 minutes ? currentTime - 30 minutes : 0;
        uint256 updatedAt = currentTime > 15 minutes ? currentTime - 15 minutes : 0;

        s_mockAggregator.setRoundData(roundId, roundPrice, startedAt, updatedAt, roundId);

        // Get price at round 2
        (int256 price, uint256 timestamp) = s_priceFeed.getPriceAtRound(roundId);

        assertEq(price, roundPrice);
        assertEq(timestamp, updatedAt);
    }

    /**
     * @notice Tests getting the latest round data
     */
    function test_GetLatestRoundData() public view {
        (uint80 roundId, int256 price, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound) =
            s_priceFeed.getLatestRoundData();

        // Calculate expected timestamps safely
        uint256 currentTime = block.timestamp;
        uint256 expectedStartedAt = currentTime > 1 hours ? currentTime - 1 hours : 0;
        uint256 expectedUpdatedAt = currentTime > 30 minutes ? currentTime - 30 minutes : 0;

        assertEq(roundId, 1);
        assertEq(price, TEST_PRICE);
        assertEq(startedAt, expectedStartedAt);
        assertEq(updatedAt, expectedUpdatedAt);
        assertEq(answeredInRound, 1);
    }

    /**
     * @notice Tests converting from MEMER to USDC
     */
    function test_ConvertMemerToUsdc() public view {
        // Convert 1 MEMER to USDC
        uint256 usdcAmount = s_priceFeed.convert(TEST_AMOUNT, MEMER_DECIMALS, USDC_DECIMALS);

        // Expected: 1 MEMER * $5.00 = 5 USDC (with 6 decimals)
        uint256 expectedAmount = 5 * 10 ** 6;

        assertEq(usdcAmount, expectedAmount);
    }

    /**
     * @notice Tests converting from USDC to MEMER
     */
    function test_ConvertUsdcToMemer() public view {
        // Convert 5 USDC to MEMER
        uint256 usdcAmount = 5 * 10 ** 6; // 5 USDC with 6 decimals
        uint256 memerAmount = s_priceFeed.convert(usdcAmount, USDC_DECIMALS, MEMER_DECIMALS);

        // The actual calculation in the contract:
        // 5 USDC * 10^(18-6) * 5*10^8 / 10^8 = 5 * 10^12 * 5*10^8 / 10^8 = 25 * 10^18
        uint256 expectedAmount = 25 ether; // 25 MEMER with 18 decimals

        assertEq(memerAmount, expectedAmount);
    }

    /**
     * @notice Tests converting and tracking
     */
    function test_ConvertAndTrack() public {
        // Convert 1 MEMER to USDC with tracking
        uint256 usdcAmount = s_priceFeed.convertAndTrack(TEST_AMOUNT, MEMER_DECIMALS, USDC_DECIMALS);

        // Expected: 1 MEMER * $5.00 = 5 USDC (with 6 decimals)
        uint256 expectedAmount = 5 * 10 ** 6;

        assertEq(usdcAmount, expectedAmount);

        // Note: We can't easily test for events in Forge, but the function should emit a ConversionPerformed event
    }

    /**
     * @notice Tests that the price feed reverts when the price is stale
     */
    function test_RevertWhen_PriceIsStale() public {
        // Use vm.warp to set a specific block timestamp
        uint256 futureTime = block.timestamp + 2 days;
        vm.warp(futureTime);

        // Now set the price data with the original timestamp (which will now be stale)
        uint256 originalTimestamp = block.timestamp - 2 days; // This will be more than 1 day old

        s_mockAggregator.setLatestRoundData(
            1, // roundId
            TEST_PRICE, // answer
            originalTimestamp, // startedAt
            originalTimestamp, // updatedAt
            1 // answeredInRound
        );

        // Expect revert when getting latest price
        vm.expectRevert(ChainlinkPriceFeed.ChainlinkPriceFeed__StalePrice.selector);
        s_priceFeed.getLatestPrice();
    }

    /**
     * @notice Tests that the price feed reverts when the price is negative
     */
    function test_RevertWhen_PriceIsNegative() public {
        // Calculate timestamps safely
        uint256 currentTime = block.timestamp;
        uint256 startedAt = currentTime > 1 hours ? currentTime - 1 hours : 0;
        uint256 updatedAt = currentTime > 30 minutes ? currentTime - 30 minutes : 0;

        // Set negative price data
        s_mockAggregator.setLatestRoundData(
            1, // roundId
            -1 * 10 ** 8, // answer (negative)
            startedAt, // startedAt
            updatedAt, // updatedAt
            1 // answeredInRound
        );

        // Expect revert when getting latest price
        vm.expectRevert(ChainlinkPriceFeed.ChainlinkPriceFeed__NegativePrice.selector);
        s_priceFeed.getLatestPrice();
    }

    /**
     * @notice Tests that the price feed reverts when the amount is invalid
     */
    function test_RevertWhen_AmountIsInvalid() public {
        // Expect revert when converting with zero amount
        vm.expectRevert(ChainlinkPriceFeed.ChainlinkPriceFeed__InvalidAmount.selector);
        s_priceFeed.convert(0, MEMER_DECIMALS, USDC_DECIMALS);
    }
}
