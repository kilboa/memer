"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useDAOStats } from "~~/hooks/memer/useDAOStats";
import { useMemerBalance } from "~~/hooks/memer/useMemerBalance";

export const VotingPowerCard: React.FC = () => {
    const { address } = useAccount();
    const { data: daoStats, isLoading: daoLoading, error: daoError } = useDAOStats();
    const { data: balanceData, isLoading: balanceLoading } = useMemerBalance();

    const isLoading = daoLoading || balanceLoading;

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view your voting power"
                feature="DAO Voting Power"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading voting power..." />;
    }

    if (daoError) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Voting Power Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load voting power data. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const getVotingStatusColor = () => {
        if (!daoStats?.canVote) return "border-red-200 bg-red-50";
        if (daoStats?.isHumanVerified) return "border-green-200 bg-green-50";
        return "border-yellow-200 bg-yellow-50";
    };

    const getVotingStatusIcon = () => {
        if (!daoStats?.canVote) return "❌";
        if (daoStats?.isHumanVerified) return "✅";
        return "⚠️";
    };

    const getVotingStatusMessage = () => {
        if (!daoStats?.meetsMinimum) {
            return `Need ${daoStats?.minimumBalanceFormatted} MEMER minimum to vote`;
        }
        if (!daoStats?.isHumanVerified) {
            return "Human verification required for voting";
        }
        if (daoStats?.canVote) {
            return "You can vote on DAO proposals";
        }
        return "Checking voting eligibility...";
    };

    const formatVotingPower = (power: string) => {
        const powerNum = parseFloat(power);
        if (powerNum === 0) return "0";
        if (powerNum < 0.01) return "<0.01";
        return powerNum.toFixed(2);
    };

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🗳️ Voting Power</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Voting Status */}
                <div className={`p-4 rounded-lg border ${getVotingStatusColor()}`}>
                    <div className="flex items-center justify-between">
                        <div>
                            <div className="font-semibold flex items-center">
                                <span className="mr-2">{getVotingStatusIcon()}</span>
                                {daoStats?.canVote ? "Eligible to Vote" : "Not Eligible"}
                            </div>
                            <div className="text-sm text-gray-600 mt-1">
                                {getVotingStatusMessage()}
                            </div>
                        </div>
                    </div>
                </div>

                {/* Current Voting Power */}
                <div className="text-center p-4 bg-gradient-to-r from-purple-50 to-blue-50 rounded-lg border border-purple-200">
                    <div className="text-sm text-purple-700 mb-1">Your Voting Power</div>
                    <div className="text-3xl font-bold text-purple-900 mb-2">
                        {formatVotingPower(daoStats?.userVotingPower || "0")}
                    </div>
                    <div className="text-sm text-purple-600">
                        {daoStats?.votingPowerPercentage ?
                            `${daoStats.votingPowerPercentage.toFixed(3)}% of total` :
                            "0% of total"
                        }
                    </div>
                </div>

                {/* Balance Requirements */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">💰 Balance Requirements</h4>
                    <div className="space-y-3">
                        <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                            <span className="text-sm font-medium">Your Balance</span>
                            <div className="text-right">
                                <div className="font-bold text-memer-gold">
                                    {daoStats?.userBalanceFormatted || "0"} MEMER
                                </div>
                                <div className="text-xs text-gray-500">
                                    ${balanceData?.usdValue || "0.00"} USD
                                </div>
                            </div>
                        </div>

                        <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                            <span className="text-sm font-medium">Minimum Required</span>
                            <div className="text-right">
                                <div className="font-bold text-gray-700">
                                    {daoStats?.minimumBalanceFormatted || "0"} MEMER
                                </div>
                                <div className="text-xs text-gray-500">
                                    For DAO participation
                                </div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Human Verification Status */}
                <div className={`p-4 rounded-lg border ${daoStats?.isHumanVerified
                    ? "bg-green-50 border-green-200"
                    : "bg-yellow-50 border-yellow-200"
                    }`}>
                    <div className="flex items-center justify-between">
                        <div>
                            <div className="font-semibold text-sm">
                                {daoStats?.isHumanVerified ? "✅ Human Verified" : "⚠️ Verification Required"}
                            </div>
                            <div className="text-xs text-gray-600 mt-1">
                                {daoStats?.isHumanVerified
                                    ? "You can participate in DAO governance"
                                    : "Complete Gitcoin Passport verification to vote"
                                }
                            </div>
                        </div>
                        {!daoStats?.isHumanVerified && (
                            <button className="px-3 py-1 bg-yellow-600 text-white text-xs rounded hover:bg-yellow-700 transition-colors">
                                Verify Now
                            </button>
                        )}
                    </div>
                </div>

                {/* Voting Power Calculation */}
                <div className="p-4 bg-gray-50 rounded-lg">
                    <h4 className="font-semibold text-memer-dark mb-3">🧮 Power Calculation</h4>
                    <div className="text-sm space-y-2">
                        <div className="flex justify-between">
                            <span>Base Power:</span>
                            <span className="font-mono">MEMER Balance</span>
                        </div>
                        <div className="flex justify-between">
                            <span>Human Multiplier:</span>
                            <span className="font-mono">{daoStats?.isHumanVerified ? "1.0x" : "0.0x"}</span>
                        </div>
                        <div className="flex justify-between">
                            <span>Minimum Threshold:</span>
                            <span className="font-mono">{daoStats?.meetsMinimum ? "✅ Met" : "❌ Not Met"}</span>
                        </div>
                        <div className="border-t pt-2 mt-2">
                            <div className="flex justify-between font-medium">
                                <span>Final Power:</span>
                                <span className="font-mono">{formatVotingPower(daoStats?.userVotingPower || "0")}</span>
                            </div>
                        </div>
                    </div>
                </div>

                {/* DAO Statistics */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">📊 DAO Statistics</h4>
                    <div className="grid grid-cols-2 gap-3">
                        <div className="p-3 bg-blue-50 rounded-lg text-center">
                            <div className="text-lg font-bold text-blue-600">
                                {daoStats?.totalUsers || 0}
                            </div>
                            <div className="text-xs text-blue-800">Total Members</div>
                        </div>
                        <div className="p-3 bg-purple-50 rounded-lg text-center">
                            <div className="text-lg font-bold text-purple-600">
                                {daoStats?.minimumBalanceFormatted || "0"}
                            </div>
                            <div className="text-xs text-purple-800">Min. Balance</div>
                        </div>
                    </div>
                </div>

                {/* Action Buttons */}
                {daoStats?.canVote ? (
                    <div className="space-y-2">
                        <button className="w-full p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                            View Active Proposals
                        </button>
                        <button className="w-full p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors">
                            Create New Proposal
                        </button>
                    </div>
                ) : (
                    <div className="p-4 bg-gray-100 rounded-lg text-center">
                        <div className="text-sm text-gray-600 mb-2">
                            {!daoStats?.meetsMinimum ? "Increase your MEMER balance" : "Complete human verification"}
                        </div>
                        <div className="text-xs text-gray-500">
                            to participate in DAO governance
                        </div>
                    </div>
                )}
            </MemerCardBody>
        </MemerCard>
    );
};
