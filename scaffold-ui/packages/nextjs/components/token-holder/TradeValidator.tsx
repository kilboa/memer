"use client";

import React from "react";
import { useAccount } from "wagmi";
import { useTradeValidation } from "~~/hooks/memer/useTradeValidation";
import { MemerCard } from "../ui/MemerCard";
import { MemerConnectPrompt } from "../ui/MemerLoadingCard";

export const TradeValidator: React.FC = () => {
    const { address } = useAccount();
    const {
        tradeAmount,
        setTradeAmount,
        direction,
        setDirection,
        currency,
        setCurrency,
        usdAmount,
        ethPrice,
        dailyLimitValid,
        cooldownValid,
        perTradeLimitValid,
        dailyDirectionalValid,
        globalLimitValid,
        isValid,
        maxTradeUSD,
        maxDailyUSD,
        usedDailyUSD,
        globalLimitUSD,
        remainingGlobalLimitUSD,
        newDailyUsage,
        remainingDailyUSD,
        cooldownSeconds,
        tierChanged,
        currentTierName,
        newTierName,
    } = useTradeValidation();

    if (!address) {
        return (
            <MemerCard className="p-6">
                <MemerConnectPrompt
                    message="Connect your wallet to validate trades"
                    feature="Trade Validator"
                />
            </MemerCard>
        );
    }

    const formatCooldown = (seconds: number) => {
        if (seconds === 0) return "Ready";
        const minutes = Math.floor(seconds / 60);
        const secs = seconds % 60;
        return `${minutes}m ${secs}s`;
    };

    return (
        <MemerCard className="p-6 bg-gradient-to-br from-blue-50 to-purple-50 border-2 border-blue-200">
            <div className="text-center mb-6">
                <h3 className="text-2xl font-bold text-blue-800 mb-2">🔍 Trade Validator</h3>
                <p className="text-sm text-blue-600">Check if your trade will be accepted before executing</p>
            </div>

            {/* Input Section */}
            <div className="space-y-4 mb-6">
                {/* Amount Input with Currency Toggle */}
                <div>
                    <label className="block text-sm font-medium text-gray-700 mb-2">
                        Trade Amount
                    </label>
                    <div className="flex gap-2">
                        <input
                            type="number"
                            value={tradeAmount}
                            onChange={(e) => setTradeAmount(e.target.value)}
                            placeholder={`Enter ${currency} amount`}
                            className="flex-1 p-3 border-2 border-blue-300 rounded-lg focus:border-blue-500 focus:outline-none"
                            step="0.01"
                            min="0"
                        />
                        <div className="flex border-2 border-blue-300 rounded-lg overflow-hidden">
                            <button
                                onClick={() => setCurrency("USD")}
                                className={`px-4 py-3 font-medium transition-all ${currency === "USD"
                                    ? "bg-blue-500 text-white"
                                    : "bg-white text-gray-700 hover:bg-blue-50"
                                    }`}
                            >
                                USD
                            </button>
                            <button
                                onClick={() => setCurrency("ETH")}
                                className={`px-4 py-3 font-medium transition-all ${currency === "ETH"
                                    ? "bg-blue-500 text-white"
                                    : "bg-white text-gray-700 hover:bg-blue-50"
                                    }`}
                            >
                                ETH
                            </button>
                        </div>
                    </div>
                    {currency === "ETH" && parseFloat(tradeAmount) > 0 && (
                        <div className="mt-2 text-sm text-blue-700 bg-blue-50 p-2 rounded">
                            ≈ ${usdAmount} USD (ETH @ ${ethPrice})
                        </div>
                    )}
                </div>

                {/* Direction Selection */}
                <div>
                    <label className="block text-sm font-medium text-gray-700 mb-2">
                        Trade Direction
                    </label>
                    <div className="flex gap-3">
                        <button
                            onClick={() => setDirection("buy")}
                            className={`flex-1 p-3 rounded-lg font-medium transition-all ${direction === "buy"
                                ? "bg-green-500 text-white shadow-md"
                                : "bg-white text-gray-700 border-2 border-gray-300 hover:border-green-300"
                                }`}
                        >
                            📈 Acquire MEMER
                        </button>
                        <button
                            onClick={() => setDirection("sell")}
                            className={`flex-1 p-3 rounded-lg font-medium transition-all ${direction === "sell"
                                ? "bg-red-500 text-white shadow-md"
                                : "bg-white text-gray-700 border-2 border-gray-300 hover:border-red-300"
                                }`}
                        >
                            📉 Liquidate MEMER
                        </button>
                    </div>
                </div>
            </div>

            {/* Validation Results */}
            {parseFloat(tradeAmount) > 0 && (
                <div className="space-y-3 mb-6">
                    {/* 1. Per-Trade Limit Check */}
                    <div
                        className={`p-4 rounded-lg border-2 ${perTradeLimitValid
                            ? "bg-green-50 border-green-300"
                            : "bg-red-50 border-red-300"
                            }`}
                    >
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-semibold text-gray-800">Per-Trade Limit</div>
                                <div className="text-sm text-gray-600">
                                    {perTradeLimitValid
                                        ? `$${tradeAmount} ≤ $${maxTradeUSD} max`
                                        : `$${tradeAmount} exceeds $${maxTradeUSD} max per trade`}
                                </div>
                            </div>
                            <div className="text-2xl">
                                {perTradeLimitValid ? "✅" : "❌"}
                            </div>
                        </div>
                    </div>

                    {/* 2. Daily Limit Check (Combined with directional) */}
                    <div
                        className={`p-4 rounded-lg border-2 ${dailyDirectionalValid
                            ? "bg-green-50 border-green-300"
                            : "bg-red-50 border-red-300"
                            }`}
                    >
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-semibold text-gray-800">Daily Limit Check</div>
                                <div className="text-sm text-gray-600">
                                    {direction === "buy" ? (
                                        <>
                                            📈 Acquire: ${maxDailyUSD} - ${usedDailyUSD} - ${usdAmount} = ${(parseFloat(maxDailyUSD) - parseFloat(usedDailyUSD) - parseFloat(usdAmount)).toFixed(2)} more to acquire
                                        </>
                                    ) : (
                                        <>
                                            📉 Liquidate: abs(-${maxDailyUSD} - ${usedDailyUSD} - ${usdAmount}) = ${Math.abs(-parseFloat(maxDailyUSD) - parseFloat(usedDailyUSD) - parseFloat(usdAmount)).toFixed(2)} more to liquidate
                                        </>
                                    )}
                                </div>
                            </div>
                            <div className="text-2xl">
                                {dailyDirectionalValid ? "✅" : "❌"}
                            </div>
                        </div>
                    </div>

                    {/* 3. Global Limit Check (Buys Only) */}
                    {direction === "buy" && (
                        <div
                            className={`p-4 rounded-lg border-2 ${globalLimitValid
                                ? "bg-green-50 border-green-300"
                                : "bg-red-50 border-red-300"
                                }`}
                        >
                            <div className="flex items-center justify-between">
                                <div>
                                    <div className="font-semibold text-gray-800">Global Wallet Limit</div>
                                    <div className="text-sm text-gray-600">
                                        {globalLimitValid
                                            ? `Can buy $${usdAmount} (remaining: $${remainingGlobalLimitUSD} of $${globalLimitUSD})`
                                            : `$${usdAmount} exceeds remaining capacity of $${remainingGlobalLimitUSD}`}
                                    </div>
                                    <div className="text-xs text-gray-500 mt-1">
                                        Max before 10M MEMER threshold
                                    </div>
                                </div>
                                <div className="text-2xl">
                                    {globalLimitValid ? "✅" : "❌"}
                                </div>
                            </div>
                        </div>
                    )}

                    {/* 4. Cooldown Status */}
                    <div
                        className={`p-4 rounded-lg border-2 ${cooldownValid
                            ? "bg-green-50 border-green-300"
                            : "bg-yellow-50 border-yellow-300"
                            }`}
                    >
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-semibold text-gray-800">Cooldown Status</div>
                                <div className="text-sm text-gray-600">
                                    {cooldownValid ? "Ready to trade" : `Wait ${formatCooldown(cooldownSeconds)}`}
                                </div>
                            </div>
                            <div className="text-2xl">
                                {cooldownValid ? "✅" : "⏳"}
                            </div>
                        </div>
                    </div>

                    {/* 5. Tier Impact */}
                    <div
                        className={`p-4 rounded-lg border-2 ${tierChanged
                            ? "bg-yellow-50 border-yellow-300"
                            : "bg-blue-50 border-blue-300"
                            }`}
                    >
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-semibold text-gray-800">Tier Impact</div>
                                <div className="text-sm text-gray-600">
                                    {tierChanged ? (
                                        <>
                                            <span>Would change: {currentTierName} → {newTierName}</span>
                                        </>
                                    ) : (
                                        <>Remains in {currentTierName}</>
                                    )}
                                </div>
                            </div>
                            <div className="text-2xl">
                                {tierChanged ? "⚠️" : "✅"}
                            </div>
                        </div>
                    </div>
                </div>
            )}

            {/* Summary */}
            <div
                className={`p-4 rounded-lg text-center font-bold ${isValid && parseFloat(tradeAmount) > 0
                    ? "bg-green-100 text-green-800 border-2 border-green-300"
                    : parseFloat(tradeAmount) > 0
                        ? "bg-red-100 text-red-800 border-2 border-red-300"
                        : "bg-gray-100 text-gray-600 border-2 border-gray-300"
                    }`}
            >
                {parseFloat(tradeAmount) === 0 ? (
                    "Enter trade amount to validate"
                ) : isValid ? (
                    "✅ Trade Valid - You can proceed!"
                ) : (
                    "❌ Trade Invalid - Check requirements above"
                )}
            </div>

            {/* Current Limits Info */}
            <div className="mt-6 p-4 bg-white rounded-lg border border-blue-200">
                <h4 className="font-semibold text-blue-800 mb-2">Your Current Limits</h4>
                <div className="text-sm text-gray-700 space-y-1">
                    <div className="flex justify-between">
                        <span>Max Per Trade:</span>
                        <span className="font-medium">${maxTradeUSD}</span>
                    </div>
                    <div className="flex justify-between">
                        <span>Daily Limit:</span>
                        <span className="font-medium">${maxDailyUSD}</span>
                    </div>
                    <div className="flex justify-between">
                        <span>Used Today:</span>
                        <span className="font-medium">${usedDailyUSD}</span>
                    </div>
                    <div className="flex justify-between border-t pt-1">
                        <span>Remaining:</span>
                        <span className="font-bold text-blue-700">${remainingDailyUSD}</span>
                    </div>
                </div>
            </div>

            {/* Price Source Info Link */}
            <div className="mt-4 p-3 bg-purple-50 rounded-lg border border-purple-200">
                <div className="flex items-center justify-between">
                    <div className="flex-1">
                        <div className="text-xs font-semibold text-purple-800">ℹ️ How Prices Are Calculated</div>
                        <div className="text-xs text-purple-600 mt-1">
                            Prices use liquidity-weighted average across all DEX pools
                        </div>
                    </div>
                    <a
                        href="/token-holder/advanced"
                        className="ml-3 px-3 py-1 bg-purple-600 hover:bg-purple-700 text-white text-xs rounded transition-colors"
                    >
                        Learn More →
                    </a>
                </div>
            </div>
        </MemerCard>
    );
};
