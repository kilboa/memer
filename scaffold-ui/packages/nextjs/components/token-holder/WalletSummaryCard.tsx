"use client";

import React from "react";
import Image from "next/image";
import { useAccount } from "wagmi";
import { MemerStatsCard } from "../ui/MemerCard";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { ComingSoonCard } from "../ui/ComingSoonWrapper";
import { useMemerBalance } from "~~/hooks/memer/useMemerBalance";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";
import { useVotingPower } from "~~/hooks/memer/useVotingPower";
import { useDonationStats } from "~~/hooks/memer/useDonationStats";

export const WalletSummaryCard: React.FC = () => {
    const { address } = useAccount();
    const { data: balance, isLoading: balanceLoading, error: balanceError } = useMemerBalance();
    const { data: tierInfo, isLoading: tierLoading } = useTierInfo();
    const { data: votingPower, isLoading: votingLoading } = useVotingPower();
    const { data: donationStats, isLoading: donationLoading } = useDonationStats();

    if (!address) {
        return (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
                <MemerConnectPrompt
                    message="Connect your wallet to view your MEMER portfolio"
                    feature="Portfolio Overview"
                />
                <MemerConnectPrompt
                    message="Connect your wallet to view your tier status"
                    feature="Tier Information"
                />
                <MemerConnectPrompt
                    message="Connect your wallet to view your voting power"
                    feature="DAO Governance"
                />
                <MemerConnectPrompt
                    message="Connect your wallet to view your charity impact"
                    feature="Charity Donations"
                />
            </div>
        );
    }

    return (
        <div className="space-y-3">
            {/* First Row: Balance Cards (MEMER & ETH) - 2 columns */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-3 md:gap-4">
                {/* MEMER Balance Card */}
                {balanceLoading ? (
                    <MemerLoadingCard title="Loading balance..." />
                ) : (
                    <MemerStatsCard
                        title="MEMER Balance"
                        value={`${parseFloat(balance?.tokens || "0").toLocaleString(undefined, { minimumFractionDigits: 5, maximumFractionDigits: 5 })}`}
                        subtitle={`~$${parseFloat(balance?.usdValue || "0").toFixed(2)} USD`}
                        icon={
                            <Image
                                src="/favicon copy.png"
                                alt="MEMER"
                                width={32}
                                height={32}
                            />
                        }
                    />
                )}

                {/* ETH Balance Card */}
                {balanceLoading ? (
                    <MemerLoadingCard title="Loading ETH balance..." />
                ) : (
                    <MemerStatsCard
                        title="ETH Balance"
                        value={`${parseFloat(balance?.ethBalance || "0").toLocaleString(undefined, { minimumFractionDigits: 11, maximumFractionDigits: 11 })}`}
                        subtitle={`~$${parseFloat(balance?.ethUsdValue || "0").toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })} USD`}
                        icon={
                            <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                <path d="M11.944 17.97L4.58 13.62 11.943 24l7.37-10.38-7.372 4.35h.003zM12.056 0L4.69 12.223l7.365 4.354 7.365-4.35L12.056 0z" />
                            </svg>
                        }
                    />
                )}
            </div>

            {/* Second Row: Info Cards (Tier, Voting, Charity) - 3 columns */}
            <div className="grid grid-cols-1 md:grid-cols-3 gap-3 md:gap-4">
                {/* Current Tier Card */}
                {tierLoading ? (
                    <MemerLoadingCard title="Loading tier..." />
                ) : (
                    <MemerStatsCard
                        title="Current Tier"
                        value={tierInfo?.tierName || "🛒 Retail"}
                        subtitle={`Tier ${tierInfo?.currentTier || 0} of 2`}
                        icon={
                            <div className="text-2xl">
                                {tierInfo?.currentTier === 0 && "🛒"}
                                {tierInfo?.currentTier === 1 && "💼"}
                                {tierInfo?.currentTier === 2 && "🏯"}
                            </div>
                        }
                    />
                )}

                {/* Voting Power Card */}
                <ComingSoonCard
                    message="DAO Governance - Coming Soon"
                >
                    {votingLoading ? (
                        <MemerLoadingCard title="Loading voting power..." />
                    ) : (
                        <MemerStatsCard
                            title="Voting Power"
                            value={parseFloat(votingPower?.power || "0").toLocaleString()}
                            subtitle={votingPower?.humanVerified ? "✅ Verified Human" : "❌ Unverified"}
                            trend={votingPower?.humanVerified ? "up" : "neutral"}
                            icon={
                                <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                    <path d="M19 3H5c-1.1 0-2 .9-2 2v14c0 1.1.9 2 2 2h14c1.1 0 2-.9 2-2V5c0-1.1-.9-2-2-2zm-5 14H7v-2h7v2zm3-4H7v-2h10v2zm0-4H7V7h10v2z" />
                                </svg>
                            }
                        />
                    )}
                </ComingSoonCard>

                {/* Charity Impact Card */}
                <ComingSoonCard
                    message="Charity Donations - Coming Soon"
                >
                    {donationLoading ? (
                        <MemerLoadingCard title="Loading charity stats..." />
                    ) : (
                        <MemerStatsCard
                            title="Charity Impact"
                            value={`$${parseFloat(donationStats?.totalDonated || "0").toFixed(2)}`}
                            subtitle={`${donationStats?.charitiesSupported || 0} charities supported`}
                            trend="up"
                            icon={
                                <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                    <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" />
                                </svg>
                            }
                        />
                    )}
                </ComingSoonCard>
            </div>

            {/* Global Wallet Limit Info */}
            <div className="p-3 bg-gray-50 rounded-lg border border-gray-200 text-xs text-gray-600 text-center">
                <strong>Global Wallet Limit:</strong> 10,000,000 MEMER. To combat bad actor trading and market manipulation we set a global limit to individual wallets.
            </div>
        </div>
    );
};
