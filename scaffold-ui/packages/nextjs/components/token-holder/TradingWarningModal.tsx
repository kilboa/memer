"use client";

import React, { useState } from "react";
import { XMarkIcon, ExclamationTriangleIcon, ArrowTrendingUpIcon, ClockIcon, BuildingLibraryIcon } from "@heroicons/react/24/outline";

interface TradingWarningModalProps {
    isOpen: boolean;
    onClose: () => void;
    onContinue: () => void;
    dexName: string;
}

export const TradingWarningModal: React.FC<TradingWarningModalProps> = ({
    isOpen,
    onClose,
    onContinue,
    dexName
}) => {
    const [understood, setUnderstood] = useState(false);

    const handleContinue = () => {
        if (understood) {
            onContinue();
            setUnderstood(false); // Reset for next time
        }
    };

    const handleClose = () => {
        onClose();
        setUnderstood(false); // Reset for next time
    };

    const handleLearnMore = () => {
        handleClose();

        // Check if we're on the trading-tiers page
        const onTradingTiersPage = window.location.pathname.includes('/trading-tiers');

        if (onTradingTiersPage) {
            // Scroll to Understanding Trading Tiers section and open accordion
            setTimeout(() => {
                const element = document.getElementById('understanding-trading-tiers');
                if (element) {
                    // Open the accordion first
                    const details = element.querySelector('details');
                    if (details && !details.open) {
                        details.open = true;
                    }

                    // Then scroll to it
                    element.scrollIntoView({
                        behavior: 'smooth',
                        block: 'start',
                        inline: 'nearest'
                    });
                }
            }, 100);
        } else {
            // Redirect to trading tiers page
            window.location.href = '/token-holder/trading-tiers';
        }
    };

    if (!isOpen) return null;

    return (
        <>
            {/* Backdrop */}
            <div className="fixed inset-0 bg-black bg-opacity-50 z-50 flex items-center justify-center p-4">
                {/* Modal */}
                <div className="bg-white rounded-2xl max-w-md w-full max-h-[90vh] overflow-y-auto shadow-2xl border-2 border-yellow-200">
                    {/* Header */}
                    <div className="bg-gradient-to-r from-yellow-50 to-amber-50 p-6 rounded-t-2xl border-b border-yellow-200">
                        <div className="flex items-center justify-between">
                            <div className="flex items-center gap-3">
                                <ExclamationTriangleIcon className="h-8 w-8 text-amber-600" />
                                <div>
                                    <h2 className="text-xl font-bold text-amber-800 font-serif">
                                        Trading Tier Information
                                    </h2>
                                    <p className="text-sm text-amber-600">
                                        Important limits for {dexName} trading
                                    </p>
                                </div>
                            </div>
                            <button
                                onClick={handleClose}
                                className="text-amber-600 hover:text-amber-800 transition-colors"
                            >
                                <XMarkIcon className="h-6 w-6" />
                            </button>
                        </div>
                    </div>

                    {/* Content */}
                    <div className="p-6 space-y-6">
                        {/* Introduction */}
                        <div>
                            <p className="text-gray-800 font-medium">
                                Before you trade $MEMER on {dexName}, please understand your trading limits:
                            </p>
                        </div>

                        {/* Retail Tier Limits */}
                        <div className="bg-yellow-50 border-2 border-yellow-200 rounded-xl p-5">
                            <div className="flex items-center gap-3 mb-4">
                                <div className="w-10 h-10 bg-green-100 rounded-full flex items-center justify-center text-xl">
                                    🛒
                                </div>
                                <h3 className="text-lg font-bold text-yellow-800 font-serif">
                                    You Start at RETAIL TIER
                                </h3>
                            </div>

                            <div className="space-y-3">
                                <div className="flex items-center gap-2">
                                    <ArrowTrendingUpIcon className="h-5 w-5 text-yellow-700" />
                                    <span className="text-sm text-yellow-800 font-semibold">
                                        Max <strong>$50 USD value of $MEMER</strong> per transaction
                                    </span>
                                </div>
                                <div className="flex items-center gap-2">
                                    <BuildingLibraryIcon className="h-5 w-5 text-yellow-700" />
                                    <span className="text-sm text-yellow-800 font-semibold">
                                        <strong>$250 USD value of $MEMER</strong> 24-hour net position limit
                                    </span>
                                </div>
                                <div className="flex items-center gap-2">
                                    <ClockIcon className="h-5 w-5 text-yellow-700" />
                                    <span className="text-sm text-yellow-800 font-semibold">
                                        <strong>1-hour cooldown</strong> between trades
                                    </span>
                                </div>
                            </div>
                        </div>

                        {/* Key Points */}
                        <div>
                            <h4 className="text-gray-800 font-semibold mb-3">
                                🎯 Key Points:
                            </h4>
                            <ul className="space-y-2 text-sm text-gray-700 pl-5">
                                <li className="list-disc">
                                    Your <strong>first trades will be limited</strong> to these amounts
                                </li>
                                <li className="list-disc">
                                    Tier upgrades happen <strong>automatically</strong> as you hold $MEMER over time
                                </li>
                                <li className="list-disc">
                                    You only need <strong>$MEMER tokens</strong> - no USD stablecoins required
                                </li>
                                <li className="list-disc">
                                    All USD values are <strong>automatically calculated</strong> from your $MEMER holdings
                                </li>
                            </ul>
                        </div>

                        {/* Divider */}
                        <hr className="border-gray-200" />

                        {/* Acknowledgment */}
                        <div className="flex items-center gap-3">
                            <input
                                type="checkbox"
                                id="understood"
                                checked={understood}
                                onChange={(e) => setUnderstood(e.target.checked)}
                                className="checkbox checkbox-warning"
                            />
                            <label htmlFor="understood" className="text-sm font-semibold text-gray-800 cursor-pointer">
                                I understand the trading limits and tier system
                            </label>
                        </div>
                    </div>

                    {/* Actions */}
                    <div className="p-6 pt-0 flex gap-3">
                        <button
                            onClick={handleLearnMore}
                            className="flex-1 btn btn-outline btn-warning"
                        >
                            Learn More About Tiers
                        </button>
                        <button
                            onClick={handleContinue}
                            disabled={!understood}
                            className={`flex-1 btn ${understood
                                ? 'btn-warning text-white'
                                : 'btn-disabled bg-gray-300 text-gray-500'
                                }`}
                        >
                            Continue to {dexName}
                        </button>
                    </div>
                </div>
            </div>
        </>
    );
};
