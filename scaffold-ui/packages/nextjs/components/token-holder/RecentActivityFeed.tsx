"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerConnectPrompt, MemerLoadingCard } from "../ui/MemerLoadingCard";
import { ComingSoonWrapper } from "../ui/ComingSoonWrapper";
import { useRecentActivity } from "~~/hooks/memer/useRecentActivity";

export const RecentActivityFeed: React.FC = () => {
    const { address } = useAccount();
    const { data: activityData, isLoading, error } = useRecentActivity();

    if (!address) {
        return (
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>Recent Activity</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerConnectPrompt
                        message="Connect your wallet to view recent activity"
                        feature="Activity Feed"
                    />
                </MemerCardBody>
            </MemerCard>
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading recent activity..." />;
    }

    if (error) {
        return (
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>Recent Activity</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <div className="text-center py-8">
                        <div className="w-12 h-12 bg-red-100 rounded-full mx-auto flex items-center justify-center mb-4">
                            <svg className="w-6 h-6 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                            </svg>
                        </div>
                        <MemerBody>Unable to load recent activity. Please try again.</MemerBody>
                    </div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatTimestamp = (timestamp: number) => {
        if (timestamp === 0) return "No activity yet";
        const now = Math.floor(Date.now() / 1000);
        const diff = now - timestamp;
        const minutes = Math.floor(diff / 60);
        const hours = Math.floor(diff / 3600);
        const days = Math.floor(diff / 86400);

        if (days > 0) return `${days}d ago`;
        if (hours > 0) return `${hours}h ago`;
        if (minutes > 0) return `${minutes}m ago`;
        return `${diff}s ago`;
    };

    const getTierName = (tier: number) => {
        switch (tier) {
            case 0: return "🛒 Retail";
            case 1: return "💼 Verified";
            case 2: return "🏯 Institutional";
            default: return "🛒 Retail";
        }
    };

    const formatDuration = (seconds: number) => {
        if (seconds === 0) return "Just joined";
        const days = Math.floor(seconds / 86400);
        const hours = Math.floor((seconds % 86400) / 3600);
        const minutes = Math.floor((seconds % 3600) / 60);

        if (days > 0) return `${days}d ${hours}h`;
        if (hours > 0) return `${hours}h ${minutes}m`;
        return `${minutes}m`;
    };

    // Check if there's any real activity
    const hasActivity = activityData && (
        activityData.lastTransactionTime > 0 ||
        activityData.timeInTier > 0
    );

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>Recent Activity</MemerH3>
            </MemerCardHeader>
            <MemerCardBody>
                <div className="space-y-4">
                    {/* Pinned Charity Tracking Section */}
                    <ComingSoonWrapper
                        message="Charity Tracking - Coming Soon"
                        opacity={0.5}
                        className="rounded-lg"
                    >
                        <div className="flex items-start space-x-3 p-3 bg-pink-50 rounded-lg border border-pink-200">
                            <div className="text-2xl">❤️</div>
                            <div className="flex-1 min-w-0">
                                <p className="text-sm font-medium text-pink-800">
                                    Charity Donation Tracking
                                </p>
                                <p className="text-xs text-pink-600 mt-1">
                                    Track your charitable contributions and their impact on communities worldwide
                                </p>
                            </div>
                        </div>
                    </ComingSoonWrapper>

                    {/* Recent Trading Activity */}
                    <div className="space-y-3">
                        {!hasActivity ? (
                            <div className="text-center py-6">
                                <div className="w-12 h-12 bg-memer-gold bg-opacity-20 rounded-full mx-auto flex items-center justify-center mb-3">
                                    <svg className="w-6 h-6 text-memer-gold" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5H7a2 2 0 00-2 2v10a2 2 0 002 2h8a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2" />
                                    </svg>
                                </div>
                                <MemerBody>No recent trading activity. Start trading MEMER!</MemerBody>
                            </div>
                        ) : (
                            <>
                                {/* Last Transaction */}
                                {activityData && activityData.lastTransactionTime > 0 && (
                                    <div className="flex items-start space-x-3 p-3 bg-green-50 rounded-lg border border-green-200">
                                        <div className="text-2xl">📊</div>
                                        <div className="flex-1 min-w-0">
                                            <p className="text-sm font-medium text-green-900">
                                                Last Trade Activity
                                            </p>
                                            <div className="flex items-center justify-between mt-1">
                                                <p className="text-xs text-green-700">
                                                    {formatTimestamp(activityData.lastTransactionTime)}
                                                </p>
                                                <p className="text-xs font-medium text-green-800">
                                                    Net: ${activityData.netDailyPosition} USD
                                                </p>
                                            </div>
                                            <p className="text-xs text-green-600 mt-1">
                                                {activityData.canTrade ? "✅ Ready to trade" : `⏳ Cooldown: ${activityData.cooldownRemaining}s`}
                                            </p>
                                        </div>
                                    </div>
                                )}

                                {/* Tier Progression */}
                                {activityData && activityData.timeInTier > 0 && (
                                    <div className="flex items-start space-x-3 p-3 bg-purple-50 rounded-lg border border-purple-200">
                                        <div className="text-2xl">⬆️</div>
                                        <div className="flex-1 min-w-0">
                                            <p className="text-sm font-medium text-purple-900">
                                                Current Tier: {getTierName(activityData.currentTier)}
                                            </p>
                                            <div className="text-xs text-purple-700 mt-1">
                                                Time in tier: {formatDuration(activityData.timeInTier)}
                                            </div>
                                            {activityData.lastTierEvalTime > 0 && (
                                                <p className="text-xs text-purple-600 mt-1">
                                                    Last eval: {formatTimestamp(activityData.lastTierEvalTime)}
                                                </p>
                                            )}
                                        </div>
                                    </div>
                                )}
                            </>
                        )}
                    </div>

                    {/* View All Activity Button */}
                    <div className="pt-2">
                        <a
                            href="token-holder/memer-analytics"
                            className="block p-3 bg-gradient-to-r from-blue-500 to-cyan-500 hover:from-cyan-500 hover:to-blue-500 rounded-lg text-center transition-all duration-300 shadow-sm hover:shadow-md"
                        >
                            <div className="text-sm font-bold text-white">View All Activity</div>
                            <div className="text-xs text-blue-100">Block Explorer</div>
                        </a>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
