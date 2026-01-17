"use client";

import React, { useEffect, useState } from "react";
import { useLPTokenLocker, useLockedAsset } from "~~/hooks/memer/useLPTokenLocker";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";
import { formatEther } from "viem";
import Image from "next/image";

import { MemerCard, MemerCardBody, MemerCardHeader } from "~~/components/ui/MemerCard";
import { MemerH3 } from "~~/components/ui/Typography";

// Component to display a single locked asset
const LockedAssetCard: React.FC<{ assetIndex: number }> = ({ assetIndex }) => {
    const assetData = useLockedAsset(assetIndex);
    const { targetNetwork } = useTargetNetwork();

    if (!assetData || !assetData.asset) {
        return (
            <div className="p-4 bg-gray-50 rounded-lg border border-gray-200">
                <div className="text-sm text-gray-500">Loading asset {assetIndex}...</div>
            </div>
        );
    }

    const { asset, isPartiallyWithdrawn } = assetData;
    const explorerUrl = targetNetwork.id === 8453 ? "https://basescan.org" : "https://basescan.org";

    // Determine token type display
    const tokenTypeLabel = asset.tokenType === 1 ? "ERC-721 NFT" : "ERC-20 Token";
    const tokenTypeColor = asset.tokenType === 1 ? "blue" : "green";

    // Format amounts with null safety
    const amountDisplay =
        asset.tokenType === 1
            ? `NFT #${asset.tokenIdOrAmount?.toString() || "Unknown"}`
            : asset.originalAmount
                ? `${formatEther(asset.originalAmount)} tokens`
                : "Amount unavailable";

    // Determine DEX color scheme
    const dexColors: Record<string, { bg: string; border: string; text: string }> = {
        Uniswap: { bg: "from-pink-50 to-purple-50", border: "pink-200", text: "pink-800" },
        Aerodrome: { bg: "from-blue-50 to-cyan-50", border: "blue-200", text: "blue-800" },
        Sushiswap: { bg: "from-green-50 to-emerald-50", border: "green-200", text: "green-800" },
    };

    const colorScheme = dexColors[asset.dexSource] || {
        bg: "from-gray-50 to-slate-50",
        border: "gray-200",
        text: "gray-800",
    };

    return (
        <div className={`p-4 bg-gradient-to-r ${colorScheme.bg} rounded-lg border border-${colorScheme.border}`}>
            <div className="flex items-center justify-between mb-2">
                <div className="flex items-center space-x-2">
                    {asset.dexSource === "Uniswap" && (
                        <Image
                            src="/Uniswap_icon_pink.png"
                            alt="Uniswap"
                            width={24}
                            height={24}
                        />
                    )}
                    {asset.dexSource === "Aerodrome" && (
                        <Image
                            src="/Aerodrome_icon.png"
                            alt="Aerodrome"
                            width={24}
                            height={24}
                        />
                    )}
                    {asset.dexSource === "Sushiswap" && <span className="text-xl">🍣</span>}
                    <h3 className={`font-semibold text-${colorScheme.text}`}>{asset.dexSource}</h3>
                </div>
                <span className={`text-sm text-${colorScheme.text} font-medium`}>{tokenTypeLabel}</span>
            </div>

            <div className="space-y-2 text-sm">
                <div className="flex justify-between">
                    <span className="text-gray-600">Amount:</span>
                    <span className="font-mono font-medium">{amountDisplay}</span>
                </div>

                <div className="flex justify-between">
                    <span className="text-gray-600">Status:</span>
                    <span className={asset.isWithdrawn ? "text-red-600" : "text-green-600"}>
                        {asset.isWithdrawn ? "Withdrawn" : isPartiallyWithdrawn ? "Partially Withdrawn" : "Locked"}
                    </span>
                </div>
            </div>

            <div className="mt-3">
                <a
                    href={`${explorerUrl}/address/${asset.tokenAddress}`}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="block w-full p-2 bg-blue-600 text-white text-center text-sm rounded-lg hover:bg-blue-700 transition-colors font-medium"
                >
                    View on Basescan
                </a>
            </div>
        </div>
    );
};

export const LPTokenLockerPanel: React.FC = () => {
    const {
        assetCount,
        unlockSchedule,
        firstUnlockTimeFormatted,
        secondUnlockTimeFormatted,
        isFirstUnlockAvailable,
        isSecondUnlockAvailable,
    } = useLPTokenLocker();

    const [currentTime, setCurrentTime] = useState(Date.now());

    // Update countdown every minute
    useEffect(() => {
        const interval = setInterval(() => {
            setCurrentTime(Date.now());
        }, 60000); // Update every minute

        return () => clearInterval(interval);
    }, []);

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🔐 LP & NFT Lock Monitoring</MemerH3>
            </MemerCardHeader>

            <MemerCardBody className="space-y-6">
                {/* Asset Count Summary */}
                <div className="p-4 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border border-blue-200">
                    <div className="text-center">
                        <div className="text-3xl font-bold text-blue-600 mb-1">{assetCount}</div>
                        <div className="text-sm text-blue-800">Locked Assets</div>
                        <div className="text-xs text-blue-600 mt-1">Across multiple DEXes</div>
                    </div>
                </div>

                {/* Unlock Schedule Configuration */}
                {unlockSchedule && unlockSchedule.configured && (
                    <div className="mb-6">
                        <h3 className="font-semibold text-gray-800 mb-3">⏰ Unlock Timeline</h3>
                        <div className="space-y-3">
                            <div
                                className={`flex items-center justify-between p-3 rounded-lg border ${isFirstUnlockAvailable
                                    ? "bg-green-50 border-green-200"
                                    : "bg-yellow-50 border-yellow-200"
                                    }`}
                            >
                                <div>
                                    <div
                                        className={`font-medium ${isFirstUnlockAvailable ? "text-green-800" : "text-yellow-800"
                                            }`}
                                    >
                                        First Unlock (25%)
                                    </div>
                                    <div
                                        className={`text-sm ${isFirstUnlockAvailable ? "text-green-600" : "text-yellow-600"
                                            }`}
                                    >
                                        {unlockSchedule.firstUnlockPercentage.toString() === "2500"
                                            ? "25%"
                                            : `${Number(unlockSchedule.firstUnlockPercentage) / 100}%`}{" "}
                                        of LP tokens
                                    </div>
                                </div>
                                <div className="text-right">
                                    <div
                                        className={`text-sm font-medium ${isFirstUnlockAvailable ? "text-green-800" : "text-yellow-800"
                                            }`}
                                    >
                                        {isFirstUnlockAvailable ? "✅ Available" : firstUnlockTimeFormatted}
                                    </div>
                                    <div
                                        className={`text-xs ${isFirstUnlockAvailable ? "text-green-600" : "text-yellow-600"
                                            }`}
                                    >
                                        {isFirstUnlockAvailable ? "Can withdraw" : "Time remaining"}
                                    </div>
                                </div>
                            </div>

                            <div
                                className={`flex items-center justify-between p-3 rounded-lg border ${isSecondUnlockAvailable
                                    ? "bg-green-50 border-green-200"
                                    : "bg-orange-50 border-orange-200"
                                    }`}
                            >
                                <div>
                                    <div
                                        className={`font-medium ${isSecondUnlockAvailable ? "text-green-800" : "text-orange-800"
                                            }`}
                                    >
                                        Second Unlock (75%)
                                    </div>
                                    <div
                                        className={`text-sm ${isSecondUnlockAvailable ? "text-green-600" : "text-orange-600"
                                            }`}
                                    >
                                        Remaining 75% available
                                    </div>
                                </div>
                                <div className="text-right">
                                    <div
                                        className={`text-sm font-medium ${isSecondUnlockAvailable ? "text-green-800" : "text-orange-800"
                                            }`}
                                    >
                                        {isSecondUnlockAvailable ? "✅ Available" : secondUnlockTimeFormatted}
                                    </div>
                                    <div
                                        className={`text-xs ${isSecondUnlockAvailable ? "text-green-600" : "text-orange-600"
                                            }`}
                                    >
                                        {isSecondUnlockAvailable ? "Can withdraw" : "Final unlock"}
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Locked Assets Grid */}
                {assetCount > 0 && (
                    <div className="mb-6">
                        <h3 className="font-semibold text-gray-800 mb-3">🔒 Locked Assets</h3>

                        {/* Explanation Box */}
                        <div className="mb-3 p-3 bg-blue-50 rounded-lg border border-blue-200">
                            <div className="text-sm text-blue-800 space-y-1">
                                <p className="font-semibold">💡 What These Assets Represent:</p>
                                <ul className="pl-4 space-y-1 text-xs">
                                    <li>• <strong>Uniswap V3 NFT:</strong> Locked position containing 320M MEMER + 1.2 ETH across two fee tiers (0.3% & 1.0%). Must be withdrawn whole after 6 months.</li>
                                    <li>• <strong>Aerodrome LP Tokens:</strong> Locked position containing 80M MEMER + 0.3 ETH. Can be partially withdrawn: 25% at month 5, remaining 75% at month 6.</li>
                                </ul>
                            </div>
                        </div>

                        <div className="grid grid-cols-1 gap-3">
                            {Array.from({ length: assetCount }, (_, i) => (
                                <LockedAssetCard key={i} assetIndex={i} />
                            ))}
                        </div>
                    </div>
                )}

                {/* No Assets Message */}
                {assetCount === 0 && (
                    <div className="p-6 bg-gray-50 rounded-lg border border-gray-200 text-center">
                        <div className="text-4xl mb-3">📭</div>
                        <div className="font-semibold text-gray-800 mb-2">No Locked Assets</div>
                        <div className="text-sm text-gray-600">
                            No LP tokens or NFT positions are currently locked in this contract.
                        </div>
                    </div>
                )}
            </MemerCardBody>
        </MemerCard>
    );
};
