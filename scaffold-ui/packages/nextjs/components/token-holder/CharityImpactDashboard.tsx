"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useCharityData } from "~~/hooks/memer/useCharityData";
import { useDonationMatching } from "~~/hooks/memer/useDonationMatching";

export const CharityImpactDashboard: React.FC = () => {
    const { address } = useAccount();
    const { data: charityData, isLoading: charityLoading, error: charityError } = useCharityData();
    const { data: matchingData, isLoading: matchingLoading } = useDonationMatching();

    const isLoading = charityLoading || matchingLoading;

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view your charity impact and donation history"
                feature="Charity Impact Dashboard"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading charity impact data..." />;
    }

    if (charityError) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Charity Data Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load charity data. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatTimeRemaining = (seconds: number) => {
        if (seconds <= 0) return "Round ended";

        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));

        if (days > 0) return `${days}d ${hours}h remaining`;
        return `${hours}h remaining`;
    };

    const getImpactLevel = (percentage: number) => {
        if (percentage >= 1.0) return { level: "Major Contributor", color: "text-purple-600", bg: "bg-purple-50" };
        if (percentage >= 0.1) return { level: "Active Supporter", color: "text-blue-600", bg: "bg-blue-50" };
        if (percentage >= 0.01) return { level: "Community Member", color: "text-green-600", bg: "bg-green-50" };
        return { level: "Getting Started", color: "text-gray-600", bg: "bg-gray-50" };
    };

    const userImpactPercentage = parseFloat(charityData?.userImpactPercentage || "0");
    const impactLevel = getImpactLevel(userImpactPercentage);

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>❤️ Your Charity Impact</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Personal Impact Overview */}
                <div className={`p-4 rounded-lg border ${impactLevel.bg} border-opacity-50`}>
                    <div className="text-center">
                        <div className="text-3xl mb-2">🌟</div>
                        <div className={`text-lg font-bold ${impactLevel.color} mb-1`}>
                            {impactLevel.level}
                        </div>
                        <div className="text-sm text-gray-600">
                            {userImpactPercentage}% of total ecosystem donations
                        </div>
                    </div>
                </div>

                {/* Donation Statistics */}
                <div className="grid grid-cols-2 gap-4">
                    <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-green-600 mb-1">
                                ${charityData?.userTotalFormatted || "0"}
                            </div>
                            <div className="text-sm text-green-800">Total Donated</div>
                            <div className="text-xs text-green-600 mt-1">
                                {charityData?.userTotalDonations || "0"} MEMER
                            </div>
                        </div>
                    </div>

                    <div className="p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-blue-600 mb-1">
                                {charityData?.userCharityCount || 0}
                            </div>
                            <div className="text-sm text-blue-800">Charities Supported</div>
                            <div className="text-xs text-blue-600 mt-1">
                                of {charityData?.totalCharities || 0} total
                            </div>
                        </div>
                    </div>
                </div>

                {/* Matching Information */}
                {matchingData && (
                    <div>
                        <h4 className="font-semibold text-memer-dark mb-3">🤝 Donation Matching</h4>
                        <div className="space-y-3">
                            {/* Current Round Status */}
                            <div className={`p-3 rounded-lg border ${matchingData.roundActive
                                ? "bg-green-50 border-green-200"
                                : "bg-gray-50 border-gray-200"
                                }`}>
                                <div className="flex justify-between items-center">
                                    <div>
                                        <div className="font-medium text-sm">
                                            {matchingData.roundActive ? "🟢 Round Active" : "⚪ Round Inactive"}
                                        </div>
                                        <div className="text-xs text-gray-600">
                                            Round #{matchingData.currentRoundNumber} • {matchingData.matchingRate}% matching
                                        </div>
                                    </div>
                                    <div className="text-right text-sm">
                                        {matchingData.roundActive ? (
                                            <div className="font-medium text-green-700">
                                                {formatTimeRemaining(matchingData.roundTimeRemaining)}
                                            </div>
                                        ) : (
                                            <div className="text-gray-600">Waiting for next round</div>
                                        )}
                                    </div>
                                </div>
                            </div>

                            {/* User Matching Stats */}
                            <div className="grid grid-cols-2 gap-3">
                                <div className="p-3 bg-yellow-50 rounded-lg border border-yellow-200">
                                    <div className="text-center">
                                        <div className="text-lg font-bold text-yellow-600">
                                            ${matchingData.userPendingFormatted || "0"}
                                        </div>
                                        <div className="text-xs text-yellow-800">Pending Match</div>
                                    </div>
                                </div>

                                <div className="p-3 bg-purple-50 rounded-lg border border-purple-200">
                                    <div className="text-center">
                                        <div className="text-lg font-bold text-purple-600">
                                            ${matchingData.userMatchedFormatted || "0"}
                                        </div>
                                        <div className="text-xs text-purple-800">Total Matched</div>
                                    </div>
                                </div>
                            </div>

                            {/* Matching Pool Status */}
                            <div className="p-3 bg-blue-50 rounded-lg border border-blue-200">
                                <div className="flex justify-between items-center mb-2">
                                    <span className="text-sm font-medium">Matching Pool</span>
                                    <span className="text-sm text-blue-600">{matchingData.poolUtilization}% used</span>
                                </div>
                                <div className="w-full bg-blue-200 rounded-full h-2">
                                    <div
                                        className="bg-blue-600 h-2 rounded-full"
                                        style={{ width: `${Math.min(parseFloat(matchingData.poolUtilization), 100)}%` }}
                                    ></div>
                                </div>
                                <div className="flex justify-between text-xs text-blue-700 mt-1">
                                    <span>${matchingData.totalMatchedFormatted} distributed</span>
                                    <span>${matchingData.poolBalanceFormatted} available</span>
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Global Impact Context */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">🌍 Global Impact</h4>
                    <div className="space-y-3">
                        <div className="p-3 bg-gradient-to-r from-orange-50 to-red-50 rounded-lg border border-orange-200">
                            <div className="flex justify-between items-center">
                                <div>
                                    <div className="font-medium text-orange-800">Total Ecosystem Donations</div>
                                    <div className="text-sm text-orange-600">
                                        Across {charityData?.totalCharities || 0} approved charities
                                    </div>
                                </div>
                                <div className="text-right">
                                    <div className="text-lg font-bold text-orange-600">
                                        ${charityData?.totalReceivedFormatted || "0"}
                                    </div>
                                    <div className="text-xs text-orange-500">
                                        {charityData?.totalDonationsReceived || "0"} MEMER
                                    </div>
                                </div>
                            </div>
                        </div>

                        <div className="p-3 bg-gradient-to-r from-teal-50 to-green-50 rounded-lg border border-teal-200">
                            <div className="flex justify-between items-center">
                                <div>
                                    <div className="font-medium text-teal-800">Distributed to Charities</div>
                                    <div className="text-sm text-teal-600">
                                        {charityData?.distributionRate || "0"}% distribution rate
                                    </div>
                                </div>
                                <div className="text-right">
                                    <div className="text-lg font-bold text-teal-600">
                                        ${charityData?.totalDistributedFormatted || "0"}
                                    </div>
                                    <div className="text-xs text-teal-500">
                                        {charityData?.totalDonationsDistributed || "0"} MEMER
                                    </div>
                                </div>
                            </div>
                        </div>

                        {charityData?.pendingDistribution && parseFloat(charityData.pendingDistribution.toString()) > 0 && (
                            <div className="p-3 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                                <div className="flex justify-between items-center">
                                    <div>
                                        <div className="font-medium text-purple-800">Pending Distribution</div>
                                        <div className="text-sm text-purple-600">
                                            Awaiting next distribution cycle
                                        </div>
                                    </div>
                                    <div className="text-right">
                                        <div className="text-lg font-bold text-purple-600">
                                            ${charityData.pendingDistributionFormatted}
                                        </div>
                                        <div className="text-xs text-purple-500">
                                            Ready for distribution
                                        </div>
                                    </div>
                                </div>
                            </div>
                        )}
                    </div>
                </div>

                {/* Charity Categories */}
                {charityData?.categories && charityData.categories.length > 0 && (
                    <div>
                        <h4 className="font-semibold text-memer-dark mb-3">📋 Available Categories</h4>
                        <div className="flex flex-wrap gap-2">
                            {charityData.categories.map((category, index) => (
                                <span
                                    key={index}
                                    className="px-3 py-1 bg-blue-100 text-blue-800 text-sm rounded-full border border-blue-200"
                                >
                                    {category}
                                </span>
                            ))}
                        </div>
                    </div>
                )}

                {/* Impact Insights */}
                <div className="p-4 bg-gradient-to-r from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                    <h4 className="font-semibold text-indigo-800 mb-3">💡 Your Impact Insights</h4>
                    <div className="space-y-2 text-sm">
                        {userImpactPercentage > 0 ? (
                            <>
                                <div className="flex items-center">
                                    <span className="text-indigo-600 mr-2">🎯</span>
                                    <span>You've contributed {userImpactPercentage}% of all ecosystem donations</span>
                                </div>
                                {charityData?.userCharityCount && charityData.userCharityCount > 1 && (
                                    <div className="flex items-center">
                                        <span className="text-indigo-600 mr-2">🌐</span>
                                        <span>You've supported {charityData.userCharityCount} different charities</span>
                                    </div>
                                )}
                                {matchingData?.userMatchedReceived && parseFloat(matchingData.userMatchedReceived) > 0 && (
                                    <div className="flex items-center">
                                        <span className="text-indigo-600 mr-2">🤝</span>
                                        <span>Your donations have been amplified by ${matchingData.userMatchedFormatted} in matching</span>
                                    </div>
                                )}
                            </>
                        ) : (
                            <div className="flex items-center">
                                <span className="text-indigo-600 mr-2">🚀</span>
                                <span>Ready to make your first donation and start creating impact!</span>
                            </div>
                        )}
                    </div>
                </div>

                {/* Action Buttons */}
                <div className="space-y-3">
                    <button className="w-full p-3 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors">
                        💝 Make a Donation
                    </button>

                    <div className="grid grid-cols-2 gap-3">
                        <button className="p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors">
                            🔍 Browse Charities
                        </button>
                        <button className="p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                            📊 View History
                        </button>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
