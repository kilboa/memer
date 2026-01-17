"use client";

import React, { useState } from "react";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard, MemerConnectPrompt } from "../ui/MemerLoadingCard";
import { useMemerBalance } from "~~/hooks/memer/useMemerBalance";
import { useDonationMatching, calculateDonationMatch } from "~~/hooks/memer/useDonationMatching";
import { usePricingInfo } from "~~/hooks/memer/usePricingInfo";

export const DonationInterface: React.FC = () => {
    const { address } = useAccount();
    const { data: balanceData, isLoading: balanceLoading } = useMemerBalance();
    const { data: matchingData, isLoading: matchingLoading } = useDonationMatching();
    const { data: pricingData, isLoading: pricingLoading } = usePricingInfo();

    const [donationAmount, setDonationAmount] = useState("");
    const [selectedCharity, setSelectedCharity] = useState("");
    const [donationMode, setDonationMode] = useState<"memer" | "usd">("usd");

    const isLoading = balanceLoading || matchingLoading || pricingLoading;

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to make donations to approved charities"
                feature="Donation Interface"
            />
        );
    }

    if (isLoading) {
        return <MemerLoadingCard title="Loading donation interface..." />;
    }

    // Calculate donation preview
    const donationAmountNum = parseFloat(donationAmount) || 0;
    const memerPrice = parseFloat(pricingData?.memerUsdPrice || "0");

    let donationUSD = 0;
    let donationMEMER = 0;

    if (donationMode === "usd") {
        donationUSD = donationAmountNum;
        donationMEMER = memerPrice > 0 ? donationUSD / memerPrice : 0;
    } else {
        donationMEMER = donationAmountNum;
        donationUSD = donationMEMER * memerPrice;
    }

    // Calculate matching preview
    const matchPreview = matchingData ? calculateDonationMatch(
        donationUSD,
        matchingData.matchingRate,
        parseFloat(matchingData.maxMatchPerDonation.replace(/,/g, ''))
    ) : { matchAmount: 0, effectiveRate: 0, totalImpact: 0 };

    const userBalance = parseFloat(balanceData?.tokens || "0");
    const hasEnoughBalance = donationMEMER <= userBalance;

    const mockCharities = [
        { id: "1", name: "Global Health Initiative", category: "Health", verified: true },
        { id: "2", name: "Education for All", category: "Education", verified: true },
        { id: "3", name: "Clean Water Project", category: "Environment", verified: true },
        { id: "4", name: "Food Security Network", category: "Hunger", verified: true },
        { id: "5", name: "Climate Action Fund", category: "Environment", verified: true },
    ];

    const handleDonationSubmit = () => {
        if (!selectedCharity || !donationAmount || !hasEnoughBalance) return;

        // TODO: Implement actual donation transaction
    };

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>💝 Make a Donation</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Charity Selection */}
                <div>
                    <label className="block text-sm font-medium text-memer-dark mb-2">
                        Select Charity
                    </label>
                    <select
                        value={selectedCharity}
                        onChange={(e) => setSelectedCharity(e.target.value)}
                        className="w-full p-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-memer-gold focus:border-transparent"
                    >
                        <option value="">Choose a charity...</option>
                        {mockCharities.map((charity) => (
                            <option key={charity.id} value={charity.id}>
                                {charity.verified ? "✅" : "⏳"} {charity.name} ({charity.category})
                            </option>
                        ))}
                    </select>
                </div>

                {/* Donation Amount */}
                <div>
                    <div className="flex justify-between items-center mb-2">
                        <label className="text-sm font-medium text-memer-dark">
                            Donation Amount
                        </label>
                        <div className="flex bg-gray-100 rounded-lg p-1">
                            <button
                                onClick={() => setDonationMode("usd")}
                                className={`px-3 py-1 text-xs rounded ${donationMode === "usd"
                                    ? "bg-white text-memer-dark shadow"
                                    : "text-gray-600"
                                    }`}
                            >
                                USD
                            </button>
                            <button
                                onClick={() => setDonationMode("memer")}
                                className={`px-3 py-1 text-xs rounded ${donationMode === "memer"
                                    ? "bg-white text-memer-dark shadow"
                                    : "text-gray-600"
                                    }`}
                            >
                                MEMER
                            </button>
                        </div>
                    </div>

                    <div className="relative">
                        <input
                            type="number"
                            value={donationAmount}
                            onChange={(e) => setDonationAmount(e.target.value)}
                            placeholder={`Enter amount in ${donationMode.toUpperCase()}`}
                            className="w-full p-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-memer-gold focus:border-transparent"
                        />
                        <div className="absolute right-3 top-3 text-gray-500 text-sm">
                            {donationMode.toUpperCase()}
                        </div>
                    </div>

                    {/* Quick Amount Buttons */}
                    <div className="grid grid-cols-4 gap-2 mt-2">
                        {donationMode === "usd"
                            ? [10, 25, 50, 100].map((amount) => (
                                <button
                                    key={amount}
                                    onClick={() => setDonationAmount(amount.toString())}
                                    className="p-2 text-xs bg-gray-100 hover:bg-gray-200 rounded transition-colors"
                                >
                                    ${amount}
                                </button>
                            ))
                            : [100, 500, 1000, 5000].map((amount) => (
                                <button
                                    key={amount}
                                    onClick={() => setDonationAmount(amount.toString())}
                                    className="p-2 text-xs bg-gray-100 hover:bg-gray-200 rounded transition-colors"
                                >
                                    {amount}
                                </button>
                            ))
                        }
                    </div>
                </div>

                {/* Balance Check */}
                <div className={`p-3 rounded-lg border ${hasEnoughBalance
                    ? "bg-green-50 border-green-200"
                    : "bg-red-50 border-red-200"
                    }`}>
                    <div className="flex justify-between items-center">
                        <div>
                            <div className="font-medium text-sm">
                                {hasEnoughBalance ? "✅ Sufficient Balance" : "❌ Insufficient Balance"}
                            </div>
                            <div className="text-xs text-gray-600">
                                Your balance: {userBalance.toLocaleString()} MEMER
                            </div>
                        </div>
                        <div className="text-right text-sm">
                            <div className="font-medium">
                                Required: {donationMEMER.toFixed(2)} MEMER
                            </div>
                            <div className="text-xs text-gray-500">
                                ${donationUSD.toFixed(2)} USD
                            </div>
                        </div>
                    </div>
                </div>

                {/* Donation Preview */}
                {donationAmount && (
                    <div className="p-4 bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border border-blue-200">
                        <h4 className="font-semibold text-blue-800 mb-3">📊 Donation Preview</h4>
                        <div className="space-y-3">
                            <div className="flex justify-between">
                                <span className="text-sm">Your Donation:</span>
                                <div className="text-right">
                                    <div className="font-medium">${donationUSD.toFixed(2)} USD</div>
                                    <div className="text-xs text-gray-600">{donationMEMER.toFixed(2)} MEMER</div>
                                </div>
                            </div>

                            {matchingData?.roundActive && (
                                <>
                                    <div className="flex justify-between">
                                        <span className="text-sm">Matching ({matchingData.matchingRate}%):</span>
                                        <div className="text-right">
                                            <div className="font-medium text-green-600">
                                                +${matchPreview.matchAmount.toFixed(2)} USD
                                            </div>
                                            <div className="text-xs text-gray-600">
                                                {matchPreview.effectiveRate.toFixed(1)}% effective rate
                                            </div>
                                        </div>
                                    </div>

                                    <div className="border-t pt-2">
                                        <div className="flex justify-between">
                                            <span className="font-medium">Total Impact:</span>
                                            <div className="text-right">
                                                <div className="font-bold text-purple-600">
                                                    ${matchPreview.totalImpact.toFixed(2)} USD
                                                </div>
                                                <div className="text-xs text-purple-500">
                                                    {((matchPreview.totalImpact / donationUSD - 1) * 100).toFixed(0)}% amplification
                                                </div>
                                            </div>
                                        </div>
                                    </div>
                                </>
                            )}
                        </div>
                    </div>
                )}

                {/* Matching Status */}
                {matchingData && (
                    <div className={`p-3 rounded-lg border ${matchingData.roundActive
                        ? "bg-green-50 border-green-200"
                        : "bg-yellow-50 border-yellow-200"
                        }`}>
                        <div className="flex items-center justify-between">
                            <div>
                                <div className="font-medium text-sm">
                                    {matchingData.roundActive ? "🟢 Matching Active" : "⚠️ No Active Matching"}
                                </div>
                                <div className="text-xs text-gray-600">
                                    {matchingData.roundActive
                                        ? `Round ${matchingData.currentRoundNumber} • ${matchingData.daysRemaining}d remaining`
                                        : "Donations will be matched in the next round"
                                    }
                                </div>
                            </div>
                            <div className="text-right text-sm">
                                <div className="font-medium">
                                    {matchingData.matchingRate}% Match Rate
                                </div>
                                <div className="text-xs text-gray-500">
                                    Max: ${matchingData.maxMatchPerDonation}
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Transaction Fees Info */}
                <div className="p-3 bg-gray-50 rounded-lg border border-gray-200">
                    <h4 className="font-semibold text-gray-800 mb-2">💰 Transaction Details</h4>
                    <div className="space-y-1 text-sm">
                        <div className="flex justify-between">
                            <span>Network:</span>
                            <span className="font-medium">Base (Low fees)</span>
                        </div>
                        <div className="flex justify-between">
                            <span>Estimated Gas:</span>
                            <span className="font-medium">~$0.01 USD</span>
                        </div>
                        <div className="flex justify-between">
                            <span>Processing:</span>
                            <span className="font-medium">Instant</span>
                        </div>
                    </div>
                </div>

                {/* Action Buttons */}
                <div className="space-y-3">
                    <button
                        onClick={handleDonationSubmit}
                        disabled={!selectedCharity || !donationAmount || !hasEnoughBalance}
                        className={`w-full p-4 rounded-lg font-medium transition-colors ${selectedCharity && donationAmount && hasEnoughBalance
                            ? "bg-green-600 hover:bg-green-700 text-white"
                            : "bg-gray-300 text-gray-500 cursor-not-allowed"
                            }`}
                    >
                        {!selectedCharity
                            ? "Select a charity to continue"
                            : !donationAmount
                                ? "Enter donation amount"
                                : !hasEnoughBalance
                                    ? "Insufficient MEMER balance"
                                    : `Donate ${donationMode === "usd" ? `$${donationUSD.toFixed(2)}` : `${donationMEMER.toFixed(2)} MEMER`}`
                        }
                    </button>

                    <div className="grid grid-cols-2 gap-3">
                        <button className="p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors">
                            🔍 Browse All Charities
                        </button>
                        <button className="p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors">
                            📊 View Impact History
                        </button>
                    </div>
                </div>

                {/* Educational Note */}
                <div className="p-3 bg-indigo-50 rounded-lg border border-indigo-200">
                    <h4 className="font-semibold text-indigo-800 mb-2">💡 How Donations Work</h4>
                    <div className="text-sm text-indigo-700 space-y-1">
                        <div>• Your MEMER tokens are converted to USD at current market price</div>
                        <div>• Donations are matched from the community matching pool</div>
                        <div>• All charities are verified and approved by DAO governance</div>
                        <div>• You'll receive a donation receipt and impact tracking</div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
