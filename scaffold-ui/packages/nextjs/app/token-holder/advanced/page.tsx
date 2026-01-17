"use client";

import React from "react";
import Link from "next/link";
import { DEXToolsIntegration } from "~~/components/token-holder/DEXToolsIntegration";
import { PriceSourceBreakdown } from "~~/components/token-holder/PriceSourceBreakdown";
import DisclaimerDialog from "~~/components/ui/DisclaimerDialog";

const AdvancedPage: React.FC = () => {
    return (
        <>
            <DisclaimerDialog />
            <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
                {/* Header Banner - Consistent with Dashboard */}
                <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                    <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                        🔧 DEX & Market Tools
                    </h1>
                    <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                    <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                        Power user tools including DEX analytics, bridge utilities, and advanced trading features for the MEMER 么么儿 ecosystem.
                        Professional-grade tools for serious traders and analysts.
                    </p>
                </div>

                {/* Main Grid Layout */}
                <div className="grid grid-cols-1 gap-6">
                    {/* Price Source Breakdown - Shows dynamic pricing */}
                    <div>
                        <PriceSourceBreakdown />
                    </div>

                    {/* DEX Tools Integration - Full width */}
                    <div>
                        <DEXToolsIntegration />
                    </div>
                </div>

                {/* Advanced Features Overview */}
                <div className="mt-12 p-6 bg-gradient-to-r from-purple-50 to-indigo-50 rounded-lg border border-purple-200">
                    <h2 className="text-2xl font-bold text-memer-dark mb-4">🚀 Advanced Trading Ecosystem</h2>
                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <h3 className="font-semibold text-memer-dark mb-2">📊 DEX Analytics</h3>
                            <ul className="text-sm text-gray-600 space-y-1 mb-3">
                                <li>• Real-time price tracking across multiple DEXes</li>
                                <li>• Liquidity pool statistics and monitoring</li>
                                <li>• Pool transaction history via Basescan</li>
                                <li>• External tool integration (DEXTools, DEXScreener)</li>
                            </ul>
                        </div>

                        <Link
                            href="/token-holder/trading#bridge-section"
                            className="p-4 bg-white rounded-lg shadow-sm hover:shadow-md transition-shadow cursor-pointer"
                        >
                            <h3 className="font-semibold text-memer-dark mb-2">🌉 Bridge Utility</h3>
                            <ul className="text-sm text-gray-600 space-y-1 mb-3">
                                <li>• Seamless Ethereum ↔ Base ETH bridging</li>
                                <li>• Real-time fee calculation and estimation</li>
                                <li>• Transaction status tracking and history</li>
                                <li>• Network switching and validation</li>
                            </ul>
                            <div className="text-xs text-blue-600 font-semibold">→ Go to Bridge</div>
                        </Link>

                        <Link
                            href="/token-holder/trading"
                            className="p-4 bg-white rounded-lg shadow-sm hover:shadow-md transition-shadow cursor-pointer"
                        >
                            <h3 className="font-semibold text-memer-dark mb-2">💱 Trading Tools</h3>
                            <ul className="text-sm text-gray-600 space-y-1 mb-3">
                                <li>• Direct links to Uniswap and Aerodrome</li>
                                <li>• Best pool recommendations for trading</li>
                                <li>• Market data and volume analysis</li>
                                <li>• Real-time price feeds and charts</li>
                            </ul>
                            <div className="text-xs text-blue-600 font-semibold">→ Go to Trading</div>
                        </Link>
                    </div>

                    <div className="mt-6 p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-30">
                        <h4 className="font-semibold text-memer-dark mb-2">💡 Advanced User Flow</h4>
                        <p className="text-sm text-gray-700">
                            <strong>1. Bridge ETH:</strong> Move ETH from Ethereum to Base for lower fees<br />
                            <strong>2. Analyze Markets:</strong> Use DEX tools to find best trading opportunities<br />
                            <strong>3. Trade $MEMER:</strong> Execute trades on recommended pools with optimal liquidity<br />
                            <strong>4. Track Activity:</strong> Monitor transactions and pool activity via Basescan
                        </p>
                    </div>
                </div>

                {/* Security & Best Practices */}
                <div className="mt-8 p-6 bg-yellow-50 rounded-lg border border-yellow-200">
                    <h3 className="text-xl font-bold text-yellow-800 mb-4">⚠️ Security & Best Practices</h3>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                        <div>
                            <h4 className="font-semibold text-yellow-800 mb-2">Bridge Security</h4>
                            <ul className="text-sm text-yellow-700 space-y-1">
                                <li>• Always verify network before bridging</li>
                                <li>• Start with small amounts for testing</li>
                                <li>• Understand withdrawal timeframes (7 days from Base)</li>
                                <li>• Keep transaction receipts for tracking</li>
                            </ul>
                        </div>

                        <div>
                            <h4 className="font-semibold text-yellow-800 mb-2">Trading Security</h4>
                            <ul className="text-sm text-yellow-700 space-y-1">
                                <li>• Verify contract addresses before trading</li>
                                <li>• Use reputable DEXes (Uniswap, Aerodrome)</li>
                                <li>• Set appropriate slippage tolerance</li>
                                <li>• Monitor for MEV and sandwich attacks</li>
                            </ul>
                        </div>
                    </div>
                </div>

                {/* Technical Specifications */}
                <div className="mt-8 p-6 bg-gray-50 rounded-lg border border-gray-200">
                    <h3 className="text-xl font-bold text-gray-800 mb-4">⚙️ Technical Specifications</h3>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                        <div>
                            <h4 className="font-semibold text-gray-800 mb-2">Supported Networks</h4>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• <strong>Ethereum Mainnet:</strong> Chain ID 1</li>
                                <li>• <strong>Base Mainnet:</strong> Chain ID 8453</li>
                                <li>• <strong>Bridge Protocol:</strong> Official Base bridge</li>
                                <li>• <strong>Security:</strong> Fraud proofs and challenge periods</li>
                            </ul>
                        </div>

                        <div>
                            <h4 className="font-semibold text-gray-800 mb-2">Data Sources</h4>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• <strong>Price Feeds:</strong> Uniswap V3, Aerodrome pools</li>
                                <li>• <strong>Market Data:</strong> DEXTools, DEXScreener (post-launch)</li>
                                <li>• <strong>Transactions:</strong> Basescan blockchain explorer</li>
                                <li>• <strong>Update Frequency:</strong> 30 seconds to 5 minutes</li>
                            </ul>
                        </div>
                    </div>
                </div>
            </div>
        </>
    );
};

export default AdvancedPage;
