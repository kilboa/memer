"use client";

import React, { useEffect, useState } from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useTierLimits } from "~~/hooks/memer/useTierLimits";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";
import { useNetPosition } from "~~/hooks/memer/useNetPosition";
import { TierImpactSimulator } from "./TierImpactSimulator";

export const TradingLimitsPanel: React.FC = () => {
    const { address } = useAccount();
    const { data: limitsData, isLoading: limitsLoading, error: limitsError } = useTierLimits();
    const { data: tierInfo, isLoading: tierLoading } = useTierInfo();
    const { data: netPositionData, isLoading: netPositionLoading } = useNetPosition();
    const [isHydrated, setIsHydrated] = useState(false);

    useEffect(() => {
        setIsHydrated(true);
    }, []);

    const isLoading = limitsLoading || tierLoading || netPositionLoading;

    // Show loading state during hydration to prevent mismatch
    if (!isHydrated || isLoading) {
        return <MemerLoadingCard title="Loading trading limits..." />;
    }

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view your trading limits"
                feature="Trading Limits"
            />
        );
    }

    if (limitsError) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Limits Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load trading limits. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatCooldown = (seconds: number) => {
        if (seconds === 0) return "No cooldown";
        if (seconds < 60) return `${seconds}s`;
        if (seconds < 3600) return `${Math.floor(seconds / 60)}m ${seconds % 60}s`;
        return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}m`;
    };

    const getUsageColor = (percentage: number) => {
        if (percentage >= 90) return "text-red-600";
        if (percentage >= 70) return "text-yellow-600";
        return "text-green-600";
    };

    const currentTier = tierInfo?.currentTier || 0;
    const tierName = tierInfo?.tierName || "🛒 Retail";

    return (
        <div className="space-y-4">
            {/* Trading Limits Panel */}
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>Trading Limits & Usage</MemerH3>
                </MemerCardHeader>
                <MemerCardBody className="space-y-4">
                    {/* Compact Header with Tier and Status */}
                    <div className="text-center p-3 bg-gradient-to-r from-memer-gold from-opacity-10 to-yellow-100 rounded-lg">
                        <div className="font-bold text-memer-dark">{tierName}</div>
                        <div className={`text-sm mt-1 ${limitsData?.canTrade ? "text-green-600" : "text-red-600"}`}>
                            {limitsData?.canTrade ? "✅ Ready to Trade" : `⏳ ${formatCooldown(limitsData?.cooldownRemaining || 0)}`}
                        </div>
                    </div>

                    {/* Trade Limits */}
                    <div className="space-y-2">
                        <div className="flex justify-between items-center p-2 bg-gray-50 rounded">
                            <span className="text-sm">Max Per Trade (USD Equivalent)</span>
                            <span className="font-bold text-memer-gold text-sm">
                                ${parseFloat(limitsData?.maxTradeUSD || "0").toLocaleString()}
                            </span>
                        </div>
                        <div className="flex justify-between items-center p-2 bg-gray-50 rounded">
                            <span className="text-sm">Max Net Daily Total (USD Equivalent)</span>
                            <span className="font-bold text-memer-gold text-sm">
                                ${parseFloat(limitsData?.maxDailyUSD || "0").toLocaleString()}
                            </span>
                        </div>
                    </div>

                    {/* Net Position - Bidirectional Trading Bias */}
                    <div className="space-y-3">
                        <div>
                            <div className="flex justify-between text-sm mb-2">
                                <span>Net Position (USD Equivalent)</span>
                                <span className={netPositionData?.direction === "buying" ? "text-green-600" : netPositionData?.direction === "selling" ? "text-red-600" : "text-gray-600"}>
                                    {netPositionData?.direction === "buying" ? "📈 Accumulating" : netPositionData?.direction === "selling" ? "📉 Distributing" : "⚖️ Balanced"}
                                </span>
                            </div>

                            {/* Bidirectional Bar */}
                            <div className="relative w-full h-2 mb-1">
                                {/* Background bar with center line */}
                                <div className="absolute inset-0 bg-gray-200 rounded-full"></div>
                                <div className="absolute left-1/2 top-0 bottom-0 w-px bg-gray-400"></div>

                                {/* Net Position Bar */}
                                {netPositionData && netPositionData.netPositionUSD !== 0 && (
                                    <div
                                        className={`absolute top-0 bottom-0 rounded-full transition-all duration-500 ${netPositionData.netPositionUSD > 0
                                            ? "bg-green-500"
                                            : "bg-red-500"
                                            }`}
                                        style={{
                                            left: netPositionData.netPositionUSD > 0 ? "50%" : `${50 - (Math.abs(netPositionData.netPositionUSD) / parseFloat(limitsData?.maxDailyUSD || "1")) * 50}%`,
                                            right: netPositionData.netPositionUSD > 0 ? `${50 - (netPositionData.netPositionUSD / parseFloat(limitsData?.maxDailyUSD || "1")) * 50}%` : "50%"
                                        }}
                                    ></div>
                                )}
                            </div>

                            <div className="flex justify-between text-xs text-gray-500">
                                <span>📉 -${parseFloat(limitsData?.maxDailyUSD || "0").toLocaleString()}</span>
                                <span className="font-medium">{netPositionData?.formattedPosition || "$0.00"}</span>
                                <span>📈 +${parseFloat(limitsData?.maxDailyUSD || "0").toLocaleString()}</span>
                            </div>

                            <div className="text-xs text-gray-600 mt-2 p-2 bg-blue-50 rounded">
                                <span className="font-semibold">💡 Tip:</span> Net position tracks your trading direction.
                                Positive = accumulating MEMER, Negative = distributing MEMER, Zero = balanced trading.
                            </div>
                        </div>

                        {/* Activity Information */}
                        <div className="space-y-2 text-xs border-t pt-3">
                            {limitsData?.lastTransactionTime && limitsData.lastTransactionTime > 0 && (
                                <div className="flex justify-between">
                                    <span className="text-gray-600">Last Transaction:</span>
                                    <span className="font-mono">
                                        {new Date(limitsData.lastTransactionTime * 1000).toLocaleString()}
                                    </span>
                                </div>
                            )}
                            {limitsData?.dailyStartTime && limitsData.dailyStartTime > 0 && (
                                <div className="flex justify-between">
                                    <span className="text-gray-600">Daily Period Started:</span>
                                    <span className="font-mono">
                                        {new Date(limitsData.dailyStartTime * 1000).toLocaleString()}
                                    </span>
                                </div>
                            )}
                        </div>
                    </div>

                    {/* Cooldown Information */}
                    {limitsData?.cooldownRemaining && limitsData.cooldownRemaining > 0 && (
                        <div className="p-3 bg-amber-50 rounded-lg border border-amber-200">
                            <h4 className="font-semibold text-amber-800 mb-2">⏰ Cooldown Active</h4>
                            <div className="text-sm text-amber-700">
                                <div>Wait {formatCooldown(limitsData.cooldownRemaining)} before next trade</div>
                                <div className="text-xs text-amber-600 mt-1">
                                    Cooldown prevents rapid trading and maintains market stability
                                </div>
                            </div>
                        </div>
                    )}
                </MemerCardBody>
            </MemerCard>

            {/* Tier Impact Simulator - Stacked Below */}
            <TierImpactSimulator />
        </div>
    );
};
