"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useDAOProposals } from "~~/hooks/memer/useDAOProposals";
import { useDAOStats } from "~~/hooks/memer/useDAOStats";

export const ActiveProposalsPanel: React.FC = () => {
    const { address } = useAccount();
    const { data: proposalsData, isLoading: proposalsLoading, error: proposalsError } = useDAOProposals();
    const { data: daoStats, isLoading: daoLoading } = useDAOStats();

    const isLoading = proposalsLoading || daoLoading;

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view DAO proposals"
                feature="DAO Proposals"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading proposals..." />;
    }

    if (proposalsError) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Proposals Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load proposals. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatTimeRemaining = (seconds: number) => {
        if (seconds <= 0) return "Ended";

        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));
        const minutes = Math.floor((seconds % (60 * 60)) / 60);

        if (days > 0) return `${days}d ${hours}h remaining`;
        if (hours > 0) return `${hours}h ${minutes}m remaining`;
        return `${minutes}m remaining`;
    };

    const formatDate = (timestamp: number) => {
        return new Date(timestamp * 1000).toLocaleDateString('en-US', {
            month: 'short',
            day: 'numeric',
            year: 'numeric',
            hour: '2-digit',
            minute: '2-digit'
        });
    };

    const getStatusColor = (status: string) => {
        switch (status) {
            case "active": return "bg-green-100 text-green-800 border-green-200";
            case "upcoming": return "bg-blue-100 text-blue-800 border-blue-200";
            case "ended": return "bg-gray-100 text-gray-800 border-gray-200";
            case "executed": return "bg-purple-100 text-purple-800 border-purple-200";
            case "cancelled": return "bg-red-100 text-red-800 border-red-200";
            default: return "bg-gray-100 text-gray-800 border-gray-200";
        }
    };

    const getStatusIcon = (status: string) => {
        switch (status) {
            case "active": return "🟢";
            case "upcoming": return "🔵";
            case "ended": return "⚪";
            case "executed": return "✅";
            case "cancelled": return "❌";
            default: return "⚪";
        }
    };

    const calculateVotePercentage = (votesFor: string, votesAgainst: string) => {
        const forNum = parseFloat(votesFor);
        const againstNum = parseFloat(votesAgainst);
        const total = forNum + againstNum;

        if (total === 0) return { forPercent: 0, againstPercent: 0 };

        return {
            forPercent: (forNum / total) * 100,
            againstPercent: (againstNum / total) * 100
        };
    };

    const activeProposals = proposalsData?.activeProposals || [];
    const upcomingProposals = proposalsData?.upcomingProposals || [];
    const allProposals = proposalsData?.proposals || [];

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🗳️ DAO Proposals</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Proposals Overview */}
                <div className="grid grid-cols-3 gap-4">
                    <div className="p-3 bg-green-50 rounded-lg text-center border border-green-200">
                        <div className="text-2xl font-bold text-green-600">
                            {activeProposals.length}
                        </div>
                        <div className="text-xs text-green-800">Active</div>
                    </div>
                    <div className="p-3 bg-blue-50 rounded-lg text-center border border-blue-200">
                        <div className="text-2xl font-bold text-blue-600">
                            {upcomingProposals.length}
                        </div>
                        <div className="text-xs text-blue-800">Upcoming</div>
                    </div>
                    <div className="p-3 bg-purple-50 rounded-lg text-center border border-purple-200">
                        <div className="text-2xl font-bold text-purple-600">
                            {proposalsData?.totalCount || 0}
                        </div>
                        <div className="text-xs text-purple-800">Total</div>
                    </div>
                </div>

                {/* Voting Eligibility Status */}
                {!daoStats?.canVote && (
                    <div className="p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                        <div className="flex items-center">
                            <span className="text-yellow-600 mr-2">⚠️</span>
                            <div>
                                <div className="font-semibold text-yellow-800">Cannot Vote</div>
                                <div className="text-sm text-yellow-700">
                                    {!daoStats?.meetsMinimum
                                        ? `Need ${daoStats?.minimumBalanceFormatted} MEMER minimum`
                                        : "Human verification required"
                                    }
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Active Proposals */}
                {activeProposals.length > 0 && (
                    <div>
                        <h4 className="font-semibold text-memer-dark mb-3">🟢 Active Proposals</h4>
                        <div className="space-y-4">
                            {activeProposals.map((proposal) => {
                                if (!proposal) return null;

                                const { forPercent, againstPercent } = calculateVotePercentage(
                                    proposal.votesFor,
                                    proposal.votesAgainst
                                );

                                return (
                                    <div key={proposal.id} className="p-4 border border-green-200 rounded-lg bg-green-50">
                                        <div className="flex justify-between items-start mb-3">
                                            <div className="flex-1">
                                                <div className="flex items-center mb-2">
                                                    <span className={`px-2 py-1 text-xs rounded border ${getStatusColor(proposal.status)}`}>
                                                        {getStatusIcon(proposal.status)} {proposal.status.toUpperCase()}
                                                    </span>
                                                    <span className="ml-2 text-sm text-gray-600">
                                                        Proposal #{proposal.id}
                                                    </span>
                                                </div>
                                                <div className="text-sm font-medium text-gray-800 mb-1">
                                                    Charity: {proposal.charityAddress.slice(0, 6)}...{proposal.charityAddress.slice(-4)}
                                                </div>
                                                <div className="text-xs text-gray-600">
                                                    IPFS: {proposal.ipfsHash.slice(0, 12)}...
                                                </div>
                                            </div>
                                            <div className="text-right text-sm">
                                                <div className="font-medium text-green-700">
                                                    {formatTimeRemaining(proposal.timeRemaining)}
                                                </div>
                                                <div className="text-xs text-gray-500">
                                                    Ends: {formatDate(proposal.endTime)}
                                                </div>
                                            </div>
                                        </div>

                                        {/* Vote Progress */}
                                        <div className="space-y-2">
                                            <div className="flex justify-between text-sm">
                                                <span>Votes For: {parseFloat(proposal.votesFor).toFixed(2)}</span>
                                                <span>Votes Against: {parseFloat(proposal.votesAgainst).toFixed(2)}</span>
                                            </div>
                                            <div className="w-full bg-gray-200 rounded-full h-2">
                                                <div className="flex h-2 rounded-full overflow-hidden">
                                                    <div
                                                        className="bg-green-500"
                                                        style={{ width: `${forPercent}%` }}
                                                    ></div>
                                                    <div
                                                        className="bg-red-500"
                                                        style={{ width: `${againstPercent}%` }}
                                                    ></div>
                                                </div>
                                            </div>
                                            <div className="flex justify-between text-xs text-gray-500">
                                                <span>{forPercent.toFixed(1)}% For</span>
                                                <span>{againstPercent.toFixed(1)}% Against</span>
                                            </div>
                                        </div>

                                        {/* Quorum Status */}
                                        <div className="mt-3 flex justify-between items-center">
                                            <div className="text-sm">
                                                <span className={`px-2 py-1 text-xs rounded ${proposal.quorumMet
                                                    ? "bg-green-100 text-green-800"
                                                    : "bg-yellow-100 text-yellow-800"
                                                    }`}>
                                                    {proposal.quorumMet ? "✅ Quorum Met" : "⚠️ Needs Quorum"}
                                                </span>
                                                <span className="ml-2 text-xs text-gray-600">
                                                    {proposal.totalVotes} / {proposal.quorumRequired} required
                                                </span>
                                            </div>

                                            {daoStats?.canVote && (
                                                <div className="flex space-x-2">
                                                    <button className="px-3 py-1 bg-green-600 text-white text-xs rounded hover:bg-green-700 transition-colors">
                                                        Vote For
                                                    </button>
                                                    <button className="px-3 py-1 bg-red-600 text-white text-xs rounded hover:bg-red-700 transition-colors">
                                                        Vote Against
                                                    </button>
                                                </div>
                                            )}
                                        </div>
                                    </div>
                                );
                            })}
                        </div>
                    </div>
                )}

                {/* Upcoming Proposals */}
                {upcomingProposals.length > 0 && (
                    <div>
                        <h4 className="font-semibold text-memer-dark mb-3">🔵 Upcoming Proposals</h4>
                        <div className="space-y-3">
                            {upcomingProposals.map((proposal) => {
                                if (!proposal) return null;
                                return (
                                    <div key={proposal.id} className="p-3 border border-blue-200 rounded-lg bg-blue-50">
                                        <div className="flex justify-between items-center">
                                            <div>
                                                <div className="flex items-center mb-1">
                                                    <span className={`px-2 py-1 text-xs rounded border ${getStatusColor(proposal.status)}`}>
                                                        {getStatusIcon(proposal.status)} {proposal.status.toUpperCase()}
                                                    </span>
                                                    <span className="ml-2 text-sm text-gray-600">
                                                        Proposal #{proposal.id}
                                                    </span>
                                                </div>
                                                <div className="text-sm text-gray-700">
                                                    Charity: {proposal.charityAddress.slice(0, 6)}...{proposal.charityAddress.slice(-4)}
                                                </div>
                                            </div>
                                            <div className="text-right text-sm">
                                                <div className="font-medium text-blue-700">
                                                    Starts: {formatDate(proposal.startTime)}
                                                </div>
                                            </div>
                                        </div>
                                    </div>
                                );
                            })}
                        </div>
                    </div>
                )}

                {/* Recent Proposals (if no active/upcoming) */}
                {activeProposals.length === 0 && upcomingProposals.length === 0 && allProposals.length > 0 && (
                    <div>
                        <h4 className="font-semibold text-memer-dark mb-3">📋 Recent Proposals</h4>
                        <div className="space-y-3">
                            {allProposals.slice(0, 3).map((proposal) => {
                                if (!proposal) return null;
                                return (
                                    <div key={proposal.id} className="p-3 border border-gray-200 rounded-lg bg-gray-50">
                                        <div className="flex justify-between items-center">
                                            <div>
                                                <div className="flex items-center mb-1">
                                                    <span className={`px-2 py-1 text-xs rounded border ${getStatusColor(proposal.status)}`}>
                                                        {getStatusIcon(proposal.status)} {proposal.status.toUpperCase()}
                                                    </span>
                                                    <span className="ml-2 text-sm text-gray-600">
                                                        Proposal #{proposal.id}
                                                    </span>
                                                </div>
                                                <div className="text-sm text-gray-700">
                                                    Charity: {proposal.charityAddress.slice(0, 6)}...{proposal.charityAddress.slice(-4)}
                                                </div>
                                            </div>
                                            <div className="text-right text-sm text-gray-600">
                                                {proposal.status === "executed" ? "✅ Executed" :
                                                    proposal.status === "cancelled" ? "❌ Cancelled" :
                                                        "Ended"}
                                            </div>
                                        </div>
                                    </div>
                                );
                            })}
                        </div>
                    </div>
                )}

                {/* No Proposals */}
                {allProposals.length === 0 && (
                    <div className="text-center p-8 bg-gray-50 rounded-lg">
                        <div className="text-4xl mb-4">🗳️</div>
                        <div className="text-lg font-medium text-gray-700 mb-2">No Proposals Yet</div>
                        <div className="text-sm text-gray-500 mb-4">
                            Be the first to create a charity proposal for the DAO to vote on.
                        </div>
                        {daoStats?.canVote && (
                            <button className="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                                Create First Proposal
                            </button>
                        )}
                    </div>
                )}

                {/* Action Buttons */}
                <div className="flex space-x-3">
                    <button className="flex-1 p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors">
                        View All Proposals
                    </button>
                    {daoStats?.canVote && (
                        <button className="flex-1 p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                            Create Proposal
                        </button>
                    )}
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
