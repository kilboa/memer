"use client";

import React from "react";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { ComingSoonSection } from "../ui/ComingSoonWrapper";

const governanceActions = [
    {
        title: "Contract Upgrades",
        icon: "⬆️",
        description: "Changes to proxy implementations for MemerFeatures, MemerController, MemerUSDTierManager",
        example: "Proposed: Upgrade MemerController to new implementation",
    },
    {
        title: "Pause/Unpause",
        icon: "⏸️",
        description: "Emergency circuit-breaker to halt transfers during critical exploits",
        example: "Proposed: pause() on MemerCore",
    },
    {
        title: "Blacklist Management",
        icon: "⛔",
        description: "Add or remove addresses from blacklist for exploit/abuse defense with recorded reasons",
        example: "Proposed: Add address to blacklist with reason 'exploit mitigation'",
    },
    {
        title: "Parameter Adjustments",
        icon: "⚙️",
        description: "Update tier limits, charity fees, whitelist addresses, or feature flags",
        example: "Proposed: setCharityFeePercentage(5) to enable 5% charity fee",
    },
    {
        title: "LP Unlock Operations",
        icon: "🔓",
        description: "Release scheduled liquidity tokens from LPTokenLocker per unlock schedule",
        example: "Proposed: withdrawLiquidity() from LPTokenLocker",
    },
];

export const GovernanceActivityCard: React.FC = () => {
    return (
        <ComingSoonSection message="Live governance tracking via subgraph & webhooks coming soon" opacity={0.5}>
            <MemerCard>
                <MemerCardHeader>
                    <MemerH3>📋 Governance Activity Feed</MemerH3>
                </MemerCardHeader>
                <MemerCardBody className="space-y-4">
                    <MemerBody className="mb-4">
                        Track all proposed and executed timelock operations in real-time:
                    </MemerBody>

                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                        {governanceActions.map((action, idx) => (
                            <div
                                key={idx}
                                className="p-4 bg-white rounded-lg shadow-sm border border-gray-200"
                            >
                                <h3 className="font-semibold text-memer-dark mb-2">
                                    {action.icon} {action.title}
                                </h3>
                                <p className="text-sm text-gray-600 mb-3">{action.description}</p>
                                <div className="bg-memer-gold bg-opacity-10 border border-memer-gold border-opacity-20 rounded p-2 text-xs font-mono text-memer-dark">
                                    {action.example}
                                </div>
                            </div>
                        ))}
                    </div>

                    <div className="bg-blue-50 border border-blue-200 rounded-lg p-4 text-sm mt-6">
                        <strong className="text-blue-800">What you&apos;ll see:</strong>
                        <ul className="text-gray-700 mt-2 space-y-1 text-xs">
                            <li>✓ All CallScheduled events (proposed actions)</li>
                            <li>✓ Scheduled execution time (24h from proposal)</li>
                            <li>✓ Human-readable function names and arguments</li>
                            <li>✓ CallExecuted events when governance acts</li>
                            <li>✓ Telegram notifications for critical proposals</li>
                        </ul>
                    </div>
                </MemerCardBody>
            </MemerCard>
        </ComingSoonSection>
    );
};
