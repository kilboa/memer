"use client";

import React, { useEffect, useState } from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useGraduationProgress } from "~~/hooks/memer/useGraduationProgress";

export const GraduationMetricsCard: React.FC = () => {
    const { address } = useAccount();
    const { data: progressData, isLoading, error } = useGraduationProgress();
    const [isHydrated, setIsHydrated] = useState(false);

    useEffect(() => {
        setIsHydrated(true);
    }, []);

    // Show loading state during hydration to prevent mismatch
    if (!isHydrated || isLoading) {
        return <MemerLoadingCard title="Loading metrics..." />;
    }

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect wallet to view metrics"
                feature="Graduation Metrics"
            />
        );
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardBody>
                    <div className="text-center text-red-600 text-sm">Unable to load metrics</div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>🎓 Graduation Metrics</MemerH3>
            </MemerCardHeader>
            <MemerCardBody>
                {/* Days Held & Balance */}
                <div className="grid grid-cols-2 gap-3 mb-4">
                    <div className="p-3 bg-blue-50 rounded-lg text-center">
                        <div className="text-xl font-bold text-blue-600">
                            {progressData?.daysHeld || 0}
                        </div>
                        <div className="text-xs text-blue-800">Days Held</div>
                    </div>
                    <div className="p-3 bg-green-50 rounded-lg text-center">
                        <div className="text-xl font-bold text-green-600">
                            ${parseFloat(progressData?.currentBalanceUSD || "0").toFixed(0)}
                        </div>
                        <div className="text-xs text-green-800">Balance USD</div>
                    </div>
                </div>

                {/* Graduation Formula & Time to Next Tier */}
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                    {/* Graduation Formula */}
                    <div className="p-3 bg-gray-50 rounded-lg">
                        <h4 className="font-semibold text-memer-dark mb-3 text-center">📝 Graduation Score</h4>
                        <div className="text-sm space-y-2">
                            <div className="flex justify-between">
                                <span>Current Score:</span>
                                <span className="font-mono font-semibold">{progressData?.currentScore || 0}</span>
                            </div>
                            <div className="text-xs text-gray-600 text-center">
                                Score = Days Held × USD Balance
                            </div>
                            <div className="flex justify-between">
                                <span>Daily Increase:</span>
                                <span className="font-mono text-green-600">+${parseFloat(progressData?.dailyScoreIncrease || "0").toFixed(2)}</span>
                            </div>
                        </div>
                    </div>

                    {/* Time to Next Tier */}
                    <div className="p-3 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-20">
                        <h4 className="font-semibold text-memer-dark mb-3 text-center">⏱️ Time to Next Tier</h4>
                        <div className="text-center">
                            {progressData?.nextTierThreshold && progressData.nextTierThreshold > 0 ? (
                                <>
                                    <div className="text-2xl font-bold text-memer-gold mb-2">
                                        {progressData.estimatedDaysToNextTier
                                            ? `${progressData.estimatedDaysToNextTier} days`
                                            : "Calculating..."
                                        }
                                    </div>
                                    <div className="text-sm text-gray-600">
                                        Based on current balance & daily growth
                                    </div>
                                </>
                            ) : (
                                <div className="text-center">
                                    <div className="text-lg font-bold text-purple-600 mb-1">🎉</div>
                                    <div className="text-sm text-purple-700">Maximum tier achieved!</div>
                                </div>
                            )}
                        </div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
