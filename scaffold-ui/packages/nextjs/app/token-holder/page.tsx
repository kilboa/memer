"use client";

import React from "react";
import Link from "next/link";
import { MemerH1, MemerH2, MemerBodyLarge, MemerAccentLine } from "~~/components/ui/Typography";
import { MemerFeatureCard } from "~~/components/ui/MemerCard";
import { WalletSummaryCard } from "~~/components/token-holder/WalletSummaryCard";
import { WalletTierDashboard } from "~~/components/token-holder/WalletTierDashboard";
import { QuickActionsPanel } from "~~/components/token-holder/QuickActionsPanel";
import { RecentActivityFeed } from "~~/components/token-holder/RecentActivityFeed";
import GitcoinVerification from "~~/components/human-verification/GitcoinVerification";
import DisclaimerDialog from "~~/components/ui/DisclaimerDialog";
import { ComingSoonSection } from "~~/components/ui/ComingSoonWrapper";

// Overview Dashboard - Mobile-first design
const TokenHolderPage = () => {
    return (
        <>
            <DisclaimerDialog />
            <div className="flex flex-col py-4 md:py-8 px-4 gap-6 w-full max-w-4xl mx-auto">
                {/* Header Section - Landing-UI inspired */}
                <div className="bg-memer-gold-light rounded-memer-card p-6 text-center">
                    <MemerH1 className="text-2xl md:text-4xl lg:text-5xl mb-4">
                        💼 Your Wallet Overview
                    </MemerH1>
                    <MemerAccentLine className="mb-4" />
                    <MemerBodyLarge className="text-base md:text-lg max-w-3xl mx-auto">
                        Welcome to the MEMER 么么儿 ecosystem. Your complete portfolio and governance hub for
                        building global mutual aid networks.
                    </MemerBodyLarge>
                </div>

                {/* Wallet Summary Cards - Mobile-first grid */}
                <section className="space-y-4">
                    <h2 className="text-xl md:text-2xl font-bold text-memer-dark">Wallet Summary</h2>
                    <WalletSummaryCard />
                </section>

                {/* Comprehensive Tier Dashboard */}
                <section className="space-y-4">
                    <h2 className="text-xl md:text-2xl font-bold text-memer-dark">Tier Management Dashboard</h2>
                    <WalletTierDashboard />
                </section>

                {/* Quick Actions Panel */}
                <section className="space-y-4">
                    <QuickActionsPanel />
                </section>

                {/* Two Column Layout for larger screens */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    {/* Recent Activity Feed */}
                    <section>
                        <RecentActivityFeed />
                    </section>

                    {/* Human Verification Section */}
                    <section>
                        <ComingSoonSection
                            message="Human Verification - Coming Soon"
                            opacity={0.7}
                        >
                            <GitcoinVerification />
                        </ComingSoonSection>
                    </section>
                </div>

                {/* Educational Content Section - Landing-UI ProductSection inspired */}
                <section className="mt-8">
                    <MemerH2 className="text-center mb-8">
                        🎓 Get Started with MEMER 么么儿
                    </MemerH2>
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
                        <Link href="/token-holder/trading-tiers">
                            <MemerFeatureCard
                                title="Trading Tiers"
                                description="Progress through Retail → Verified → Institutional tiers to unlock higher trading limits and exclusive features."
                                icon={
                                    <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                        <path d="M16,6L18.29,8.29L13.41,13.17L9.41,9.17L2,16.59L3.41,18L9.41,12L13.41,16L19.71,9.71L22,12V6H16Z" />
                                    </svg>
                                }
                                iconColor="gold"
                            />
                        </Link>
                        <Link href="/token-holder/dao">
                            <MemerFeatureCard
                                title="DAO Governance"
                                description="Participate in charity selection and ecosystem decisions. Human verification required for voting power."
                                icon={
                                    <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                        <path d="M19 3H5C3.9 3 3 3.9 3 5V19C3 20.1 3.9 21 5 21H19C20.1 21 21 20.1 21 19V5C21 3.9 20.1 3 19 3M7 7H17V9H7V7M7 11H17V13H7V11M7 15H14V17H7V15Z" />
                                    </svg>
                                }
                                iconColor="blue"
                            />
                        </Link>
                        <Link href="/token-holder/charity">
                            <MemerFeatureCard
                                title="Mutual Aid & Philanthropy"
                                description="Support verified charities with automatic donation matching from the community vault and transparent tracking."
                                icon={
                                    <svg className="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                                        <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" />
                                    </svg>
                                }
                                iconColor="red"
                            />
                        </Link>
                    </div>
                </section>
            </div>
        </>
    );
};

export default TokenHolderPage;
