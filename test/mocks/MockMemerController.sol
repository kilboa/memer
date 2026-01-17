// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerController} from "../../src/interfaces/IMemerController.sol";

/**
 * @title MockMemerController
 * @notice A simplified mock implementation of IMemerController for testing
 */
contract MockMemerController is IMemerController {
    address private featuresAddress;
    bool private tradingEnabled = true;
    uint256 private charityFeePercentage = 0; // Default to 0% fee

    constructor(address _featuresAddress) {
        featuresAddress = _featuresAddress;
    }

    /**
     * @dev Set whether trading is enabled
     * @param _enabled Whether trading is enabled
     */
    function setTradingEnabled(bool _enabled) external {
        tradingEnabled = _enabled;
    }

    /**
     * @dev Set the charity fee percentage (in basis points, e.g. 500 = 5%)
     * @param _feePercentage The charity fee percentage
     */
    function setCharityFeePercentage(uint256 _feePercentage) external {
        charityFeePercentage = _feePercentage;
    }

    /**
     * @dev Validates a transfer and calculates any applicable charity fee
     * @param amount Number of tokens to transfer
     * @return charityFee Amount of tokens to be sent to charity
     */
    function validateTransfer(
        address,
        /* from */
        address,
        /* to */
        uint256 amount
    )
        external
        view
        override
        returns (uint256 charityFee)
    {
        // Basic validation
        if (!tradingEnabled) {
            revert MemerController__TradingNotEnabled();
        }

        // Calculate charity fee
        charityFee = (amount * charityFeePercentage) / 10000;

        return charityFee;
    }

    /**
     * @dev Returns the features contract address
     * @return address The MemerFeatures contract address
     */
    function getMemerFeatures() external view override returns (address) {
        return featuresAddress;
    }
}
