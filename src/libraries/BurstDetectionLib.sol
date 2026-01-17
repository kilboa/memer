// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerUSDTierManager} from "../interfaces/IMemerUSDTierManager.sol";

/**
 * @title BurstDetectionLib
 * @dev Library for burst transaction detection and monitoring
 */
library BurstDetectionLib {
    /* Constants */
    uint256 private constant BURST_WINDOW = 30; // seconds
    uint256 private constant MAX_BURST_DURATION = 600; // 10 minutes
    uint8 private constant MAX_STORED_BURSTS = 10;

    /* Events */
    event BurstTransactionDetected(
        address indexed wallet, uint256 timestamp, uint256 amountUSD, uint256 transactionCount
    );
    event HighFrequencyAlert(
        address indexed wallet, uint256 transactionCount, uint256 timeSpan, uint256 totalVolumeUSD
    );
    event BurstCompleted(
        address indexed wallet, uint256 startTime, uint256 endTime, uint256 transactionCount, uint256 totalVolumeUSD
    );

    /**
     * @notice Update burst tracking for a wallet transaction
     * @param tracking Storage reference to wallet's burst tracking
     * @param amountUSD USD amount of the transaction
     * @param wallet Address of the wallet for events
     */
    function updateBurstTracking(
        IMemerUSDTierManager.WalletBurstTracking storage tracking,
        uint256 amountUSD,
        address wallet
    ) external {
        uint256 currentTime = block.timestamp;

        // Check if this transaction is within 30 seconds of previous
        if (tracking.lastTransactionTime > 0 && (currentTime - tracking.lastTransactionTime) <= BURST_WINDOW) {
            if (!tracking.inActiveBurst) {
                // FIX: Only start burst if lastTransactionTime is recent (not from old completed burst)
                // Start new burst with just the current transaction
                tracking.activeBurst.transactionTimes = new uint256[](1);
                tracking.activeBurst.transactionAmounts = new uint256[](1);
                tracking.activeBurst.transactionTimes[0] = currentTime;
                tracking.activeBurst.transactionAmounts[0] = amountUSD;
                tracking.activeBurst.startTime = currentTime;
                tracking.activeBurst.totalVolumeUSD = amountUSD;
                tracking.activeBurst.isComplete = false;
                tracking.inActiveBurst = true;

                emit BurstTransactionDetected(wallet, currentTime, amountUSD, 1);
            } else {
                // Add to existing burst
                uint256 currentLength = tracking.activeBurst.transactionTimes.length;

                // Check if burst has exceeded maximum duration
                if (currentTime - tracking.activeBurst.startTime > MAX_BURST_DURATION) {
                    // Complete the current burst due to max duration
                    completeBurst(tracking, wallet, tracking.lastTransactionTime);

                    // Start new burst with current transaction
                    tracking.activeBurst.transactionTimes = new uint256[](1);
                    tracking.activeBurst.transactionAmounts = new uint256[](1);
                    tracking.activeBurst.transactionTimes[0] = currentTime;
                    tracking.activeBurst.transactionAmounts[0] = amountUSD;
                    tracking.activeBurst.startTime = currentTime;
                    tracking.activeBurst.totalVolumeUSD = amountUSD;
                    tracking.activeBurst.isComplete = false;
                    tracking.inActiveBurst = true;

                    emit BurstTransactionDetected(wallet, currentTime, amountUSD, 1);
                } else {
                    // Extend existing burst
                    uint256[] memory newTimes = new uint256[](currentLength + 1);
                    uint256[] memory newAmounts = new uint256[](currentLength + 1);

                    for (uint256 i = 0; i < currentLength; i++) {
                        newTimes[i] = tracking.activeBurst.transactionTimes[i];
                        newAmounts[i] = tracking.activeBurst.transactionAmounts[i];
                    }

                    newTimes[currentLength] = currentTime;
                    newAmounts[currentLength] = amountUSD;

                    tracking.activeBurst.transactionTimes = newTimes;
                    tracking.activeBurst.transactionAmounts = newAmounts;
                    // SECURITY FIX: Use safe addition to prevent overflow
                    uint256 newTotal = tracking.activeBurst.totalVolumeUSD + amountUSD;
                    // Check for overflow - if it would overflow, cap at max value
                    if (newTotal < tracking.activeBurst.totalVolumeUSD) {
                        tracking.activeBurst.totalVolumeUSD = type(uint256).max;
                    } else {
                        tracking.activeBurst.totalVolumeUSD = newTotal;
                    }

                    emit BurstTransactionDetected(wallet, currentTime, amountUSD, currentLength + 1);

                    // Check for high frequency alert (5+ transactions)
                    if (currentLength + 1 >= 5) {
                        uint256 timeSpan = currentTime - tracking.activeBurst.startTime;
                        emit HighFrequencyAlert(
                            wallet, currentLength + 1, timeSpan, tracking.activeBurst.totalVolumeUSD
                        );
                    }
                }
            }
        } else {
            // Gap > 30 seconds - complete any active burst
            if (tracking.inActiveBurst) {
                completeBurst(tracking, wallet, tracking.lastTransactionTime);
            }
        }

        // Update last transaction time AFTER processing burst logic
        tracking.lastTransactionTime = currentTime;
    }

    /**
     * @notice Complete an active burst and store it in history
     * @param tracking Storage reference to wallet's burst tracking
     * @param wallet Address of the wallet for events
     * @param endTime End time of the burst
     */
    function completeBurst(IMemerUSDTierManager.WalletBurstTracking storage tracking, address wallet, uint256 endTime)
        public
    {
        tracking.activeBurst.endTime = endTime;
        tracking.activeBurst.isComplete = true;

        // Store in circular buffer (last 10 bursts)
        tracking.completedBursts[tracking.completedBurstIndex] = tracking.activeBurst;
        tracking.completedBurstIndex = (tracking.completedBurstIndex + 1) % MAX_STORED_BURSTS;

        emit BurstCompleted(
            wallet,
            tracking.activeBurst.startTime,
            tracking.activeBurst.endTime,
            tracking.activeBurst.transactionTimes.length,
            tracking.activeBurst.totalVolumeUSD
        );

        // Reset active burst
        delete tracking.activeBurst;
        tracking.inActiveBurst = false;
    }

    /**
     * @notice Get burst statistics for a wallet
     * @param tracking Storage reference to wallet's burst tracking
     * @return statistics Aggregated burst statistics
     */
    function getBurstStatistics(IMemerUSDTierManager.WalletBurstTracking storage tracking)
        external
        view
        returns (IMemerUSDTierManager.BurstStatistics memory statistics)
    {
        uint256 totalBursts = 0;
        uint256 totalTransactions = 0;
        uint256 totalVolume = 0;
        uint256 lastBurstTime = 0;

        // Count completed bursts and aggregate data
        for (uint256 i = 0; i < MAX_STORED_BURSTS; i++) {
            if (tracking.completedBursts[i].isComplete) {
                totalBursts++;
                totalTransactions += tracking.completedBursts[i].transactionTimes.length;
                totalVolume += tracking.completedBursts[i].totalVolumeUSD;
                if (tracking.completedBursts[i].endTime > lastBurstTime) {
                    lastBurstTime = tracking.completedBursts[i].endTime;
                }
            }
        }

        uint256 averageLength = totalBursts > 0 ? totalTransactions / totalBursts : 0;

        return IMemerUSDTierManager.BurstStatistics({
            totalBursts: totalBursts,
            totalTransactions: totalTransactions,
            totalVolumeUSD: totalVolume,
            averageBurstLength: averageLength,
            lastBurstTime: lastBurstTime
        });
    }

    /**
     * @notice Reset burst tracking for a wallet for testing purposes only
     * @param tracking Storage reference to wallet's burst tracking
     */
    function resetBurstTrackingForTesting(IMemerUSDTierManager.WalletBurstTracking storage tracking) external {
        // Reset active burst
        delete tracking.activeBurst;
        tracking.inActiveBurst = false;

        // Reset last transaction time
        tracking.lastTransactionTime = 0;

        // Clear completed bursts history
        for (uint256 i = 0; i < MAX_STORED_BURSTS; i++) {
            delete tracking.completedBursts[i];
        }
        tracking.completedBurstIndex = 0;
    }
}
