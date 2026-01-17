"use client";

import React from "react";
import { useAccount } from "wagmi";
import { useConversion } from "~~/hooks/memer/useConversion";
import { MemerCard } from "../ui/MemerCard";
import { MemerConnectPrompt } from "../ui/MemerLoadingCard";

export const ConversionCalculator: React.FC = () => {
    const { address } = useAccount();

    const formatWithCommas = (value: string) => {
        if (!value) return "";
        const parts = value.split(".");
        parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        return parts.join(".");
    };

    const stripCommas = (value: string) => value.replace(/,/g, "");

    const formatDisplayNumber = (value: string | number, decimals = 2) => {
        const num = typeof value === "string" ? parseFloat(value) : value;
        if (isNaN(num)) return "0";
        return num.toLocaleString(undefined, {
            minimumFractionDigits: decimals,
            maximumFractionDigits: decimals,
        });
    };
    const {
        memerAmount,
        setMemerAmount,
        currencyAmount,
        setCurrencyAmount,
        currency,
        setCurrency,
        memerToUsd,
        memerToEth,
        currencyToMemer,
        memerPriceUSD,
        memerPriceETH,
        ethPrice,
        priceFeedAddress,
        uniswapPriceUSD,
        uniswapPriceETH,
        aerodromePriceUSD,
        aerodromePriceETH,
        priceDiffPercent,
    } = useConversion();

    if (!address) {
        return (
            <MemerCard className="p-6">
                <MemerConnectPrompt
                    message="Connect your wallet to use the price converter"
                    feature="Price Converter"
                />
            </MemerCard>
        );
    }

    const handleSwap = () => {
        // Swap the values between the two conversion directions
        setMemerAmount(currencyToMemer);
        if (currency === "USD") {
            setCurrencyAmount(memerToUsd);
        } else {
            setCurrencyAmount(memerToEth);
        }
    };

    return (
        <MemerCard className="p-6 bg-gradient-to-br from-green-50 to-emerald-50 border-2 border-green-200">
            <div className="text-center mb-6">
                <h3 className="text-2xl font-bold text-green-800 mb-2">💱 Price Converter</h3>
                <p className="text-sm text-green-600">Real-time MEMER ↔ USD/ETH conversion</p>
            </div>

            <div className="space-y-4">
                {/* MEMER to USD/ETH Conversion */}
                <div className="p-4 bg-white rounded-lg border-2 border-green-300">
                    <label className="block text-sm font-medium text-gray-700 mb-2">
                        MEMER Amount
                    </label>
                    <input
                        type="text"
                        value={formatWithCommas(memerAmount)}
                        onChange={(e) => setMemerAmount(stripCommas(e.target.value))}
                        placeholder="Enter MEMER amount"
                        className="w-full p-3 border-2 border-green-300 rounded-lg focus:border-green-500 focus:outline-none mb-3"
                    />
                    <div className="space-y-2">
                        <div className="p-3 bg-green-50 rounded-lg">
                            <div className="text-xs text-green-600 mb-1">USD Value</div>
                            <div className="text-lg font-mono font-bold text-green-800">
                                ${formatDisplayNumber(memerToUsd)}
                            </div>
                        </div>
                        <div className="p-3 bg-green-50 rounded-lg">
                            <div className="text-xs text-green-600 mb-1">ETH Value</div>
                            <div className="text-lg font-mono font-bold text-green-800">
                                {formatDisplayNumber(memerToEth, 12)} ETH
                            </div>
                        </div>
                    </div>
                </div>

                {/* Swap Button */}
                <div className="flex justify-center">
                    <button
                        onClick={handleSwap}
                        className="p-3 bg-green-500 hover:bg-green-600 text-white rounded-full shadow-md transition-all hover:scale-110 active:scale-95"
                        title="Swap values"
                    >
                        <svg
                            className="w-6 h-6"
                            fill="none"
                            stroke="currentColor"
                            viewBox="0 0 24 24"
                        >
                            <path
                                strokeLinecap="round"
                                strokeLinejoin="round"
                                strokeWidth={2}
                                d="M7 16V4m0 0L3 8m4-4l4 4m6 0v12m0 0l4-4m-4 4l-4-4"
                            />
                        </svg>
                    </button>
                </div>

                {/* USD/ETH to MEMER Conversion */}
                <div className="p-4 bg-white rounded-lg border-2 border-green-300">
                    <label className="block text-sm font-medium text-gray-700 mb-2">
                        {currency} Amount
                    </label>
                    <div className="flex gap-2 mb-3">
                        <input
                            type="text"
                            value={formatWithCommas(currencyAmount)}
                            onChange={(e) => setCurrencyAmount(stripCommas(e.target.value))}
                            placeholder={`Enter ${currency} amount`}
                            className="flex-1 p-3 border-2 border-green-300 rounded-lg focus:border-green-500 focus:outline-none"
                        />
                        <div className="flex border-2 border-green-300 rounded-lg overflow-hidden">
                            <button
                                onClick={() => setCurrency("USD")}
                                className={`px-4 py-3 font-medium transition-all ${currency === "USD"
                                    ? "bg-green-500 text-white"
                                    : "bg-white text-gray-700 hover:bg-green-50"
                                    }`}
                            >
                                USD
                            </button>
                            <button
                                onClick={() => setCurrency("ETH")}
                                className={`px-4 py-3 font-medium transition-all ${currency === "ETH"
                                    ? "bg-green-500 text-white"
                                    : "bg-white text-gray-700 hover:bg-green-50"
                                    }`}
                            >
                                ETH
                            </button>
                        </div>
                    </div>
                    <div className="p-3 bg-green-50 rounded-lg">
                        <div className="text-xs text-green-600 mb-1">MEMER Amount</div>
                        <div className="text-lg font-mono font-bold text-green-800">
                            {formatDisplayNumber(currencyToMemer, 2)} MEMER
                        </div>
                    </div>
                </div>

                {/* Individual DEX Prices */}
                <div className="p-4 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border-2 border-blue-200">
                    <h4 className="font-semibold text-blue-800 mb-3 text-center">1 MEMER Price Per DEX</h4>
                    <div className="space-y-3">
                        {/* Uniswap Price */}
                        <div className="p-3 bg-white rounded-lg border-l-4 border-blue-500">
                            <div className="flex justify-between items-center mb-2">
                                <span className="font-medium text-blue-700">Uniswap</span>
                                <span className="text-xs bg-blue-100 px-2 py-1 rounded font-medium">Default</span>
                            </div>
                            <div className="space-y-1">
                                <div className="flex justify-between text-sm">
                                    <span className="text-gray-600">USD:</span>
                                    <span className="font-mono text-blue-800">${formatDisplayNumber(uniswapPriceUSD, 10)}</span>
                                </div>
                                <div className="flex justify-between text-sm">
                                    <span className="text-gray-600">ETH:</span>
                                    <span className="font-mono text-blue-800">{formatDisplayNumber(uniswapPriceETH, 12)} ETH</span>
                                </div>
                            </div>
                        </div>

                        {/* Aerodrome Price */}
                        <div className="p-3 bg-white rounded-lg border-l-4 border-green-500">
                            <div className="font-medium text-green-700 mb-2">Aerodrome</div>
                            <div className="space-y-1">
                                <div className="flex justify-between text-sm">
                                    <span className="text-gray-600">USD:</span>
                                    <span className="font-mono text-blue-800">${formatDisplayNumber(aerodromePriceUSD, 10)}</span>
                                </div>
                                <div className="flex justify-between text-sm">
                                    <span className="text-gray-600">ETH:</span>
                                    <span className="font-mono text-blue-800">{formatDisplayNumber(aerodromePriceETH, 12)} ETH</span>
                                </div>
                            </div>
                        </div>

                        {/* Price Difference Indicator */}
                        {parseFloat(priceDiffPercent) > 0 && (
                            <div className="p-2 bg-amber-50 border border-amber-200 rounded text-center">
                                <div className="text-xs text-amber-700">
                                    ⚠️ Price difference: {priceDiffPercent}% - Arbitrage opportunity!
                                </div>
                            </div>
                        )}

                        {/* ETH Price */}
                        <div className="p-3 bg-white rounded-lg">
                            <div className="text-xs text-blue-600 mb-1">1 ETH Price</div>
                            <div className="text-sm font-mono text-blue-800">
                                ${formatDisplayNumber(ethPrice, 2)} USD
                            </div>
                        </div>

                        {/* Price Feed */}
                        {priceFeedAddress && (
                            <div className="p-2 bg-blue-100 rounded text-center">
                                <div className="text-xs text-blue-700">
                                    Price Feed: {priceFeedAddress.slice(0, 6)}...{priceFeedAddress.slice(-4)}
                                </div>
                            </div>
                        )}
                    </div>
                </div>

                {/* Auto-update indicator */}
                <div className="text-center">
                    <div className="inline-flex items-center gap-2 text-xs text-green-600 bg-green-100 px-3 py-1 rounded-full">
                        <span className="w-2 h-2 bg-green-500 rounded-full animate-pulse"></span>
                        Auto-updating every 30 seconds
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
            </div>
        </MemerCard>
    );
};
