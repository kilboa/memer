"use client";

import React, { useState } from "react";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";

interface ScannerFlag {
    flag: string;
    reality: string;
    status: "false" | "true";
    whatScannersDetect: string;
    governance: string;
    howToVerify: string;
}

const scannerFlags: ScannerFlag[] = [
    {
        flag: '"Honeypot detected"',
        reality: "FALSE – Fully tradeable under normal conditions. USD tier system protects against abuse only.",
        status: "false",
        whatScannersDetect: "Transfer restrictions or inability to sell",
        governance: "2-of-4 MultiSig + 24h timelock constrains tier changes",
        howToVerify: "Check transactions on Basescan; call paused() → false",
    },
    {
        flag: '"100% sell tax"',
        reality: "FALSE – 0% tax, 0% charity fee (currently disabled). Would require 2-of-4 MultiSig + 24h to enable.",
        status: "false",
        whatScannersDetect: "Ability to take tokens on sale",
        governance: "2-of-4 MultiSig required for any tax change",
        howToVerify: "Call charityFeePercentage() → 0; call charityEnabled() → false",
    },
    {
        flag: '"Not open source"',
        reality: "FALSE – All contracts verified on Basescan; full source on GitHub",
        status: "false",
        whatScannersDetect: "Code availability for review",
        governance: "100% transparent, all code public",
        howToVerify: "GitHub: github.com/kilboa/MemerCoin; Basescan Read Contract",
    },
    {
        flag: '"Pausable contract"',
        reality: "TRUE – Emergency circuit-breaker only, never used since deployment",
        status: "true",
        whatScannersDetect: "Owner can freeze transfers",
        governance: "2-of-4 MultiSig + 24h delay constrains use to critical exploits",
        howToVerify: "Pause events on Basescan (count = 0)",
    },
    {
        flag: '"Has blacklist"',
        reality: "TRUE – Exploit & abuse defense only, NOT regulatory (no OFAC)",
        status: "true",
        whatScannersDetect: "Owner can block arbitrary addresses",
        governance: "2-of-4 MultiSig + 24h delay on all blacklist changes; on-chain reasons required",
        howToVerify: "Call isBlacklisted(address) on Basescan; check BlacklistUpdated events",
    },
    {
        flag: '"Upgradeable/Proxy"',
        reality: "TRUE – Modules upgradeable for fixes; core token NOT upgradeable",
        status: "true",
        whatScannersDetect: "Logic can be changed",
        governance: "2-of-4 MultiSig + 24h delay on all upgrades",
        howToVerify: "Check proxy pattern on Basescan; verify MemerCore is non-upgradeable",
    },
    {
        flag: '"Ownership not renounced"',
        reality: "TRUE – Owner is MultiSigTimelockController (not a person)",
        status: "true",
        whatScannersDetect: "Owner has control",
        governance: "2-of-4 MultiSig + 24h delay constraints; enables security updates",
        howToVerify: "Call owner() on MemerCore; examine MultiSigTimelockController on-chain",
    },
];

export const ScannerFlagsCard: React.FC = () => {
    const [expandedIndex, setExpandedIndex] = useState<number | null>(null);

    const toggleExpand = (index: number) => {
        setExpandedIndex(expandedIndex === index ? null : index);
    };

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>🚨 Addressing Scanner Flags</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-3">
                <MemerBody className="mb-4">
                    Automated scanners may flag certain patterns. Here&apos;s the reality of each flag and how
                    you can verify yourself:
                </MemerBody>

                <div className="space-y-3">
                    {scannerFlags.map((item, index) => (
                        <div
                            key={index}
                            className="border border-gray-200 rounded-lg overflow-hidden transition-all duration-200 hover:shadow-md"
                        >
                            {/* Card Header - Always Visible */}
                            <div
                                className="p-4 cursor-pointer bg-white hover:bg-gray-50 transition-colors"
                                onClick={() => toggleExpand(index)}
                            >
                                <div className="flex items-start justify-between gap-3">
                                    <div className="flex-1 min-w-0">
                                        <div className="flex items-center gap-2 mb-2">
                                            {item.status === "false" ? (
                                                <span className="inline-flex items-center px-2 py-1 rounded-full text-xs font-bold bg-green-100 text-green-800 border border-green-300">
                                                    ✓ FALSE
                                                </span>
                                            ) : (
                                                <span className="inline-flex items-center px-2 py-1 rounded-full text-xs font-bold bg-amber-100 text-amber-800 border border-amber-300">
                                                    ⚠ TRUE
                                                </span>
                                            )}
                                            <span className="font-semibold text-sm text-memer-dark">
                                                {item.flag}
                                            </span>
                                        </div>
                                        <div className="text-sm text-gray-700">{item.reality}</div>
                                    </div>
                                    <button
                                        className="flex-shrink-0 w-6 h-6 flex items-center justify-center rounded-full hover:bg-gray-200 transition-colors"
                                        aria-label={expandedIndex === index ? "Collapse" : "Expand"}
                                    >
                                        <svg
                                            className={`w-4 h-4 transition-transform duration-200 ${expandedIndex === index ? "rotate-180" : ""
                                                }`}
                                            fill="none"
                                            stroke="currentColor"
                                            viewBox="0 0 24 24"
                                        >
                                            <path
                                                strokeLinecap="round"
                                                strokeLinejoin="round"
                                                strokeWidth={2}
                                                d="M19 9l-7 7-7-7"
                                            />
                                        </svg>
                                    </button>
                                </div>
                            </div>

                            {/* Expandable Details */}
                            {expandedIndex === index && (
                                <div className="px-4 pb-4 bg-gray-50 border-t border-gray-200 space-y-3">
                                    {/* What Scanners Detect */}
                                    <div>
                                        <div className="flex items-center gap-2 mb-1">
                                            <span className="text-lg">🔍</span>
                                            <span className="font-semibold text-sm text-memer-dark">
                                                What Scanners Detect
                                            </span>
                                        </div>
                                        <div className="text-sm text-gray-600 ml-7">
                                            {item.whatScannersDetect}
                                        </div>
                                    </div>

                                    {/* Governance Constraints */}
                                    <div>
                                        <div className="flex items-center gap-2 mb-1">
                                            <span className="text-lg">🛡️</span>
                                            <span className="font-semibold text-sm text-memer-dark">
                                                Governance Constraints
                                            </span>
                                        </div>
                                        <div className="text-sm text-gray-600 ml-7">{item.governance}</div>
                                    </div>

                                    {/* How to Verify */}
                                    <div>
                                        <div className="flex items-center gap-2 mb-1">
                                            <span className="text-lg">✅</span>
                                            <span className="font-semibold text-sm text-memer-dark">
                                                How to Verify
                                            </span>
                                        </div>
                                        <div className="text-sm text-gray-600 ml-7">{item.howToVerify}</div>
                                    </div>
                                </div>
                            )}
                        </div>
                    ))}
                </div>

                <div className="mt-6 pt-4 border-t border-gray-200">
                    <p className="text-xs text-gray-500 italic text-center">
                        Full explanations:{" "}
                        <a
                            href="https://github.com/kilboa/memer?tab=security-ov-file"
                            target="_blank"
                            rel="noopener noreferrer"
                            className="text-memer-gold hover:underline font-medium"
                        >
                            SECURITY.md on GitHub
                        </a>
                    </p>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
