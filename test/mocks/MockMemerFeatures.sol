// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerFeatures} from "../../src/interfaces/IMemerFeatures.sol";
import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";

/**
 * @title MockMemerFeatures
 * @notice A simplified mock implementation of IMemerFeatures for testing
 */
contract MockMemerFeatures is IMemerFeatures {
    bool private charityEnabled = true;
    bool private tradingEnabled = true;
    uint256 private charityFeePercentage = 0; // Default to 0% fee
    address private charityVault;
    bool private charityVaultPaused = false;

    mapping(address => bool) private _whitelist;
    mapping(address => bool) private _largeTraderWhitelist;
    mapping(address => uint256) private _lastTransferTime;
    mapping(address => uint8) private _userTiers;
    mapping(uint8 => TransferTier) private _tiers;

    TransferLimits private _transferLimits;

    constructor() {
        // Initialize transfer limits
        _transferLimits = TransferLimits({
            maxTransferAmount: 100_000 * 1e18,
            maxWalletAmount: 1_000_000 * 1e18,
            maxTransferAmountInitial: 100_000 * 1e18,
            maxTransferAmountFinal: 1_000_000 * 1e18,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        // Initialize tiers
        _tiers[0] = TransferTier({
            maxTransferAmount: 100_000 * 1e18,
            maxDailyAmount: 500_000 * 1e18,
            maxWalletBalance: 1_000_000 * 1e18,
            cooldownPeriod: 1 hours,
            isWhitelisted: false
        });

        _tiers[1] = TransferTier({
            maxTransferAmount: 500_000 * 1e18,
            maxDailyAmount: 2_500_000 * 1e18,
            maxWalletBalance: 5_000_000 * 1e18,
            cooldownPeriod: 30 minutes,
            isWhitelisted: false
        });

        _tiers[2] = TransferTier({
            maxTransferAmount: 2_500_000 * 1e18,
            maxDailyAmount: 10_000_000 * 1e18,
            maxWalletBalance: _transferLimits.maxWalletAmount,
            cooldownPeriod: 0,
            isWhitelisted: true
        });
    }

    // Setters for testing
    function setCharityEnabled(bool _enabled) external {
        charityEnabled = _enabled;
    }

    function setTradingEnabled(bool _enabled) external {
        tradingEnabled = _enabled;
    }

    function setCharityFeePercentage(uint256 _feePercentage) external {
        charityFeePercentage = _feePercentage;
    }

    function setCharityVault(address _charityVault) external {
        charityVault = _charityVault;
    }

    function setCharityVaultPaused(bool _paused) external {
        charityVaultPaused = _paused;
    }

    function setWhitelist(address _account, bool _isWhitelisted) external {
        _whitelist[_account] = _isWhitelisted;
    }

    function setLargeTraderWhitelist(address _account, bool _isWhitelisted) external {
        _largeTraderWhitelist[_account] = _isWhitelisted;
    }

    function setUserTier(address _wallet, uint8 _tier) external {
        _userTiers[_wallet] = _tier;
    }

    // IMemerFeatures implementation
    function transferLimits() external view override returns (TransferLimits memory) {
        return _transferLimits;
    }

    function isCharitySystemActive() external view override returns (bool) {
        return charityEnabled && charityVault != address(0) && !charityVaultPaused;
    }

    function calculateCharityFee(uint256 amount) external view override returns (uint256) {
        if (!charityEnabled || charityVault == address(0) || charityVaultPaused) {
            return 0;
        }
        return (amount * charityFeePercentage) / 10000;
    }

    function isTradingEnabled() external view override returns (bool) {
        return tradingEnabled;
    }

    function whitelist(address account) external view override returns (bool) {
        return _whitelist[account];
    }

    function largeTraderWhitelist(address account) external view override returns (bool) {
        return _largeTraderWhitelist[account];
    }

    function lastTransferTime(address account) external view override returns (uint256) {
        return _lastTransferTime[account];
    }

    function getTierDetails(uint8 tier) external view returns (IMemerUSDTierManager.USDTierConfig memory) {
        // Convert old TransferTier to new USDTierConfig for testing
        TransferTier memory oldTier = _tiers[tier];
        return IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: oldTier.maxTransferAmount / 1e18, // Convert to USD (simplified)
            maxDailyUSD: oldTier.maxDailyAmount / 1e18, // Convert to USD (simplified)
            cooldownPeriod: oldTier.cooldownPeriod,
            graduationScore: 100 * (tier + 1) // Simple graduation score
        });
    }

    function getWalletActivity(address wallet) external view returns (WalletActivity memory) {
        // Return a default WalletActivity for testing
        return WalletActivity({
            dailyTransferAmount: 0, lastTransferTimestamp: 0, currentTier: _userTiers[wallet], lastTierEvaluationTime: 0
        });
    }

    function evaluateWalletTier(address wallet) external override {
        // No-op for testing
    }

    function wouldExceedDailyLimit(
        address,
        /* wallet */
        uint256 /* amount */
    )
        external
        pure
        returns (bool)
    {
        // For testing, always return false
        return false;
    }

    function validateTransfer(address from, address to, uint256 amount) external override {
        // No-op for testing
    }

    function validateAndUpdateTransferLimits(
        address wallet,
        int256 /* positionChange */
    )
        external
    {
        // Update last transfer time
        _lastTransferTime[wallet] = block.timestamp;
    }

    /* Cooldown Functions */
    function validateCooldown(address wallet) external view returns (bool) {
        uint8 tier = _userTiers[wallet];
        TransferTier memory tierDetails = _tiers[tier];

        if (tierDetails.cooldownPeriod == 0) return true;

        uint256 lastTx = _lastTransferTime[wallet];
        if (lastTx == 0) return true;

        return block.timestamp >= lastTx + tierDetails.cooldownPeriod;
    }

    function updateLastTransactionTime(address wallet) external {
        _lastTransferTime[wallet] = block.timestamp;
    }

    function getCooldownRemaining(address wallet) external view returns (uint256) {
        uint8 tier = _userTiers[wallet];
        TransferTier memory tierDetails = _tiers[tier];

        if (tierDetails.cooldownPeriod == 0) return 0;

        uint256 lastTx = _lastTransferTime[wallet];
        if (lastTx == 0) return 0;

        uint256 elapsed = block.timestamp - lastTx;
        return elapsed >= tierDetails.cooldownPeriod ? 0 : tierDetails.cooldownPeriod - elapsed;
    }

    /* USD Conversion Functions */
    function convertMEMERToUSD(uint256 memerAmount) external pure returns (uint256) {
        // For testing, use a simple 1:1 conversion (1 MEMER = 1 USD)
        return memerAmount / 1e18; // Convert from wei to USD
    }

    function convertUSDToMEMER(uint256 usdAmount) external pure returns (uint256) {
        return usdAmount * 1000; // Mock conversion: 1 USD = 1000 MEMER
    }

    function getUSDTierManager() external pure override returns (address) {
        return address(0); // Mock implementation - return zero address
    }
}
