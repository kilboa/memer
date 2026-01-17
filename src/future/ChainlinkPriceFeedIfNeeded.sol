// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IPriceFeed} from "./../interfaces/IPriceFeed.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AggregatorV3Interface} from "./../interfaces/AggregatorV3Interface.sol";

/**
 * @title ChainlinkPriceFeed
 * @notice Implementation of price feed using Chainlink oracles
 * @dev Provides price data and conversion functions between tokens
 */
contract ChainlinkPriceFeed is IPriceFeed, Ownable {
    /* === Error Codes === */
    error ChainlinkPriceFeed__InvalidPriceFeed();
    error ChainlinkPriceFeed__StalePrice();
    error ChainlinkPriceFeed__NegativePrice();
    error ChainlinkPriceFeed__InvalidDecimals();
    error ChainlinkPriceFeed__InvalidAmount();

    /* === Constants === */
    uint256 private constant PRICE_STALENESS_THRESHOLD = 1 days;

    /* === State Variables === */
    AggregatorV3Interface private immutable s_priceFeed;
    uint8 private immutable s_decimals;
    string private s_description;

    /* === Events === */
    event PriceUpdated(int256 price, uint256 timestamp);
    event ConversionPerformed(uint256 amountIn, uint256 amountOut, uint8 decimalsIn, uint8 decimalsOut);

    /* === Constructor === */
    /**
     * @notice Initializes the price feed with a Chainlink aggregator
     * @param priceFeed Address of the Chainlink price feed
     * @param initialOwner Address of the initial owner
     */
    constructor(address priceFeed, address initialOwner) Ownable(initialOwner) {
        if (priceFeed == address(0)) {
            revert ChainlinkPriceFeed__InvalidPriceFeed();
        }

        s_priceFeed = AggregatorV3Interface(priceFeed);
        s_decimals = AggregatorV3Interface(priceFeed).decimals();
        s_description = AggregatorV3Interface(priceFeed).description();
    }

    /* === External Functions === */
    /**
     * @notice Gets the latest price from the oracle
     * @return price The latest price
     * @return timestamp The timestamp of the latest price
     */
    function getLatestPrice() external view override returns (int256 price, uint256 timestamp) {
        (uint80 roundId, int256 answer,, uint256 updatedAt, uint80 answeredInRound) = s_priceFeed.latestRoundData();

        // Validate the price data
        _validatePriceData(roundId, answer, updatedAt, answeredInRound);

        return (answer, updatedAt);
    }

    /**
     * @notice Gets the price at a specific round
     * @param roundId The round ID to get the price for
     * @return price The price at the specified round
     * @return timestamp The timestamp of the price
     */
    function getPriceAtRound(uint80 roundId) external view override returns (int256 price, uint256 timestamp) {
        (uint80 fetchedRoundId, int256 answer,, uint256 updatedAt, uint80 answeredInRound) =
            s_priceFeed.getRoundData(roundId);

        // Validate the price data
        _validatePriceData(fetchedRoundId, answer, updatedAt, answeredInRound);

        return (answer, updatedAt);
    }

    /**
     * @notice Gets the latest round data
     * @return roundId The round ID
     * @return price The price
     * @return startedAt The timestamp when the round started
     * @return updatedAt The timestamp when the round was updated
     * @return answeredInRound The round in which the answer was computed
     */
    function getLatestRoundData()
        external
        view
        override
        returns (uint80 roundId, int256 price, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        (roundId, price, startedAt, updatedAt, answeredInRound) = s_priceFeed.latestRoundData();

        // Validate the price data
        _validatePriceData(roundId, price, updatedAt, answeredInRound);

        return (roundId, price, startedAt, updatedAt, answeredInRound);
    }

    /**
     * @notice Gets the decimals of the price feed
     * @return The number of decimals
     */
    function decimals() external view override returns (uint8) {
        return s_decimals;
    }

    /**
     * @notice Gets the description of the price feed
     * @return The description string
     */
    function description() external view override returns (string memory) {
        return s_description;
    }

    /**
     * @notice Converts an amount from one token to another using the price feed (view version)
     * @param amountIn The amount to convert
     * @param decimalsIn The number of decimals of the input token
     * @param decimalsOut The number of decimals of the output token
     * @return The converted amount
     */
    function convert(uint256 amountIn, uint8 decimalsIn, uint8 decimalsOut) external view override returns (uint256) {
        return _calculateConversion(amountIn, decimalsIn, decimalsOut);
    }

    /**
     * @notice Converts an amount from one token to another using the price feed and emits an event
     * @param amountIn The amount to convert
     * @param decimalsIn The number of decimals of the input token
     * @param decimalsOut The number of decimals of the output token
     * @return The converted amount
     */
    function convertAndTrack(uint256 amountIn, uint8 decimalsIn, uint8 decimalsOut) external returns (uint256) {
        uint256 amountOut = _calculateConversion(amountIn, decimalsIn, decimalsOut);

        // Emit event for tracking
        emit ConversionPerformed(amountIn, amountOut, decimalsIn, decimalsOut);

        return amountOut;
    }

    /**
     * @dev Internal function to calculate conversion
     * @param amountIn The amount to convert
     * @param decimalsIn The number of decimals of the input token
     * @param decimalsOut The number of decimals of the output token
     * @return The converted amount
     */
    function _calculateConversion(uint256 amountIn, uint8 decimalsIn, uint8 decimalsOut)
        internal
        view
        returns (uint256)
    {
        if (amountIn == 0) {
            revert ChainlinkPriceFeed__InvalidAmount();
        }

        // Get the latest price
        (int256 price,) = this.getLatestPrice();

        // Convert the price to a positive value
        if (price <= 0) {
            revert ChainlinkPriceFeed__NegativePrice();
        }
        uint256 priceUint = uint256(price);

        // Adjust for decimal differences
        uint256 amountOut;

        if (decimalsIn > decimalsOut) {
            // Scale down the input amount
            uint256 decimalDiff = decimalsIn - decimalsOut;
            amountOut = (amountIn * priceUint) / (10 ** (decimalDiff + s_decimals));
        } else if (decimalsIn < decimalsOut) {
            // Scale up the input amount
            uint256 decimalDiff = decimalsOut - decimalsIn;
            amountOut = (amountIn * priceUint * (10 ** decimalDiff)) / (10 ** s_decimals);
        } else {
            // Same decimal places
            amountOut = (amountIn * priceUint) / (10 ** s_decimals);
        }

        return amountOut;
    }

    /* === Internal Functions === */
    /**
     * @dev Validates price data from Chainlink
     * @param roundId The round ID
     * @param price The price
     * @param updatedAt The timestamp when the price was updated
     * @param answeredInRound The round in which the answer was computed
     */
    function _validatePriceData(uint80 roundId, int256 price, uint256 updatedAt, uint80 answeredInRound) internal view {
        // Check for stale data
        if (block.timestamp - updatedAt > PRICE_STALENESS_THRESHOLD) {
            revert ChainlinkPriceFeed__StalePrice();
        }

        // Check for round consistency
        if (answeredInRound < roundId) {
            revert ChainlinkPriceFeed__StalePrice();
        }

        // Check for negative price
        if (price <= 0) {
            revert ChainlinkPriceFeed__NegativePrice();
        }
    }
}
