"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { ComingSoonCard } from "../ui/ComingSoonWrapper";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";

export const TierStatusCard: React.FC = () => {
    const { address } = useAccount();
    const { data: tierInfo, isLoading, error } = useTierInfo();

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view your tier status"
                feature="Tier Status"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading tier status..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Tier Status Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load tier status. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const getTierIcon = (tier: number) => {
        switch (tier) {
            case 0: return "🛒";
            case 1: return "💼";
            case 2: return "🏯";
            default: return "🛒";
        }
    };

    const getTierColor = (tier: number) => {
        switch (tier) {
            case 0: return "text-gray-600 bg-gray-100";
            case 1: return "text-blue-600 bg-blue-100";
            case 2: return "text-purple-600 bg-purple-100";
            default: return "text-gray-600 bg-gray-100";
        }
    };

    const getTierBenefits = (tier: number) => {
        switch (tier) {
            case 0: return [
                "Basic trading access",
                "$50 per trade limit",
                "$250 daily limit",
                "1 hour cooldown"
            ];
            case 1: return [
                "Enhanced trading access",
                "$200 per trade limit",
                "$1,000 daily limit",
                "30 minute cooldown",
                "DAO voting rights"
            ];
            case 2: return [
                "Institutional access",
                "$1,000 per trade limit",
                "$5,000 daily limit",
                "No cooldown",
                "Priority support",
                "Advanced features"
            ];
            default: return [];
        }
    };

    const formatTimeInTier = (timeInSeconds: number) => {
        const days = Math.floor(timeInSeconds / (24 * 60 * 60));
        const hours = Math.floor((timeInSeconds % (24 * 60 * 60)) / (60 * 60));

        if (days > 0) {
            return `${days} day${days !== 1 ? 's' : ''}, ${hours} hour${hours !== 1 ? 's' : ''}`;
        }
        return `${hours} hour${hours !== 1 ? 's' : ''}`;
    };

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>Current Tier Status</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Current Tier Badge */}
                <div className="text-center">
                    <div className={`inline-flex items-center px-6 py-3 rounded-full ${getTierColor(tierInfo?.currentTier || 0)}`}>
                        <span className="text-3xl mr-3">{getTierIcon(tierInfo?.currentTier || 0)}</span>
                        <div className="text-left">
                            <div className="font-bold text-lg">{tierInfo?.tierName || "🛒 Retail"}</div>
                            <div className="text-sm opacity-75">Tier {tierInfo?.currentTier || 0} of 2</div>
                        </div>
                    </div>
                </div>

                {/* Tier Statistics */}
                <div className="grid grid-cols-2 gap-4 text-center">
                    <div className="p-3 bg-gray-50 rounded-lg">
                        <div className="text-sm text-memer-gray">Max Tier Achieved</div>
                        <div className="font-semibold text-memer-dark">
                            {getTierIcon(tierInfo?.maxTierAchieved || 0)} Tier {tierInfo?.maxTierAchieved || 0}
                        </div>
                    </div>
                    <div className="p-3 bg-gray-50 rounded-lg">
                        <div className="text-sm text-memer-gray">Time in Current Tier</div>
                        <div className="font-semibold text-memer-dark">
                            {tierInfo?.timeInCurrentTier ? formatTimeInTier(tierInfo.timeInCurrentTier) : "Just started"}
                        </div>
                    </div>
                </div>

                {/* Human Verification Status */}
                <ComingSoonCard message="Account Verification - Coming Soon">
                    <div className={`p-4 rounded-lg border ${tierInfo?.humanVerified
                        ? "bg-green-50 border-green-200"
                        : "bg-yellow-50 border-yellow-200"
                        }`}>
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-semibold text-sm">
                                    {tierInfo?.humanVerified ? "✅ Human Verified" : "⚠️ Verification Pending"}
                                </div>
                                <div className="text-xs text-gray-600 mt-1">
                                    {tierInfo?.humanVerified
                                        ? "You have full access to DAO voting and advanced features"
                                        : "Complete human verification to unlock DAO voting"
                                    }
                                </div>
                            </div>
                        </div>
                    </div>
                </ComingSoonCard>

                {/* Current Tier Benefits */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">Current Tier Benefits</h4>
                    <ul className="space-y-2">
                        {getTierBenefits(tierInfo?.currentTier || 0).map((benefit, index) => (
                            <li key={index} className="flex items-center text-sm">
                                <span className="w-2 h-2 bg-memer-gold rounded-full mr-3 flex-shrink-0"></span>
                                <span>{benefit}</span>
                            </li>
                        ))}
                    </ul>
                </div>

                {/* Next Tier Preview */}
                {(tierInfo?.currentTier || 0) < 2 && (
                    <div className="border-t pt-4">
                        <h4 className="font-semibold text-memer-dark mb-3">
                            Next Tier: {getTierIcon((tierInfo?.currentTier || 0) + 1)} {
                                (tierInfo?.currentTier || 0) === 0 ? "Verified" : "Institutional"
                            }
                        </h4>
                        <ul className="space-y-2">
                            {getTierBenefits((tierInfo?.currentTier || 0) + 1).slice(0, 3).map((benefit, index) => (
                                <li key={index} className="flex items-center text-sm text-gray-600">
                                    <span className="w-2 h-2 bg-gray-300 rounded-full mr-3 flex-shrink-0"></span>
                                    <span>{benefit}</span>
                                </li>
                            ))}
                        </ul>
                    </div>
                )}
            </MemerCardBody>
        </MemerCard>
    );
};
