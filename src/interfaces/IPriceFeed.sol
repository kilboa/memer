// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IPriceFeed
 * @notice Interface for price feed oracles
 * @dev Defines the interface for Chainlink price feed integration
 */
interface IPriceFeed {
    /**
     * @notice Gets the latest price from the oracle
     * @return price The latest price
     * @return timestamp The timestamp of the latest price
     */
    function getLatestPrice() external view returns (int256 price, uint256 timestamp);

    /**
     * @notice Gets the price at a specific round
     * @param roundId The round ID to get the price for
     * @return price The price at the specified round
     * @return timestamp The timestamp of the price
     */
    function getPriceAtRound(uint80 roundId) external view returns (int256 price, uint256 timestamp);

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
        returns (uint80 roundId, int256 price, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);

    /**
     * @notice Gets the decimals of the price feed
     * @return The number of decimals
     */
    function decimals() external view returns (uint8);

    /**
     * @notice Gets the description of the price feed
     * @return The description string
     */
    function description() external view returns (string memory);

    /**
     * @notice Converts an amount from one token to another using the price feed
     * @param amountIn The amount to convert
     * @param decimalsIn The number of decimals of the input token
     * @param decimalsOut The number of decimals of the output token
     * @return The converted amount
     */
    function convert(uint256 amountIn, uint8 decimalsIn, uint8 decimalsOut) external view returns (uint256);
}
