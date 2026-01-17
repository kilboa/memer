"use client";

import React from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";
import { usePreviewTierAfterTransaction } from "~~/hooks/memer/usePreviewTierAfterTransaction";
import { useState } from "react";

export const TierProgressionTracker: React.FC = () => {
    const { address } = useAccount();
    const { data: tierInfo, isLoading, error } = useTierInfo();

    // Tier simulation state
    const [simulateAmount, setSimulateAmount] = useState("");
    const [simulateDirection, setSimulateDirection] = useState<"buy" | "sell">("buy");
    const { data: simulationData, isLoading: simulationLoading } = usePreviewTierAfterTransaction(
        simulateAmount,
        simulateDirection
    );

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to view tier requirements"
                feature="Tier Requirements"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading tier requirements..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Requirements Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load tier requirements. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const currentTier = tierInfo?.currentTier || 0;
    const isMaxTier = currentTier >= 2;

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>🎯 Tier Requirements & Tips</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Tier Requirements - Horizontal Layout */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-4 text-center">Tier Requirements</h4>
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                        <div className={`p-4 rounded-lg border text-center ${currentTier >= 0 ? 'bg-green-50 border-green-200' : 'bg-gray-50 border-gray-200'}`}>
                            <div className="text-2xl mb-2">🛒</div>
                            <div className="font-medium mb-1">Retail (Tier 0)</div>
                            {currentTier >= 0 && <div className="text-green-600 text-xl mb-2">✅</div>}
                            <div className="text-sm text-gray-600">No requirements</div>
                            <div className="text-xs text-gray-500 mt-1">Starting tier</div>
                        </div>

                        <div className={`p-4 rounded-lg border text-center ${currentTier >= 1 ? 'bg-green-50 border-green-200' : 'bg-gray-50 border-gray-200'}`}>
                            <div className="text-2xl mb-2">💼</div>
                            <div className="font-medium mb-1">Verified (Tier 1)</div>
                            {currentTier >= 1 && <div className="text-green-600 text-xl mb-2">✅</div>}
                            <div className="text-sm text-gray-600">Score ≥ 250</div>
                            <div className="text-xs text-gray-500 mt-1">Days × USD Balance</div>
                        </div>

                        <div className={`p-4 rounded-lg border text-center ${currentTier >= 2 ? 'bg-green-50 border-green-200' : 'bg-gray-50 border-gray-200'}`}>
                            <div className="text-2xl mb-2">🏯</div>
                            <div className="font-medium mb-1">Institutional (Tier 2)</div>
                            {currentTier >= 2 && <div className="text-green-600 text-xl mb-2">✅</div>}
                            <div className="text-sm text-gray-600">Score ≥ 1,250</div>
                            <div className="text-xs text-gray-500 mt-1">Days × USD Balance</div>
                        </div>
                    </div>
                </div>

                {/* Tips for Progression */}
                {!isMaxTier && (
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                        <div className="p-4 bg-blue-50 rounded-lg border border-blue-200">
                            <h4 className="font-semibold text-blue-800 mb-3 flex items-center">
                                <span className="mr-2">💡</span>
                                Tips to Progress Faster
                            </h4>
                            <ul className="text-sm text-blue-700 space-y-1">
                                <li>• Increase your MEMER balance to boost daily score</li>
                                <li>• Hold tokens consistently (selling resets your timer)</li>
                                <li>• Consider accumulating during market dips</li>
                                <li>• Monitor your daily score increase</li>
                            </ul>
                        </div>

                        <div className="p-4 bg-green-50 rounded-lg border border-green-200">
                            <h4 className="font-semibold text-green-800 mb-3 flex items-center">
                                <span className="mr-2">🎯</span>
                                Key Benefits by Tier
                            </h4>
                            <div className="text-sm text-green-700 space-y-1">
                                <div><strong>Verified:</strong> $200 trades, DAO voting</div>
                                <div><strong>Institutional:</strong> $1,000 trades, no cooldown</div>
                                <div className="text-xs text-green-600 mt-2">
                                    ✨ Tier status is permanent once achieved!
                                </div>
                            </div>
                        </div>

                        <div className="p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-20">
                            <h4 className="font-semibold text-memer-dark mb-3 flex items-center">
                                <span className="mr-2">🔮</span>
                                Tier Impact Simulator
                            </h4>

                            {/* Simulation Input */}
                            <div className="space-y-3 mb-4">
                                <div>
                                    <label className="block text-xs text-gray-600 mb-1">Trade Amount (USD)</label>
                                    <input
                                        type="number"
                                        value={simulateAmount}
                                        onChange={(e) => setSimulateAmount(e.target.value)}
                                        placeholder="1000"
                                        className="w-full px-3 py-2 text-sm border border-gray-300 rounded focus:outline-none focus:border-memer-gold"
                                    />
                                </div>
                                <div>
                                    <label className="block text-xs text-gray-600 mb-1">Direction</label>
                                    <div className="flex gap-2">
                                        <button
                                            onClick={() => setSimulateDirection("buy")}
                                            className={`px-3 py-1 text-xs rounded ${simulateDirection === "buy"
                                                    ? "bg-green-500 text-white"
                                                    : "bg-gray-200 text-gray-700"
                                                }`}
                                        >
                                            Buy
                                        </button>
                                        <button
                                            onClick={() => setSimulateDirection("sell")}
                                            className={`px-3 py-1 text-xs rounded ${simulateDirection === "sell"
                                                    ? "bg-red-500 text-white"
                                                    : "bg-gray-200 text-gray-700"
                                                }`}
                                        >
                                            Sell
                                        </button>
                                    </div>
                                </div>
                            </div>

                            {/* Simulation Result */}
                            {simulateAmount && (
                                <div className="border-t pt-3">
                                    {simulationLoading ? (
                                        <div className="text-center text-sm text-gray-500">Simulating...</div>
                                    ) : simulationData ? (
                                        <div className="text-center space-y-1">
                                            <div className="text-sm font-medium">
                                                New Tier: {simulationData.newTierIcon} {simulationData.newTierName}
                                                {simulationData.newTier > currentTier && " 🚀"}
                                                {simulationData.newTier < currentTier && " 📉"}
                                            </div>
                                            <div className="text-xs text-gray-600">
                                                Score: {simulationData.graduationScore.toLocaleString()}
                                            </div>
                                            {simulationData.daysUntilNextTier > 0 && (
                                                <div className="text-xs text-gray-500">
                                                    {simulationData.daysUntilNextTier} days until next tier
                                                </div>
                                            )}
                                        </div>
                                    ) : (
                                        <div className="text-center text-xs text-gray-500">
                                            Enter amount to simulate
                                        </div>
                                    )}
                                </div>
                            )}
                        </div>
                    </div>
                )}

                {/* Max Tier Celebration */}
                {isMaxTier && (
                    <div className="text-center p-6 bg-purple-50 border border-purple-200 rounded-lg">
                        <div className="text-4xl mb-3">🎉</div>
                        <div className="font-bold text-purple-800 text-xl mb-2">Congratulations!</div>
                        <div className="text-purple-600">You've reached the highest tier and unlocked all benefits!</div>
                        <div className="text-sm text-purple-500 mt-2">
                            Enjoy unlimited trading privileges and priority support.
                        </div>
                    </div>
                )}
            </MemerCardBody>
        </MemerCard>
    );
};
