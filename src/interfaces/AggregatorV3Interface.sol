// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title AggregatorV3Interface
 * @notice Interface for Chainlink price feed aggregators
 * @dev Simplified version of Chainlink's AggregatorV3Interface
 */
interface AggregatorV3Interface {
    /**
     * @notice Get the latest round data
     * @return roundId The round ID
     * @return answer The price answer
     * @return startedAt The timestamp when the round started
     * @return updatedAt The timestamp when the round was updated
     * @return answeredInRound The round in which the answer was computed
     */
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);

    /**
     * @notice Get data for a specific round
     * @param _roundId The round ID to get data for
     * @return roundId The round ID
     * @return answer The price answer
     * @return startedAt The timestamp when the round started
     * @return updatedAt The timestamp when the round was updated
     * @return answeredInRound The round in which the answer was computed
     */
    function getRoundData(uint80 _roundId)
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);

    /**
     * @notice Get the number of decimals in the price feed
     * @return The number of decimals
     */
    function decimals() external view returns (uint8);

    /**
     * @notice Get the description of the price feed
     * @return The description string
     */
    function description() external view returns (string memory);

    /**
     * @notice Get the version of the price feed
     * @return The version number
     */
    function version() external view returns (uint256);
}
