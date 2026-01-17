// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {AggregatorV3Interface} from "../../src/interfaces/AggregatorV3Interface.sol";

/**
 * @title MockAggregatorV3
 * @notice Mock implementation of Chainlink's AggregatorV3Interface for testing
 * @dev Allows setting price data for testing price feed functionality
 */
contract MockAggregatorV3 is AggregatorV3Interface {
    /* === State Variables === */
    uint8 private s_decimals;
    string private s_description;
    uint256 private s_version;

    // Latest round data
    uint80 private s_roundId;
    int256 private s_answer;
    uint256 private s_startedAt;
    uint256 private s_updatedAt;
    uint80 private s_answeredInRound;

    // Historical data
    mapping(uint80 => RoundData) private s_roundData;

    struct RoundData {
        int256 answer;
        uint256 startedAt;
        uint256 updatedAt;
        uint80 answeredInRound;
    }

    /* === Constructor === */
    /**
     * @notice Initializes the mock with default values
     * @param decimals_ Number of decimals for the price feed
     * @param description_ Description of the price feed
     */
    constructor(uint8 decimals_, string memory description_) {
        s_decimals = decimals_;
        s_description = description_;
        s_version = 1;

        // Initialize with a default price
        s_roundId = 1;
        s_answer = 1e8; // $1.00 with 8 decimals
        s_startedAt = block.timestamp;
        s_updatedAt = block.timestamp;
        s_answeredInRound = 1;

        // Store the initial round data
        s_roundData[s_roundId] = RoundData({
            answer: s_answer, startedAt: s_startedAt, updatedAt: s_updatedAt, answeredInRound: s_answeredInRound
        });
    }

    /* === External Functions === */
    /**
     * @notice Sets the latest price data
     * @param roundId The round ID
     * @param answer The price answer
     * @param startedAt The timestamp when the round started
     * @param updatedAt The timestamp when the round was updated
     * @param answeredInRound The round in which the answer was computed
     */
    function setLatestRoundData(
        uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) external {
        s_roundId = roundId;
        s_answer = answer;
        s_startedAt = startedAt;
        s_updatedAt = updatedAt;
        s_answeredInRound = answeredInRound;

        // Store the round data
        s_roundData[roundId] =
            RoundData({answer: answer, startedAt: startedAt, updatedAt: updatedAt, answeredInRound: answeredInRound});
    }

    /**
     * @notice Sets data for a specific round
     * @param roundId The round ID to set data for
     * @param answer The price answer
     * @param startedAt The timestamp when the round started
     * @param updatedAt The timestamp when the round was updated
     * @param answeredInRound The round in which the answer was computed
     */
    function setRoundData(uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
        external
    {
        s_roundData[roundId] =
            RoundData({answer: answer, startedAt: startedAt, updatedAt: updatedAt, answeredInRound: answeredInRound});
    }

    /**
     * @notice Sets the decimals for the price feed
     * @param decimals_ The number of decimals
     */
    function setDecimals(uint8 decimals_) external {
        s_decimals = decimals_;
    }

    /**
     * @notice Sets the description for the price feed
     * @param description_ The description string
     */
    function setDescription(string memory description_) external {
        s_description = description_;
    }

    /**
     * @notice Sets the version for the price feed
     * @param version_ The version number
     */
    function setVersion(uint256 version_) external {
        s_version = version_;
    }

    /* === View Functions === */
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
        override
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        return (s_roundId, s_answer, s_startedAt, s_updatedAt, s_answeredInRound);
    }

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
        override
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        RoundData memory data = s_roundData[_roundId];
        return (_roundId, data.answer, data.startedAt, data.updatedAt, data.answeredInRound);
    }

    /**
     * @notice Get the number of decimals in the price feed
     * @return The number of decimals
     */
    function decimals() external view override returns (uint8) {
        return s_decimals;
    }

    /**
     * @notice Get the description of the price feed
     * @return The description string
     */
    function description() external view override returns (string memory) {
        return s_description;
    }

    /**
     * @notice Get the version of the price feed
     * @return The version number
     */
    function version() external view override returns (uint256) {
        return s_version;
    }
}
