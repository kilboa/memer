"use client";

import React from "react";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard } from "../ui/MemerLoadingCard";
import { useTrustData } from "~~/hooks/memer/useTrustData";

export const TrustSecurityDashboard: React.FC = () => {
    const { data: trustData, isLoading, error } = useTrustData();

    if (isLoading) {
        return <MemerLoadingCard title="Loading trust and security data..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Trust Data Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load trust data. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const getTrustLevelColor = (level: string) => {
        switch (level) {
            case "Very High": return { color: "text-green-600", bg: "bg-green-50", border: "border-green-200" };
            case "High": return { color: "text-blue-600", bg: "bg-blue-50", border: "border-blue-200" };
            case "Medium": return { color: "text-yellow-600", bg: "bg-yellow-50", border: "border-yellow-200" };
            case "Low": return { color: "text-orange-600", bg: "bg-orange-50", border: "border-orange-200" };
            default: return { color: "text-red-600", bg: "bg-red-50", border: "border-red-200" };
        }
    };

    const getOverallRatingColor = (rating: string) => {
        switch (rating) {
            case "Excellent": return { color: "text-green-600", bg: "bg-green-50" };
            case "Good": return { color: "text-blue-600", bg: "bg-blue-50" };
            case "Fair": return { color: "text-yellow-600", bg: "bg-yellow-50" };
            default: return { color: "text-red-600", bg: "bg-red-50" };
        }
    };

    const formatTimeRemaining = (seconds: number) => {
        if (seconds <= 0) return "Unlocked";

        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));

        if (days > 365) {
            const years = Math.floor(days / 365);
            const remainingDays = days % 365;
            return `${years}y ${remainingDays}d`;
        }
        if (days > 0) return `${days}d ${hours}h`;
        return `${hours}h`;
    };

    const trustLevelStyle = getTrustLevelColor(trustData?.trustLevel || "Very Low");
    const overallRatingStyle = getOverallRatingColor(trustData?.overallTrustRating || "Poor");

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🛡️ Trust & Security</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Overall Trust Rating */}
                <div className={`p-4 rounded-lg border ${overallRatingStyle.bg} border-opacity-50`}>
                    <div className="text-center">
                        <div className="text-3xl mb-2">🏆</div>
                        <div className={`text-lg font-bold ${overallRatingStyle.color} mb-1`}>
                            {trustData?.overallTrustRating || "Poor"} Trust Rating
                        </div>
                        <div className="text-sm text-gray-600">
                            Security Score: {trustData?.securityScore || 0}/100
                        </div>
                    </div>
                </div>

                {/* Security Metrics */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">🔒 Security Overview</h4>
                    <div className="grid grid-cols-3 gap-3">
                        <div className={`p-3 rounded-lg border ${trustData?.multiSigProtected ? "bg-green-50 border-green-200" : "bg-red-50 border-red-200"}`}>
                            <div className="text-center">
                                <div className={`text-lg font-bold ${trustData?.multiSigProtected ? "text-green-600" : "text-red-600"} mb-1`}>
                                    {trustData?.multiSigProtected ? "✅" : "❌"}
                                </div>
                                <div className="text-xs text-gray-800">MultiSig</div>
                                <div className="text-xs text-gray-600 mt-1">
                                    {trustData?.totalMultiSigWallets || 0} wallets
                                </div>
                            </div>
                        </div>

                        <div className={`p-3 rounded-lg border ${trustData?.liquiditySecured ? "bg-green-50 border-green-200" : "bg-red-50 border-red-200"}`}>
                            <div className="text-center">
                                <div className={`text-lg font-bold ${trustData?.liquiditySecured ? "text-green-600" : "text-red-600"} mb-1`}>
                                    {trustData?.liquiditySecured ? "🔒" : "🔓"}
                                </div>
                                <div className="text-xs text-gray-800">LP Locked</div>
                                <div className="text-xs text-gray-600 mt-1">
                                    {trustData?.lockStatus || "Unknown"}
                                </div>
                            </div>
                        </div>

                        <div className={`p-3 rounded-lg border ${trustData?.governanceProtected ? "bg-green-50 border-green-200" : "bg-red-50 border-red-200"}`}>
                            <div className="text-center">
                                <div className={`text-lg font-bold ${trustData?.governanceProtected ? "text-green-600" : "text-red-600"} mb-1`}>
                                    {trustData?.governanceProtected ? "⏰" : "⚡"}
                                </div>
                                <div className="text-xs text-gray-800">Timelock</div>
                                <div className="text-xs text-gray-600 mt-1">
                                    {trustData?.timelockDelayFormatted || "None"}
                                </div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* LP Token Locking Details */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">🔐 Liquidity Protection</h4>
                    <div className="p-4 bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border border-blue-200">
                        <div className="space-y-3">
                            <div className="flex justify-between items-center">
                                <span className="text-sm font-medium">Lock Status:</span>
                                <span className={`font-bold ${trustData?.isCurrentlyLocked ? "text-green-600" : "text-red-600"}`}>
                                    {trustData?.lockStatus || "Unknown"}
                                </span>
                            </div>

                            {trustData?.lpTokensLocked && (
                                <>
                                    <div className="flex justify-between items-center">
                                        <span className="text-sm">Locked Amount:</span>
                                        <span className="font-medium text-blue-700">
                                            {trustData.lockedAmountFormatted} LP Tokens
                                        </span>
                                    </div>

                                    <div className="flex justify-between items-center">
                                        <span className="text-sm">Lock End Date:</span>
                                        <span className="font-medium text-blue-700">
                                            {trustData.lockEndDate}
                                        </span>
                                    </div>

                                    {trustData.isCurrentlyLocked && (
                                        <div className="flex justify-between items-center">
                                            <span className="text-sm">Time Remaining:</span>
                                            <span className="font-medium text-purple-700">
                                                {formatTimeRemaining(trustData.timeUntilUnlock)}
                                            </span>
                                        </div>
                                    )}
                                </>
                            )}

                            {!trustData?.lpTokensLocked && (
                                <div className="text-center py-2">
                                    <span className="text-red-600 font-medium">⚠️ No LP tokens are currently locked</span>
                                </div>
                            )}
                        </div>
                    </div>
                </div>

                {/* MultiSig Information */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">👥 MultiSig Security</h4>
                    <div className="p-4 bg-gradient-to-r from-green-50 to-teal-50 rounded-lg border border-green-200">
                        <div className="space-y-3">
                            <div className="flex justify-between items-center">
                                <span className="text-sm font-medium">Total MultiSig Wallets:</span>
                                <span className="font-bold text-green-600">
                                    {trustData?.totalMultiSigWallets || 0}
                                </span>
                            </div>

                            <div className="flex justify-between items-center">
                                <span className="text-sm">Security Level:</span>
                                <span className={`font-medium ${trustData?.multiSigSecurityLevel === "Active" ? "text-green-600" : "text-red-600"}`}>
                                    {trustData?.multiSigSecurityLevel || "Inactive"}
                                </span>
                            </div>

                            <div className="text-sm text-gray-600">
                                {trustData?.totalMultiSigWallets && trustData.totalMultiSigWallets > 0 ? (
                                    <span>✅ Critical operations require multiple signatures for enhanced security</span>
                                ) : (
                                    <span>⚠️ No MultiSig protection detected</span>
                                )}
                            </div>
                        </div>
                    </div>
                </div>

                {/* Timelock Operations */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">⏰ Timelock Protection</h4>
                    <div className="p-4 bg-gradient-to-r from-yellow-50 to-orange-50 rounded-lg border border-yellow-200">
                        <div className="space-y-3">
                            <div className="flex justify-between items-center">
                                <span className="text-sm font-medium">Minimum Delay:</span>
                                <span className="font-bold text-orange-600">
                                    {trustData?.timelockDelayFormatted || "None"}
                                </span>
                            </div>

                            <div className="flex justify-between items-center">
                                <span className="text-sm">Pending Operations:</span>
                                <span className={`font-medium ${trustData?.hasPendingOperations ? "text-orange-600" : "text-green-600"}`}>
                                    {trustData?.pendingOperations || 0}
                                </span>
                            </div>

                            <div className="text-sm text-gray-600">
                                {trustData?.governanceProtected ? (
                                    <span>✅ Critical changes require time delay for community review</span>
                                ) : (
                                    <span>⚠️ No timelock protection detected</span>
                                )}
                            </div>
                        </div>
                    </div>
                </div>

                {/* Trust Level Assessment */}
                <div className={`p-4 rounded-lg border ${trustLevelStyle.bg} ${trustLevelStyle.border}`}>
                    <h4 className={`font-semibold ${trustLevelStyle.color} mb-3`}>📊 Trust Assessment</h4>
                    <div className="space-y-3">
                        <div className="flex justify-between items-center">
                            <span className="text-sm font-medium">Trust Level:</span>
                            <span className={`font-bold ${trustLevelStyle.color}`}>
                                {trustData?.trustLevel || "Very Low"}
                            </span>
                        </div>

                        <div className="flex justify-between items-center">
                            <span className="text-sm">Security Score:</span>
                            <span className={`font-medium ${trustLevelStyle.color}`}>
                                {trustData?.securityScore || 0}/100
                            </span>
                        </div>

                        {/* Security Score Progress Bar */}
                        <div className="w-full bg-gray-200 rounded-full h-2">
                            <div
                                className={`h-2 rounded-full transition-all duration-300 ${(trustData?.securityScore || 0) >= 80 ? "bg-green-600" :
                                        (trustData?.securityScore || 0) >= 60 ? "bg-blue-600" :
                                            (trustData?.securityScore || 0) >= 40 ? "bg-yellow-600" :
                                                (trustData?.securityScore || 0) >= 20 ? "bg-orange-600" : "bg-red-600"
                                    }`}
                                style={{ width: `${Math.min(trustData?.securityScore || 0, 100)}%` }}
                            ></div>
                        </div>
                    </div>
                </div>

                {/* Security Insights */}
                <div className="p-4 bg-gradient-to-r from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                    <h4 className="font-semibold text-indigo-800 mb-3">💡 Security Insights</h4>
                    <div className="space-y-2 text-sm">
                        {trustData?.multiSigProtected && (
                            <div className="flex items-center">
                                <span className="text-green-600 mr-2">✅</span>
                                <span>MultiSig wallets provide protection against single points of failure</span>
                            </div>
                        )}

                        {trustData?.liquiditySecured && (
                            <div className="flex items-center">
                                <span className="text-blue-600 mr-2">🔒</span>
                                <span>LP tokens are locked, preventing rug pulls and ensuring liquidity stability</span>
                            </div>
                        )}

                        {trustData?.governanceProtected && (
                            <div className="flex items-center">
                                <span className="text-purple-600 mr-2">⏰</span>
                                <span>Timelock delays provide community time to review critical changes</span>
                            </div>
                        )}

                        {!trustData?.multiSigProtected && (
                            <div className="flex items-center">
                                <span className="text-orange-600 mr-2">⚠️</span>
                                <span>Consider implementing MultiSig protection for enhanced security</span>
                            </div>
                        )}

                        {!trustData?.liquiditySecured && (
                            <div className="flex items-center">
                                <span className="text-red-600 mr-2">🔓</span>
                                <span>LP tokens are not locked - liquidity could be removed at any time</span>
                            </div>
                        )}
                    </div>
                </div>

                {/* Action Buttons */}
                <div className="space-y-3">
                    <div className="grid grid-cols-2 gap-3">
                        <button className="p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors">
                            📋 View MultiSig Details
                        </button>
                        <button className="p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                            🔍 Check LP Lock Status
                        </button>
                    </div>

                    <button className="w-full p-3 bg-indigo-600 text-white rounded-lg hover:bg-indigo-700 transition-colors">
                        📊 Download Security Report
                    </button>
                </div>

                {/* Educational Note */}
                <div className="p-3 bg-gray-50 rounded-lg border border-gray-200">
                    <h4 className="font-semibold text-gray-800 mb-2">💡 About Trust & Security</h4>
                    <div className="text-sm text-gray-700 space-y-1">
                        <div>• <strong>MultiSig:</strong> Requires multiple signatures for critical operations</div>
                        <div>• <strong>LP Locking:</strong> Prevents liquidity removal and rug pulls</div>
                        <div>• <strong>Timelock:</strong> Delays critical changes for community review</div>
                        <div>• <strong>Security Score:</strong> Composite metric based on all protection mechanisms</div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
