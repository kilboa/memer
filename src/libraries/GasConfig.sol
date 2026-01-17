// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title GasConfig
 * @notice Provides configurable gas limits for different contract operations
 */
library GasConfig {
    /* Custom Errors */
    error GasConfig__InvalidOperationType();

    uint256 internal constant LOW_GAS_LIMIT = 30_000; // Low gas limit for simple operations
    uint256 internal constant MEDIUM_GAS_LIMIT = 50_000; // Medium gas limit for standard operations
    uint256 internal constant HIGH_GAS_LIMIT = 100_000; // High gas limit for complex operations

    /**
     * @dev Returns the appropriate gas limit based on the operation type
     * @param operationType The type of operation (1 = low, 2 = medium, 3 = high)
     */
    function getGasLimit(uint8 operationType) internal pure returns (uint256) {
        if (operationType == 1) {
            return LOW_GAS_LIMIT;
        } else if (operationType == 2) {
            return MEDIUM_GAS_LIMIT;
        } else if (operationType == 3) {
            return HIGH_GAS_LIMIT;
        } else {
            revert GasConfig__InvalidOperationType();
        }
    }
}
