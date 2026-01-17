"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useGraduationProgress } from "~~/hooks/memer/useGraduationProgress";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";
import { useNetPosition } from "~~/hooks/memer/useNetPosition";
import { useLastTransactionTime } from "~~/hooks/memer/useLastTransactionTime";

export const TimeToNextTierCard: React.FC = () => {
    const { address } = useAccount();
    const { data: progressData, isLoading: progressLoading, error } = useGraduationProgress();
    const { data: tierInfo, isLoading: tierLoading } = useTierInfo();

    const isLoading = progressLoading || tierLoading;
    const currentTier = tierInfo?.currentTier || 0;
    const isMaxTier = currentTier >= 2;

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect wallet to view progression"
                feature="Time to Next Tier"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading progression..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardBody>
                    <div className="text-center text-red-600 text-sm">Unable to load progression</div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatDays = (days: number) => {
        if (days === 0) return "Less than 1 day";
        if (days === 1) return "1 day";
        if (days < 30) return `${days} days`;
        if (days < 365) return `${Math.floor(days / 30)} months`;
        return `${Math.floor(days / 365)} years`;
    };

    const getNextTierName = (currentTier: number) => {
        switch (currentTier) {
            case 0: return "💼 Verified";
            case 1: return "🏯 Institutional";
            default: return "Max Tier Reached";
        }
    };

    if (isMaxTier) {
        return (
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>⏱️ Tier Status</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <div className="text-center p-4 bg-purple-50 border border-purple-200 rounded-lg">
                        <div className="text-2xl mb-2">🎉</div>
                        <div className="font-bold text-purple-800">Congratulations!</div>
                        <div className="text-sm text-purple-600">You've reached the highest tier</div>
                    </div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>⏱️ Time to Next Tier</MemerH3>
            </MemerCardHeader>
            <MemerCardBody>
                <div className="text-center mb-4">
                    <div className="text-sm text-memer-gray mb-2">Next Tier</div>
                    <div className="font-bold text-lg text-memer-dark">
                        {getNextTierName(currentTier)}
                    </div>
                </div>

                <div className="p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-20">
                    <div className="text-center">
                        <div className="text-xl font-bold text-memer-gold mb-2">
                            {progressData?.estimatedDaysToNextTier
                                ? formatDays(progressData.estimatedDaysToNextTier)
                                : "Calculating..."
                            }
                        </div>
                        <div className="text-xs text-gray-600">
                            At current balance level
                        </div>
                    </div>
                </div>

                {/* Progress indicator */}
                <div className="mt-4">
                    <div className="flex justify-between text-xs mb-1">
                        <span>Progress</span>
                        <span>{progressData?.progressPercentage.toFixed(1)}%</span>
                    </div>
                    <div className="w-full bg-gray-200 rounded-full h-2">
                        <div
                            className="bg-gradient-to-r from-memer-gold to-yellow-400 h-2 rounded-full transition-all duration-500"
                            style={{ width: `${Math.min(progressData?.progressPercentage || 0, 100)}%` }}
                        ></div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
