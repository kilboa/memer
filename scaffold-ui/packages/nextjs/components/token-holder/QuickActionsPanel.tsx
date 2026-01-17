"use client";

import React from "react";
import { useAccount } from "wagmi";
import { useRouter } from "next/navigation";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";
import { MemerActionButton } from "../ui/MemerButton";
import { MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { ComingSoonButton } from "../ui/ComingSoonWrapper";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";

export const QuickActionsPanel: React.FC = () => {
    const { address } = useAccount();
    const router = useRouter();
    const { data: tierInfo } = useTierInfo();

    if (!address) {
        return (
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>Quick Actions</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerConnectPrompt
                        message="Connect wallet to access trading and governance features"
                        feature="Quick Actions"
                    />
                </MemerCardBody>
            </MemerCard>
        );
    }

    const actions = [
        {
            label: "💱 Trade $MEMER",
            description: "Bridge ETH and trade on DEXs",
            onClick: () => router.push("/token-holder/trading"),
            disabled: !tierInfo,
            disabledReason: "Loading tier information...",
        },
        {
            label: "❤️ Make An Impact",
            description: "Support verified charities",
            onClick: () => router.push("/token-holder/charity"),
            disabled: !address,
            disabledReason: "Wallet not connected",
        },
        {
            label: "🗳️ Vote on Proposal",
            description: "Participate in DAO governance",
            onClick: () => router.push("/token-holder/dao"),
            disabled: !tierInfo?.humanVerified,
            disabledReason: "Human verification required",
        },
        {
            label: "🔧 DEX and Market Tools",
            description: "DEX tools, market links, and more",
            onClick: () => router.push("/token-holder/advanced"),
            disabled: false,
            disabledReason: "",
        },
    ];

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>Quick Actions</MemerH3>
            </MemerCardHeader>
            <MemerCardBody>
                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                    {actions.map((action, index) => {
                        // Determine if this action should have coming soon treatment
                        const isComingSoon = action.label.includes("Make Donation") || action.label.includes("Vote on Proposal");

                        return (
                            <div key={index} className="relative">
                                {isComingSoon ? (
                                    <ComingSoonButton
                                        message={action.label.includes("Make Donation") ? "Charity Phase - Coming Soon" : "DAO Phase - Coming Soon"}
                                        opacity={0.5}
                                    >
                                        <MemerActionButton
                                            action={action.label}
                                            onClick={action.onClick}
                                            disabled={true}
                                        />
                                    </ComingSoonButton>
                                ) : (
                                    <MemerActionButton
                                        action={action.label}
                                        onClick={action.onClick}
                                        disabled={action.disabled}
                                    />
                                )}
                                <p className="text-xs text-memer-gray mt-2 text-center">
                                    {isComingSoon
                                        ? (action.label.includes("Make Donation") ? "Charity features coming in Phase 2" : "DAO governance coming in Phase 2")
                                        : (action.disabled && action.disabledReason
                                            ? action.disabledReason
                                            : action.description
                                        )
                                    }
                                </p>
                            </div>
                        );
                    })}
                </div>

                {/* Progressive Feature Unlock Info */}
                <div className="mt-6 p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-20">
                    <h4 className="font-semibold text-memer-dark mb-2">🔓 Feature Unlock Status</h4>
                    <div className="space-y-2 text-sm">
                        <div className="flex items-center justify-between">
                            <span>Trading Access:</span>
                            <span className={tierInfo ? "text-green-600" : "text-yellow-600"}>
                                {tierInfo ? "✅ Available" : "⏳ Loading..."}
                            </span>
                        </div>
                        <div className="flex items-center justify-between">
                            <span>DAO Voting:</span>
                            <span className={tierInfo?.humanVerified ? "text-green-600" : "text-red-600"}>
                                {tierInfo?.humanVerified ? "✅ Verified" : "❌ Verification Required"}
                            </span>
                        </div>
                        <div className="flex items-center justify-between">
                            <span>Current Tier:</span>
                            <span className="text-memer-gold font-medium">
                                {tierInfo?.tierName || "🛒 Retail"}
                            </span>
                        </div>
                    </div>
                    {!tierInfo?.humanVerified && (
                        <div className="mt-3 p-2 bg-blue-50 rounded border border-blue-200">
                            <p className="text-xs text-blue-700">
                                💡 <strong>Tip:</strong> Complete human verification to unlock DAO voting and enhanced features.
                            </p>
                        </div>
                    )}
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
