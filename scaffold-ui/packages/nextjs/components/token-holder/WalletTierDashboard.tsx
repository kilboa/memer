"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useWalletTierInfo } from "~~/hooks/memer/useWalletTierInfo";

export const WalletTierDashboard: React.FC = () => {
    const { address } = useAccount();
    const { data: tierData, isLoading, error } = useWalletTierInfo();

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view comprehensive tier dashboard"
                feature="Wallet Tier Dashboard"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading comprehensive tier data..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Dashboard Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load tier dashboard. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    if (!tierData) {
        return (
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>Wallet Tier Dashboard</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>No tier data available</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatCooldown = (seconds: number) => {
        if (seconds === 0) return "Ready to trade";
        if (seconds < 60) return `${seconds}s`;
        if (seconds < 3600) return `${Math.floor(seconds / 60)}m ${seconds % 60}s`;
        return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}m`;
    };

    const formatTimeInTier = (seconds: number) => {
        if (seconds === 0) return "Just joined";

        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));
        const minutes = Math.floor((seconds % 3600) / 60);

        if (days > 0) {
            return `${days}d ${hours}h`;
        }
        if (hours > 0) {
            return `${hours}h ${minutes}m`;
        }
        return `${minutes}m`;
    };



    return (
        <div className="space-y-6">
            {/* Auto-Refresh Information Banner */}
            <div className="p-4 bg-blue-50 border border-blue-200 rounded-lg">
                <div className="flex items-start">
                    <span className="text-2xl mr-3">ℹ️</span>
                    <div className="flex-1">
                        <h4 className="font-semibold text-blue-900 mb-2">Dashboard Auto-Refresh</h4>
                        <div className="text-sm text-blue-800 space-y-1">
                            <p><strong>Your dashboard updates automatically</strong> without requiring page refresh:</p>
                            <ul className="list-disc list-inside ml-2 space-y-1">
                                <li><strong>Every 2 minutes:</strong> Tier status, limits, daily usage, and pricing</li>
                                <li><strong>Every 30 seconds:</strong> Cooldown countdown (for active cooldowns)</li>
                                <li><strong>Every 5 minutes:</strong> Price feed address</li>
                            </ul>
                            <p className="mt-2 text-xs text-blue-700">
                                All data is fetched directly from the blockchain. Days Held updates automatically based on time elapsed—no transaction needed!
                            </p>
                        </div>
                    </div>
                </div>
            </div>

            {/* Trading Status & Limits */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                <MemerCard>
                    <MemerCardHeader>
                        <MemerH3>Trading Status</MemerH3>
                    </MemerCardHeader>
                    <MemerCardBody className="space-y-4">
                        <div className={`p-4 rounded-lg border ${tierData.canTrade
                            ? "bg-green-50 border-green-200"
                            : "bg-red-50 border-red-200"
                            }`}>
                            <div>
                                <div className="font-semibold text-sm text-gray-700 mb-2">
                                    Cooldown Monitoring: Active
                                </div>
                                <div className="text-xs text-gray-600 mb-3">
                                    Cooldown monitoring tracks the frequency at which this wallet can trade for the tier associated with this wallet
                                </div>
                                <div className="font-semibold">
                                    {tierData.canTrade ? "✅ Ready to Trade: 0 min Cooldown remaining" : `⏳ Time to Next Trade: ${formatCooldown(tierData.limitsInfo.cooldownRemaining)} remaining`}
                                </div>
                            </div>
                        </div>

                        <div className="p-3 bg-gray-50 rounded-lg">
                            <div className="text-sm text-memer-gray">Time in Tier</div>
                            <div className="font-semibold text-memer-dark">
                                {formatTimeInTier(tierData.tierInfo.timeInCurrentTier)}
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>

                <MemerCard>
                    <MemerCardHeader>
                        <MemerH3>Trading Limits</MemerH3>
                    </MemerCardHeader>
                    <MemerCardBody className="space-y-4">
                        <div className="space-y-3">
                            <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                                <span className="text-sm font-medium">Max Per Trade</span>
                                <span className="font-bold text-memer-gold">
                                    {tierData.formattedMaxTradeUSD}
                                </span>
                            </div>
                            <div className="p-3 bg-gray-50 rounded-lg">
                                <div className="flex justify-between items-center mb-2">
                                    <span className="text-sm font-medium">Max Daily Total</span>
                                    <span className="font-bold text-memer-gold">
                                        {tierData.formattedMaxDailyUSD}
                                    </span>
                                </div>
                                <div className="text-xs text-gray-600">
                                    Max Daily Total represents the net limit either in increasing or decreasing MEMER on this wallet for the 24 hr period starting with the 1st trade in a current trading window
                                </div>
                            </div>
                            <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                                <span className="text-sm font-medium">Used Today</span>
                                <span className="font-bold text-memer-dark">
                                    {tierData.formattedUsedDailyUSD}
                                </span>
                            </div>
                        </div>

                        {/* Progress Bar */}
                        <div>
                            <div className="flex justify-between text-xs mb-1">
                                <span>Daily Usage</span>
                                <span>{(tierData.dailyUsagePercentage || 0).toFixed(1)}%</span>
                            </div>
                            <div className="w-full bg-gray-200 rounded-full h-2">
                                <div
                                    className={`h-2 rounded-full transition-all duration-500 ${(tierData.dailyUsagePercentage || 0) >= 90
                                        ? "bg-red-500"
                                        : (tierData.dailyUsagePercentage || 0) >= 70
                                            ? "bg-yellow-500"
                                            : "bg-green-500"
                                        }`}
                                    style={{ width: `${Math.min(tierData.dailyUsagePercentage || 0, 100)}%` }}
                                ></div>
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>
            </div>

            {/* Graduation Progress & Pricing */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                <MemerCard>
                    <MemerCardHeader>
                        <MemerH3>Tier Graduation Progress</MemerH3>
                    </MemerCardHeader>
                    <MemerCardBody className="space-y-4">
                        <div className="text-center p-4 bg-gradient-to-r from-purple-50 to-blue-50 rounded-lg">
                            <div className="text-sm text-memer-gray mb-2">Graduation Score</div>
                            <div className="text-2xl font-bold text-memer-dark mb-2">
                                {tierData.progressInfo.currentScore} / {tierData.progressInfo.nextTierThreshold}
                            </div>
                            <div className="text-xs text-gray-600 mb-3">
                                Points accumulated / Points needed to graduate to the next tier
                            </div>
                            <div className="text-xs text-gray-500 bg-white/50 p-2 rounded">
                                Formula: (Time Held × Balance USD) ÷ (1 day × 1e18). Uses fractional time for partial day credit.
                            </div>
                        </div>

                        <div className="grid grid-cols-2 gap-4">
                            <div className="p-3 bg-gray-50 rounded-lg">
                                <div className="text-sm text-memer-gray mb-1">Days Held</div>
                                <div className="font-semibold text-memer-dark mb-2">
                                    {tierData.progressInfo.daysHeld}
                                </div>
                                <div className="text-xs text-gray-600">
                                    Shows complete 24-hour periods only. Fractional days count toward your score but display rounds down.
                                </div>
                            </div>
                            <div className="p-3 bg-gray-50 rounded-lg">
                                <div className="text-sm text-memer-gray mb-1">Latest Increase</div>
                                <div className="font-semibold text-memer-dark mb-2">
                                    +{tierData.progressInfo.dailyScoreIncrease}
                                </div>
                                <div className="text-xs text-gray-600">
                                    Potential daily increase if current balance held for 24 hours. Formula: Balance USD ÷ 1e18
                                </div>
                            </div>
                        </div>

                        {tierData.progressInfo.estimatedDaysToNextTier > 0 && (
                            <div className="p-3 bg-blue-50 rounded-lg border border-blue-200">
                                <div className="text-sm text-blue-800 mb-1">
                                    <strong>Est. Time to Next Tier:</strong> {tierData.progressInfo.estimatedDaysToNextTier} days
                                </div>
                                <div className="text-xs text-blue-700">
                                    Tier Progression = USD Balance × Days Held
                                </div>
                            </div>
                        )}
                    </MemerCardBody>
                </MemerCard>

                <MemerCard>
                    <MemerCardHeader>
                        <MemerH3>Live Pricing</MemerH3>
                    </MemerCardHeader>
                    <MemerCardBody className="space-y-4">
                        <div className="grid grid-cols-2 gap-4">
                            <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                                <div className="text-sm text-green-800 mb-1">MEMER Price</div>
                                <div className="text-lg font-bold text-green-900">
                                    {tierData.formattedMemerPrice}
                                </div>
                                <div className="text-xs text-green-700 mt-1">
                                    {tierData.formattedMemerEthPrice}
                                </div>
                            </div>
                            <div className="p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200">
                                <div className="text-sm text-blue-800">ETH Price</div>
                                <div className="text-xl font-bold text-blue-900">
                                    {tierData.formattedEthPrice}
                                </div>
                            </div>
                        </div>

                        <div className="text-xs text-gray-600 bg-gray-50 p-3 rounded-lg">
                            <div className="font-semibold mb-1">Source: ETH/USD Price Feed</div>
                            <div className="font-mono break-all text-gray-500">
                                {tierData.priceFeedAddress}
                            </div>
                        </div>

                        <div className="text-xs text-gray-500 text-center">
                            Last updated: {tierData.pricingInfo.lastPriceUpdate > 0
                                ? new Date(tierData.pricingInfo.lastPriceUpdate * 1000).toLocaleString()
                                : "Never"
                            }
                        </div>

                        {/* Navigation Links */}
                        <div className="grid grid-cols-2 gap-3 pt-2">
                            <a
                                href="/token-holder/trading"
                                className="block p-3 bg-gradient-to-r from-memer-gold to-yellow-500 hover:from-yellow-500 hover:to-memer-gold rounded-lg text-center transition-all duration-300 shadow-sm hover:shadow-md"
                            >
                                <div className="text-sm font-bold text-memer-dark">Trading & Bridge</div>
                                <div className="text-xs text-memer-medium">Trade MEMER</div>
                            </a>
                            <a
                                href="/token-holder/trading-tiers"
                                className="block p-3 bg-gradient-to-r from-purple-500 to-blue-500 hover:from-blue-500 hover:to-purple-500 rounded-lg text-center transition-all duration-300 shadow-sm hover:shadow-md"
                            >
                                <div className="text-sm font-bold text-white">Trading Tiers</div>
                                <div className="text-xs text-purple-100">Deep Dive</div>
                            </a>
                        </div>
                    </MemerCardBody>
                </MemerCard>
            </div>

        </div>
    );
};
