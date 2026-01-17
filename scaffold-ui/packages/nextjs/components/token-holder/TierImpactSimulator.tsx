"use client";

import React, { useState, useEffect } from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { usePreviewTierAfterTransaction } from "~~/hooks/memer/usePreviewTierAfterTransaction";
import { useTierInfo } from "~~/hooks/memer/useTierInfo";

export const TierImpactSimulator: React.FC = () => {
    const { address } = useAccount();
    const { data: tierInfo, isLoading: tierLoading } = useTierInfo();
    const [isHydrated, setIsHydrated] = useState(false);

    // Tier simulation state
    const [simulateAmount, setSimulateAmount] = useState("");
    const [simulateDirection, setSimulateDirection] = useState<"buy" | "sell">("buy");
    const { data: simulationData, isLoading: simulationLoading } = usePreviewTierAfterTransaction(
        simulateAmount,
        simulateDirection
    );

    useEffect(() => {
        setIsHydrated(true);
    }, []);

    const isLoading = tierLoading;

    // Show loading state during hydration to prevent mismatch
    if (!isHydrated || isLoading) {
        return <MemerLoadingCard title="Loading simulator..." />;
    }

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect wallet to simulate tier impact"
                feature="Tier Impact Simulator"
            />
        );
    }

    const currentTier = tierInfo?.currentTier !== undefined ? Number(tierInfo.currentTier) : 0;
    const currentTierName = tierInfo?.tierName || "Retail";

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>🔮 Tier Impact Simulator</MemerH3>
                <MemerBody className="text-sm text-gray-600 mt-1">
                    See how trades affect your tier progression
                </MemerBody>
            </MemerCardHeader>
            <MemerCardBody className="space-y-4">
                {/* Current Status */}
                <div className="p-3 bg-blue-50 rounded-lg border border-blue-200">
                    <div className="text-sm text-blue-800">
                        <strong>Current Status:</strong> {currentTierName} (Tier {currentTier})
                    </div>
                </div>

                {/* Simulation Input */}
                <div className="space-y-3">
                    <div>
                        <label className="block text-sm font-medium text-memer-dark mb-2">
                            Trade Amount (USD)
                        </label>
                        <input
                            type="number"
                            value={simulateAmount}
                            onChange={(e) => setSimulateAmount(e.target.value)}
                            placeholder="1000"
                            className="w-full px-3 py-2 text-sm border border-gray-300 rounded focus:outline-none focus:border-memer-gold"
                            min="0"
                            step="100"
                        />
                    </div>

                    <div>
                        <label className="block text-sm font-medium text-memer-dark mb-2">
                            Direction
                        </label>
                        <div className="flex gap-2">
                            <button
                                onClick={() => setSimulateDirection("buy")}
                                className={`px-4 py-2 text-sm rounded ${simulateDirection === "buy"
                                    ? "bg-green-500 text-white"
                                    : "bg-gray-200 text-gray-700 hover:bg-gray-300"
                                    } transition-colors`}
                            >
                                Buy
                            </button>
                            <button
                                onClick={() => setSimulateDirection("sell")}
                                className={`px-4 py-2 text-sm rounded ${simulateDirection === "sell"
                                    ? "bg-red-500 text-white"
                                    : "bg-gray-200 text-gray-700 hover:bg-gray-300"
                                    } transition-colors`}
                            >
                                Sell
                            </button>
                        </div>
                    </div>
                </div>

                {/* Simulation Result */}
                {simulateAmount && parseFloat(simulateAmount) > 0 && (
                    <div className="border-t pt-4">
                        <h4 className="font-semibold text-memer-dark mb-3">Simulation Result</h4>

                        {simulationLoading ? (
                            <div className="text-center py-4">
                                <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-memer-gold mx-auto"></div>
                                <p className="text-sm text-gray-500 mt-2">Calculating...</p>
                            </div>
                        ) : simulationData ? (
                            <div className="space-y-3">
                                {/* New Tier */}
                                <div className="p-3 bg-gradient-to-r from-memer-gold to-yellow-400 rounded-lg text-center">
                                    <div className="text-lg font-bold text-white mb-1">
                                        {simulationData.newTierIcon} {simulationData.newTierName}
                                    </div>
                                    <div className="text-sm text-yellow-900">
                                        {simulationData.newTier > currentTier ? (
                                            "🚀 Tier Upgrade!"
                                        ) : (
                                            "➡️ No Change"
                                        )}
                                    </div>
                                </div>

                                {/* Details */}
                                <div className="grid grid-cols-2 gap-3">
                                    <div className="p-3 bg-gray-50 rounded-lg text-center">
                                        <div className="text-2xl font-bold text-memer-dark">
                                            {simulationData.graduationScore.toLocaleString()}
                                        </div>
                                        <div className="text-xs text-gray-600">New Score</div>
                                    </div>

                                    {simulationData.daysUntilNextTier > 0 ? (
                                        <div className="p-3 bg-green-50 rounded-lg text-center">
                                            <div className="text-2xl font-bold text-green-600">
                                                {simulationData.daysUntilNextTier}
                                            </div>
                                            <div className="text-xs text-green-700">Days to Next Tier</div>
                                        </div>
                                    ) : (
                                        <div className="p-3 bg-purple-50 rounded-lg text-center">
                                            <div className="text-2xl font-bold text-purple-600">
                                                Max
                                            </div>
                                            <div className="text-xs text-purple-700">Tier Achieved</div>
                                        </div>
                                    )}
                                </div>

                                {/* Trade Summary */}
                                <div className="p-3 bg-blue-50 rounded-lg">
                                    <div className="text-sm text-blue-800">
                                        <strong>Trade Summary:</strong> {simulateDirection === "buy" ? "Buying" : "Selling"} ${parseFloat(simulateAmount).toLocaleString()} worth of MEMER
                                    </div>
                                </div>
                            </div>
                        ) : (
                            <div className="text-center py-4 text-gray-500">
                                <p>Unable to simulate. Please check your connection.</p>
                            </div>
                        )}
                    </div>
                )}

                {!simulateAmount && (
                    <div className="text-center py-4 text-gray-500">
                        <p className="text-sm">Enter a trade amount above to see the impact on your tier</p>
                    </div>
                )}
            </MemerCardBody>
        </MemerCard>
    );
};
