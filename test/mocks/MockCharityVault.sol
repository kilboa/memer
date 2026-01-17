// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerCharityVault} from "../../src/interfaces/IMemerCharityVault.sol";

/**
 * @title MockCharityVault
 * @dev Mock implementation of IMemerCharityVault for testing
 */
contract MockCharityVault is IMemerCharityVault {
    bool private _isCharityPaused;
    mapping(address => bool) private _approvedCharities;

    constructor(bool isPaused) {
        _isCharityPaused = isPaused;
    }

    function isCharityPaused() external view returns (bool) {
        return _isCharityPaused;
    }

    function setPaused(bool isPaused) external {
        _isCharityPaused = isPaused;
    }

    function donateAccumulatedFunds() external {
        // Mock implementation - do nothing
    }

    function isCharityApproved(address charity) external view returns (bool) {
        return _approvedCharities[charity];
    }

    function setCharityApproved(address charity, bool approved) external {
        _approvedCharities[charity] = approved;
    }

    // Additional function for testing, not part of the interface
    function receiveCharityFee(uint256 amount) external {
        // Mock implementation - do nothing
    }
}
