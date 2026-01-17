"use client";

import React from "react";
import Link from "next/link";
import Image from "next/image";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard } from "../ui/MemerLoadingCard";
import { TradingWarningModal } from "./TradingWarningModal";
import { usePricingInfo } from "~~/hooks/memer/usePricingInfo";
import { useTradingWarningModal } from "~~/hooks/memer/useTradingWarningModal";

export const USDPricingWidget: React.FC = () => {
    const { data: pricingData, isLoading, error } = usePricingInfo();

    const {
        isOpen,
        dexName,
        handleContinue,
        handleClose,
        showUniswapWarning,
        showAerodromeWarning
    } = useTradingWarningModal();

    const handleUniswapClick = () => {
        showUniswapWarning(() => {
            window.open("https://app.uniswap.org/#/swap", "_blank", "noopener,noreferrer");
        });
    };

    const handleAerodromeClick = () => {
        showAerodromeWarning(() => {
            window.open("https://aerodrome.finance/swap", "_blank", "noopener,noreferrer");
        });
    };

    if (isLoading) {
        return <MemerLoadingCard title="Loading price data..." />;
    }

    if (error) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Pricing Error</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load pricing data. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const getPriceChangeColor = (direction: string) => {
        return direction === "up" ? "text-green-600" : "text-red-600";
    };

    const getPriceChangeIcon = (direction: string) => {
        return direction === "up" ? "📈" : "📉";
    };

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>💰 Live Pricing</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* MEMER Price */}
                <div className="text-center p-4 bg-gradient-to-r from-memer-gold from-opacity-20 to-yellow-100 rounded-lg border border-memer-gold border-opacity-30">
                    <div className="text-sm text-memer-gray mb-1">$MEMER Token</div>
                    <div className="text-3xl font-bold text-memer-dark">
                        {pricingData?.memerPriceDisplay || "$0.0000000000"}
                    </div>
                    <div className="text-xs text-memer-gray mt-2">
                        Live on-chain pricing • 10 significant digits
                    </div>
                </div>

                {/* ETH Price */}
                <div className="p-4 bg-blue-50 rounded-lg border border-blue-200">
                    <div className="flex justify-between items-center">
                        <div>
                            <div className="text-sm text-blue-800 font-medium">ETH/USD</div>
                            <div className="text-lg font-bold text-blue-900">
                                {pricingData?.ethPriceDisplay || "$0"}
                            </div>
                        </div>
                        <div className="text-2xl">⚡</div>
                    </div>
                    <div className="text-xs text-blue-600 mt-1">
                        Chainlink Price Feed
                    </div>
                </div>

                {/* Price Sources */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">📡 Price Sources</h4>
                    <div className="space-y-3">
                        <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                            <div className="flex items-center">
                                <Image
                                    src="/Uniswap_icon_pink.png"
                                    alt="Uniswap"
                                    width={20}
                                    height={20}
                                    className="mr-2"
                                />
                                <div>
                                    <div className="text-sm font-medium">Uniswap V3</div>
                                    <div className="text-xs text-gray-500">Primary DEX</div>
                                </div>
                            </div>
                            <div className="w-2 h-2 bg-green-500 rounded-full"></div>
                        </div>

                        <div className="flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                            <div className="flex items-center">
                                <Image
                                    src="/chainlink-link-logo.png"
                                    alt="Chainlink"
                                    width={20}
                                    height={20}
                                    className="mr-2"
                                />
                                <div>
                                    <div className="text-sm font-medium">Chainlink</div>
                                    <div className="text-xs text-gray-500">ETH/USD Oracle</div>
                                </div>
                            </div>
                            <div className="w-2 h-2 bg-green-500 rounded-full"></div>
                        </div>
                    </div>
                </div>

                {/* Price Calculation */}
                <div className="p-4 bg-gray-50 rounded-lg">
                    <h4 className="font-semibold text-memer-dark mb-3">🧮 Price Calculation</h4>
                    <div className="text-sm space-y-2">
                        <div className="flex justify-between">
                            <span>MEMER/ETH Pool:</span>
                            <span className="font-mono text-xs">Live Reserves</span>
                        </div>
                        <div className="flex justify-between">
                            <span>ETH/USD Oracle:</span>
                            <span className="font-mono text-xs">Chainlink Feed</span>
                        </div>
                        <div className="border-t pt-2 mt-2">
                            <div className="flex justify-between font-medium">
                                <span>MEMER/USD:</span>
                                <span className="font-mono text-xs">Pool × Oracle</span>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Market Stats */}
                <div>
                    <h4 className="font-semibold text-memer-dark mb-3">📈 Market Stats</h4>
                    <div className="grid grid-cols-2 gap-3">
                        <div className="p-3 bg-purple-50 rounded-lg text-center">
                            <div className="text-lg font-bold text-purple-600">
                                Live
                            </div>
                            <div className="text-xs text-purple-800">Price Updates</div>
                        </div>
                        <div className="p-3 bg-green-50 rounded-lg text-center">
                            <div className="text-lg font-bold text-green-600">
                                30s
                            </div>
                            <div className="text-xs text-green-800">Refresh Rate</div>
                        </div>
                    </div>
                </div>

                {/* Last Update */}
                <div className="text-center p-3 bg-gray-100 rounded-lg">
                    <div className="text-xs text-gray-600 font-medium">
                        Last update: {pricingData?.lastPriceUpdate ? new Date(pricingData.lastPriceUpdate).toLocaleTimeString() : '---'}
                    </div>
                    <div className="text-xs text-gray-500 mt-1">
                        Static price feed • Refreshes every 30s
                    </div>
                </div>

                {/* Trading Links */}
                <div className="space-y-2">
                    <h4 className="font-semibold text-memer-dark mb-3">🔗 Trading Links</h4>
                    <div className="grid grid-cols-1 gap-2">
                        <Link
                            href="/token-holder/trading#uniswap-section"
                            className="flex items-center justify-between p-3 bg-blue-50 hover:bg-blue-100 rounded-lg border border-blue-200 transition-colors"
                        >
                            <div className="flex items-center">
                                <Image
                                    src="/Uniswap_icon_pink.png"
                                    alt="Uniswap"
                                    width={24}
                                    height={24}
                                    className="mr-2"
                                />
                                <span className="text-sm font-medium text-blue-800">Trade on Uniswap</span>
                            </div>
                            <span className="text-blue-600">→</span>
                        </Link>

                        <Link
                            href="/token-holder/trading#aerodrome-section"
                            className="flex items-center justify-between p-3 bg-purple-50 hover:bg-purple-100 rounded-lg border border-purple-200 transition-colors"
                        >
                            <div className="flex items-center">
                                <Image
                                    src="/Aerodrome_icon.png"
                                    alt="Aerodrome"
                                    width={24}
                                    height={24}
                                    className="mr-2"
                                />
                                <span className="text-sm font-medium text-purple-800">Trade on Aerodrome</span>
                            </div>
                            <span className="text-purple-600">→</span>
                        </Link>
                    </div>
                </div>

                {/* Price Alerts */}
                <div className="p-4 bg-yellow-50 rounded-lg border border-yellow-200">
                    <h4 className="font-semibold text-yellow-800 mb-2">⚠️ Price Alerts</h4>
                    <div className="text-sm text-yellow-700 space-y-1">
                        <div>• Prices update automatically every 30 seconds</div>
                        <div>• Large trades may cause temporary price impact</div>
                        <div>• Always check current price before trading</div>
                    </div>
                </div>
            </MemerCardBody>

            {/* Trading Warning Modal */}
            <TradingWarningModal
                isOpen={isOpen}
                onClose={handleClose}
                onContinue={handleContinue}
                dexName={dexName}
            />
        </MemerCard>
    );
};
