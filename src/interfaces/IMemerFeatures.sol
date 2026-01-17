// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

// import {IMemerUSDTierManager} from "./IMemerUSDTierManager.sol";

/**
 * @title IMemerFeatures
 * @notice Interface for the MemerFeatures contract
 * @dev Defines the core interaction points for Memer token features
 */
interface IMemerFeatures {
    /* Structs */
    struct TransferLimits {
        uint256 maxTransferAmount;
        uint256 maxWalletAmount;
        uint256 maxTransferAmountInitial;
        uint256 maxTransferAmountFinal;
        uint256 transferAmountGrowthInterval;
        uint256 lastTransferAmountGrowthTime;
    }

    struct TransferTier {
        uint256 maxTransferAmount;
        uint256 maxDailyAmount;
        uint256 maxWalletBalance;
        uint256 cooldownPeriod;
        bool isWhitelisted;
    }
    // uint256 requiredStake;

    struct WalletActivity {
        uint256 dailyTransferAmount;
        uint256 lastTransferTimestamp;
        uint8 currentTier;
        uint256 lastTierEvaluationTime;
    }

    /* View Functions */
    function transferLimits() external view returns (TransferLimits memory);
    function isCharitySystemActive() external view returns (bool);
    function calculateCharityFee(uint256 amount) external view returns (uint256);
    function isTradingEnabled() external view returns (bool);
    function whitelist(address account) external view returns (bool);
    function largeTraderWhitelist(address account) external view returns (bool);
    function lastTransferTime(address account) external view returns (uint256);
    /* State Modification Functions */
    function evaluateWalletTier(address wallet) external;
    function validateTransfer(address from, address to, uint256 amount) external;

    /* USD Tier Manager Functions */
    function getUSDTierManager() external view returns (address);
}
