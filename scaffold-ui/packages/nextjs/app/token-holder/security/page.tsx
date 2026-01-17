"use client";

import DisclaimerDialog from "~~/components/ui/DisclaimerDialog";
import { ScannerFlagsCard } from "~~/components/token-holder/ScannerFlagsCard";
import { SecurityGettersCard } from "~~/components/token-holder/SecurityGettersCard";
import { GovernanceActivityCard } from "~~/components/token-holder/GovernanceActivityCard";

interface SecurityFeature {
    title: string;
    icon: string;
    description: string;
}

export default function SecurityPage() {
    const securityFeatures: SecurityFeature[] = [
        {
            title: "MultiSig Governance",
            icon: "🔐",
            description: "Multiple independent signers control deployment; signatures required for critical operations",
        },
        {
            title: "24-Hour Timelock Delay",
            icon: "⏳",
            description: "Every governance action waits 24 hours on-chain before execution for community review",
        },
        {
            title: "100% Initial LP Locked",
            icon: "🔒",
            description: "All initial liquidity locked for months in LPTokenLocker contract",
        },
        {
            title: "3-Tranche Team Vesting",
            icon: "⏱️",
            description: "Founders & contributors locked into multi-month cliff schedule",
        },
        {
            title: "USD-Based Tier System",
            icon: "💵",
            description: "Wallet tiers limit new accounts; discourages bot attacks",
        },
        {
            title: "Human Verification Ready",
            icon: "👤",
            description: "Gitcoin Passport integration for DAO prevents Sybil attacks",
        },
    ];

    return (
        <>
            <DisclaimerDialog />
            <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
                <div className="flex flex-col gap-6 lg:gap-8">
                    {/* Header Banner */}
                    <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                        <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                            🛡️ Security & Transparency
                        </h1>
                        <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                        <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                            We deeply appreciate security organizations like <strong>Go+ Security</strong>,{" "}
                            <strong>Token Sniffer</strong>, <strong>Honeypot.is</strong>, <strong>Quick Intel</strong>, and{" "}
                            <strong>Blockaid</strong>. Their work is essential in protecting the crypto community.
                        </p>
                        <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary mt-4">
                            When you view <strong>$MEMER</strong> on <strong>DexScreener</strong> or <strong>DexTools</strong>,{" "}
                            automated scanners flag certain patterns that have historically been misused. That's the right call.{" "}
                            But patterns alone don't determine trust—governance constraints do.
                        </p>
                        <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary mt-4">
                            Every sensitive feature in MEMER requires <strong>2-of-4 MultiSig</strong> +{" "}
                            <strong>24-hour delay</strong> + <strong>on-chain transparency</strong>. Let us explain these{" "}
                            <strong>deliberate design choices</strong>.
                        </p>
                    </div>

                    {/* Scanner Flags - NEW Component */}
                    <ScannerFlagsCard />

                    {/* Live On-Chain Verification - NEW Component */}
                    <SecurityGettersCard />

                    {/* Governance Activity - NEW Component */}
                    <GovernanceActivityCard />

                    {/* Our Unique Security Features Section */}
                    <div className="card bg-base-100 shadow-xl">
                        <div className="card-body">
                            <h2 className="card-title text-3xl mb-4">💪 Our Unique Security Features</h2>
                            <p className="mb-6">
                                We didn&apos;t just worry about external threats - we built protections against bad actors and designed for
                                long-term token holder value preservation:
                            </p>
                            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                                {securityFeatures.map((feature, index) => (
                                    <div key={index} className="card bg-base-200">
                                        <div className="card-body">
                                            <h3 className="card-title text-lg">
                                                {feature.icon} {feature.title}
                                            </h3>
                                            <p className="text-sm opacity-80">{feature.description}</p>
                                        </div>
                                    </div>
                                ))}
                            </div>
                        </div>
                    </div>

                    {/* External Links Section */}
                    <div className="card bg-base-100 shadow-xl">
                        <div className="card-body">
                            <h2 className="card-title text-3xl mb-4">📖 Full Documentation</h2>
                            <p className="mb-6">Explore our complete security documentation and verified smart contracts:</p>
                            <div className="flex flex-wrap gap-4">
                                <a
                                    href="https://github.com/kilboa/memer"
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="btn btn-primary"
                                >
                                    📂 View on GitHub
                                </a>
                                <a
                                    href="https://github.com/kilboa/memer?tab=security-ov-file"
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="btn btn-secondary"
                                >
                                    🔒 Read SECURITY.md
                                </a>
                                <a
                                    href="https://basescan.org/address/0xf66f158dafcdb37e7f3a3d76151ed076941c17db"
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="btn btn-accent"
                                >
                                    🔍 View on Basescan
                                </a>
                            </div>
                        </div>
                    </div>

                    {/* Bottom Message */}
                    <div className="bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-30 p-8 text-center">
                        <p className="text-xl font-medium italic text-memer-dark">
                            Transparency builds trust. Trust builds community. Community changes the world. 🎭❤️
                        </p>
                    </div>
                </div>
            </div>
        </>
    );
}
