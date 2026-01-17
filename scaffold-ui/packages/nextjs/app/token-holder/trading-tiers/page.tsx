"use client";

import React, { useState, useEffect } from "react";
import { TierStatusCard } from "~~/components/token-holder/TierStatusCard";
import { TierProgressionTracker } from "~~/components/token-holder/TierProgressionTracker";
import { TradingLimitsPanel } from "~~/components/token-holder/TradingLimitsPanel";
import { USDPricingWidget } from "~~/components/token-holder/USDPricingWidget";
import { GraduationMetricsCard } from "~~/components/token-holder/GraduationMetricsCard";
import { TierImpactSimulator } from "~~/components/token-holder/TierImpactSimulator";
import { TradingWarningModal } from "~~/components/token-holder/TradingWarningModal";
import { MemerCard } from "~~/components/ui/MemerCard";
import DisclaimerDialog from "~~/components/ui/DisclaimerDialog";

const TradingTiersPage: React.FC = () => {
    const [showTierModal, setShowTierModal] = useState(false);

    useEffect(() => {
        const hasSeenTierInfo = localStorage.getItem("tradingTiersPageVisited");
        if (!hasSeenTierInfo) {
            const timer = setTimeout(() => {
                setShowTierModal(true);
            }, 1000);
            return () => clearTimeout(timer);
        }
    }, []);

    const handleTierModalClose = () => {
        setShowTierModal(false);
        localStorage.setItem("tradingTiersPageVisited", "true");
    };

    const handleTierModalContinue = () => {
        setShowTierModal(false);
        localStorage.setItem("tradingTiersPageVisited", "true");
    };

    return (
        <>
            <DisclaimerDialog />
            <TradingWarningModal
                isOpen={showTierModal}
                onClose={handleTierModalClose}
                onContinue={handleTierModalContinue}
                dexName="Trading Tiers"
            />
            <div className="container mx-auto px-4 py-8 max-w-6xl">
                {/* Header Banner */}
                <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                    <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                        🪜 Trading Tiers
                    </h1>
                    <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                    <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                        Manage your trading tier, track progression, and monitor limits with real-time USD pricing.
                        Progress through Retail → Verified → Institutional tiers to unlock higher trading limits.
                    </p>
                </div>

                {/* Main Grid Layout */}
                <div className="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
                    {/* Left Column - Tier Status and Graduation Metrics */}
                    <div className="xl:col-span-1">
                        <div className="space-y-6">
                            <TierStatusCard />
                            <GraduationMetricsCard />
                        </div>
                    </div>

                    {/* Middle Column - Trading Limits + Simulator */}
                    <div className="xl:col-span-1">
                        <TradingLimitsPanel />
                    </div>

                    {/* Right Column - Pricing Widget */}
                    <div className="xl:col-span-1">
                        <USDPricingWidget />
                    </div>
                </div>

                {/* Tier Progression Insights - Main Accordion */}
                <div className="mt-12">
                    <details className="group" open>
                        <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-purple-50 to-indigo-50 rounded-lg border border-purple-200 cursor-pointer hover:bg-gradient-to-r hover:from-purple-100 hover:to-indigo-100 transition-colors">
                            <div className="flex items-center">
                                <span className="text-2xl mr-3">🎯</span>
                                <div>
                                    <h2 className="font-semibold text-purple-800 text-2xl">Tier Progression Insights</h2>
                                    <p className="text-sm text-purple-600">Visual tier progression tracker with requirements and benefits</p>
                                </div>
                            </div>
                            <span className="text-purple-600 group-open:rotate-180 transition-transform">▼</span>
                        </summary>
                        <div className="p-6 bg-white border border-purple-200 border-t-0 rounded-b-lg">
                            <TierProgressionTracker />
                        </div>
                    </details>
                </div>

                {/* Understanding Trading Tiers - Sub-Accordion */}
                <div className="mt-6" id="understanding-trading-tiers">
                    <details className="group">
                        <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200 cursor-pointer hover:bg-gradient-to-r hover:from-green-100 hover:to-emerald-100 transition-colors">
                            <div className="flex items-center">
                                <span className="text-2xl mr-3">🎓</span>
                                <div>
                                    <h2 className="font-semibold text-green-800 text-2xl">Understanding Trading Tiers</h2>
                                    <p className="text-sm text-green-600">Learn about Retail, Verified, and Institutional tiers • Graduation requirements and benefits</p>
                                </div>
                            </div>
                            <span className="text-green-600 group-open:rotate-180 transition-transform">▼</span>
                        </summary>
                        <div className="p-6 bg-white border border-green-200 border-t-0 rounded-b-lg">
                            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                                <div className="p-4 bg-white rounded-lg shadow-sm">
                                    <h3 className="font-semibold text-memer-dark mb-2">🛒 Retail Tier</h3>
                                    <ul className="text-sm text-gray-600 space-y-1">
                                        <li>• Starting tier for all users</li>
                                        <li>• $50 per trade, $250 daily limit</li>
                                        <li>• 15 minute cooldown between trades</li>
                                        <li>• Perfect for getting started</li>
                                    </ul>
                                </div>

                                <div className="p-4 bg-white rounded-lg shadow-sm">
                                    <h3 className="font-semibold text-memer-dark mb-2">💼 Verified Tier</h3>
                                    <ul className="text-sm text-gray-600 space-y-1">
                                        <li>• Requires graduation score ≥ 250</li>
                                        <li>• $500 per trade, $2,500 daily limit</li>
                                        <li>• 5 minute cooldown</li>
                                        <li>• Unlocks DAO voting rights</li>
                                    </ul>
                                </div>

                                <div className="p-4 bg-white rounded-lg shadow-sm">
                                    <h3 className="font-semibold text-memer-dark mb-2">🏯 Institutional Tier</h3>
                                    <ul className="text-sm text-gray-600 space-y-1">
                                        <li>• Requires graduation score ≥ 1,250</li>
                                        <li>• $5,000 per trade, $25,000 daily limit</li>
                                        <li>• 1 minute cooldown</li>
                                        <li>• Priority support & advanced features</li>
                                    </ul>
                                </div>
                            </div>

                            <div className="mt-6 p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-30">
                                <h4 className="font-semibold text-memer-dark mb-2">💡 Graduation Formula</h4>
                                <p className="text-sm text-gray-700">
                                    <strong>Score = Days Held × USD Balance</strong><br />
                                    Hold more $MEMER tokens for longer periods to increase your graduation score.
                                    Selling tokens resets your holding timer, so consistent holding is key to tier progression.
                                </p>
                            </div>
                        </div>
                    </details>
                </div>

                {/* Trading Requirements & Tips - Sub-Accordion */}
                <div className="mt-6">
                    <details className="group">
                        <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border border-blue-200 cursor-pointer hover:bg-gradient-to-r hover:from-blue-100 hover:to-purple-100 transition-colors">
                            <div className="flex items-center">
                                <span className="text-2xl mr-3">💡</span>
                                <div>
                                    <h2 className="font-semibold text-blue-800 text-2xl">Trading Requirements & Tips</h2>
                                    <p className="text-sm text-blue-600">Essential trading requirements, cooldown periods, and practical tips for success</p>
                                </div>
                            </div>
                            <span className="text-blue-600 group-open:rotate-180 transition-transform">▼</span>
                        </summary>
                        <div className="p-6 bg-white border border-blue-200 border-t-0 rounded-b-lg">
                            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
                                <div className="p-4 bg-blue-50 rounded-lg border border-blue-200">
                                    <h4 className="font-semibold text-blue-800 mb-2">📋 Trading Requirements</h4>
                                    <ul className="text-sm text-blue-700 space-y-1">
                                        <li>• Connect wallet with $MEMER tokens</li>
                                        <li>• Respect tier-based transaction limits</li>
                                        <li>• Wait for cooldown periods between trades</li>
                                        <li>• Monitor 24-hour rolling limits</li>
                                    </ul>
                                </div>

                                <div className="p-4 bg-amber-50 rounded-lg border border-amber-200">
                                    <h4 className="font-semibold text-amber-800 mb-2">📋 Basic Requirements</h4>
                                    <ul className="text-sm text-amber-700 space-y-1">
                                        <li>• Hold $MEMER tokens in your wallet</li>
                                        <li>• Maintain consistent holding periods</li>
                                        <li>• Understand graduation score calculation</li>
                                        <li>• Follow tier-specific trading limits</li>
                                    </ul>
                                </div>

                                <div className="p-4 bg-green-50 rounded-lg border border-green-200">
                                    <h4 className="font-semibold text-green-800 mb-2">💡 Success Tips</h4>
                                    <ul className="text-sm text-green-700 space-y-1">
                                        <li>• Start small to understand the system</li>
                                        <li>• Hold tokens consistently for tier progression</li>
                                        <li>• Use net position logic for day trading</li>
                                        <li>• Plan trades around cooldown periods</li>
                                    </ul>
                                </div>

                                <div className="p-4 bg-purple-50 rounded-lg border border-purple-200">
                                    <h4 className="font-semibold text-purple-800 mb-2">💡 Pro Tips</h4>
                                    <ul className="text-sm text-purple-700 space-y-1">
                                        <li>• Tier status is permanent once achieved</li>
                                        <li>• You can skip tiers with high scores</li>
                                        <li>• Price appreciation accelerates graduation</li>
                                        <li>• Selling resets your holding timer</li>
                                    </ul>
                                </div>
                            </div>
                        </div>
                    </details>
                </div>

                {/* Advanced Trading Guide - Section with Sub-Accordions */}
                <div className="mt-12">
                    <h2 className="text-2xl font-bold text-memer-dark mb-6 text-center">📚 Advanced Trading Guide</h2>

                    {/* Real Trading Scenarios Sub-Accordion */}
                    <div className="mb-4">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200 cursor-pointer hover:bg-gradient-to-r hover:from-green-100 hover:to-emerald-100 transition-colors">
                                <div className="flex items-center">
                                    <span className="text-2xl mr-3">📈</span>
                                    <div>
                                        <h3 className="font-semibold text-green-800 text-lg">Real Trading Scenarios</h3>
                                        <p className="text-sm text-green-600">See day-by-day progression examples and fastest paths to tier advancement</p>
                                    </div>
                                </div>
                                <span className="text-green-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-green-200 border-t-0 rounded-b-lg">
                                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                                    {/* Day Trading Path */}
                                    <div className="p-4 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border border-blue-200">
                                        <h4 className="font-semibold text-blue-800 mb-3 flex items-center">
                                            <span className="mr-2">📊</span>
                                            Day Trading Path (Alex's Journey)
                                        </h4>
                                        <div className="space-y-2 text-sm">
                                            <div className="p-2 bg-white rounded border">
                                                <strong>Day 1:</strong> Buys $94 worth of $MEMER (10M tokens)<br />
                                                <span className="text-gray-600">Score: 0 × $94 = 0 &lt; 250 (Retail)</span>
                                            </div>
                                            <div className="p-2 bg-white rounded border">
                                                <strong>Day 2:</strong> Sells 2.5M $MEMER for profit<br />
                                                <span className="text-gray-600">Score: 1 × $70 = 70 &lt; 250 (Retail)</span>
                                            </div>
                                            <div className="p-2 bg-white rounded border">
                                                <strong>Day 3:</strong> Buys back 1M $MEMER<br />
                                                <span className="text-gray-600">Score: 2 × $80 = 160 &lt; 250 (Retail)</span>
                                            </div>
                                            <div className="p-2 bg-green-100 rounded border border-green-300">
                                                <strong>Day 5:</strong> 🎉 GRADUATES TO VERIFIED!<br />
                                                <span className="text-green-700">Score: 4 × $80 = 320 &gt; 250 ✅</span>
                                            </div>
                                            <div className="p-2 bg-purple-100 rounded border border-purple-300">
                                                <strong>Day 21:</strong> 🎉 GRADUATES TO INSTITUTIONAL!<br />
                                                <span className="text-purple-700">Score: 20 × $70 = 1,400 &gt; 1,250 ✅</span>
                                            </div>
                                        </div>
                                    </div>

                                    {/* Steady Holder Path */}
                                    <div className="p-4 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                                        <h4 className="font-semibold text-purple-800 mb-3 flex items-center">
                                            <span className="mr-2">🚀</span>
                                            Steady Holder Path (Jordan's Journey)
                                        </h4>
                                        <div className="space-y-2 text-sm">
                                            <div className="p-2 bg-white rounded border">
                                                <strong>Day 1:</strong> Buys $94 worth of $MEMER (10M tokens)<br />
                                                <span className="text-gray-600">Reaches global wallet limit</span>
                                            </div>
                                            <div className="p-2 bg-green-100 rounded border border-green-300">
                                                <strong>Day 4:</strong> 🎉 GRADUATES TO VERIFIED!<br />
                                                <span className="text-green-700">Score: 3 × $94 = 282 &gt; 250 ✅</span>
                                            </div>
                                            <div className="p-2 bg-purple-100 rounded border border-purple-300">
                                                <strong>Day 15:</strong> 🎉 GRADUATES TO INSTITUTIONAL!<br />
                                                <span className="text-purple-700">Score: 14 × $94 = 1,316 &gt; 1,250 ✅</span>
                                            </div>
                                        </div>
                                        <div className="mt-4 p-3 bg-yellow-50 rounded border border-yellow-300">
                                            <h5 className="font-semibold text-yellow-800 mb-2">💡 Key Insights</h5>
                                            <ul className="text-xs text-yellow-700 space-y-1">
                                                <li>• Consistent holding naturally advances you through all tiers</li>
                                                <li>• No trading required - just hold and wait</li>
                                                <li>• Price appreciation accelerates tier progression</li>
                                                <li>• Once achieved, tier status is permanent forever</li>
                                            </ul>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </details>
                    </div>

                    {/* Net Position Logic Sub-Accordion */}
                    <div className="mb-4">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200 cursor-pointer hover:bg-gradient-to-r hover:from-blue-100 hover:to-cyan-100 transition-colors">
                                <div className="flex items-center">
                                    <span className="text-2xl mr-3">⚖️</span>
                                    <div>
                                        <h3 className="font-semibold text-blue-800 text-lg">Net Position Logic Explained</h3>
                                        <p className="text-sm text-blue-600">How MEMER 么么儿 encourages market making while maintaining anti-whale protection</p>
                                    </div>
                                </div>
                                <span className="text-blue-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-blue-200 border-t-0 rounded-b-lg">
                                <div className="mb-6 p-4 bg-blue-50 rounded-lg border border-blue-200">
                                    <h4 className="font-semibold text-blue-800 mb-2">🎯 Key Concept</h4>
                                    <p className="text-sm text-gray-700 mb-3">
                                        MEMER 么么儿 tracks your <strong>net position change</strong> rather than total volume.
                                        Buying and selling cancel each other out, encouraging balanced trading and market making.
                                    </p>
                                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                        <div className="p-3 bg-red-50 rounded border border-red-200">
                                            <h5 className="font-semibold text-red-800 text-sm mb-1">❌ Traditional Approach</h5>
                                            <p className="text-xs text-red-700">Buy 1M + Sell 1M = 2M volume (hits limit)</p>
                                        </div>
                                        <div className="p-3 bg-green-50 rounded border border-green-200">
                                            <h5 className="font-semibold text-green-800 text-sm mb-1">✅ MEMER 么么儿 Approach</h5>
                                            <p className="text-xs text-green-700">Buy 1M + Sell 1M = 0 net position (within limits)</p>
                                        </div>
                                    </div>
                                </div>

                                <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
                                    {/* Day Trading Scenario */}
                                    <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                                        <h4 className="font-semibold text-green-800 mb-2 text-sm">📈 Day Trading Scenario</h4>
                                        <div className="space-y-1 text-xs">
                                            <div>9:00 AM: Buy $300 (Net: +$300)</div>
                                            <div>10:30 AM: Sell $150 (Net: +$150)</div>
                                            <div>12:00 PM: Buy $200 (Net: +$350)</div>
                                            <div>2:00 PM: Sell $350 (Net: $0)</div>
                                            <div>3:30 PM: Buy $200 (Net: +$200)</div>
                                        </div>
                                        <div className="mt-2 p-2 bg-green-100 rounded text-xs">
                                            <strong>Result:</strong> $1,200 volume, $200 net position<br />
                                            <span className="text-green-700">✅ Within $2,500 Verified limit!</span>
                                        </div>
                                    </div>

                                    {/* Accumulation Scenario */}
                                    <div className="p-4 bg-gradient-to-r from-orange-50 to-yellow-50 rounded-lg border border-orange-200">
                                        <h4 className="font-semibold text-orange-800 mb-2 text-sm">📊 Accumulation Scenario</h4>
                                        <div className="space-y-1 text-xs">
                                            <div>9:00 AM: Buy $1,250 (Net: +$1,250)</div>
                                            <div>10:00 AM: Buy $1,250 (Net: +$2,500)</div>
                                            <div>11:00 AM: At daily limit</div>
                                        </div>
                                        <div className="mt-2 p-2 bg-orange-100 rounded text-xs">
                                            <strong>Result:</strong> $2,500 volume, $2,500 net position<br />
                                            <span className="text-orange-700">⚠️ At daily limit</span>
                                        </div>
                                    </div>

                                    {/* Benefits */}
                                    <div className="p-4 bg-gradient-to-r from-purple-50 to-indigo-50 rounded-lg border border-purple-200">
                                        <h4 className="font-semibold text-purple-800 mb-2 text-sm">🎯 Ecosystem Benefits</h4>
                                        <ul className="space-y-1 text-xs text-purple-700">
                                            <li>✅ Encourages day trading</li>
                                            <li>✅ Increases market liquidity</li>
                                            <li>✅ Supports price stability</li>
                                            <li>✅ Rewards active participation</li>
                                            <li>✅ Maintains anti-whale protection</li>
                                        </ul>
                                    </div>
                                </div>
                            </div>
                        </details>
                    </div>

                    {/* Advanced Trading Insights Sub-Accordion */}
                    <div className="mb-4">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-purple-50 to-indigo-50 rounded-lg border border-purple-200 cursor-pointer hover:bg-gradient-to-r hover:from-purple-100 hover:to-indigo-100 transition-colors">
                                <div className="flex items-center">
                                    <span className="text-2xl mr-3">🧠</span>
                                    <div>
                                        <h3 className="font-semibold text-purple-800 text-lg">Advanced Trading Insights</h3>
                                        <p className="text-sm text-purple-600">Security features, trading tips, and comprehensive FAQ</p>
                                    </div>
                                </div>
                                <span className="text-purple-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-purple-200 border-t-0 rounded-b-lg">
                                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                                    {/* Security Features */}
                                    <div className="space-y-4">
                                        <div className="p-4 bg-gradient-to-r from-red-50 to-pink-50 rounded-lg border border-red-200">
                                            <h4 className="font-semibold text-red-800 mb-3 flex items-center">
                                                <span className="mr-2">🛡️</span>
                                                Security Features
                                            </h4>
                                            <div className="space-y-2 text-sm">
                                                <div>
                                                    <strong className="text-red-700">Anti-Bot Protection:</strong>
                                                    <ul className="text-xs text-gray-600 ml-4 mt-1">
                                                        <li>• Cooldown periods prevent rapid trading</li>
                                                        <li>• Transaction limits make bot attacks unprofitable</li>
                                                        <li>• Wallet limits prevent token hoarding</li>
                                                    </ul>
                                                </div>
                                                <div>
                                                    <strong className="text-red-700">Market Protection:</strong>
                                                    <ul className="text-xs text-gray-600 ml-4 mt-1">
                                                        <li>• Gradual tier progression prevents manipulation</li>
                                                        <li>• 24-hour rolling limits ensure steady flow</li>
                                                        <li>• Size limits maintain price stability</li>
                                                    </ul>
                                                </div>
                                            </div>
                                        </div>

                                        <div className="p-4 bg-gradient-to-r from-green-50 to-teal-50 rounded-lg border border-green-200">
                                            <h4 className="font-semibold text-green-800 mb-3 flex items-center">
                                                <span className="mr-2">💡</span>
                                                Trading Tips
                                            </h4>
                                            <div className="space-y-2 text-sm">
                                                <div>
                                                    <strong className="text-green-700">Start Small:</strong>
                                                    <ul className="text-xs text-gray-600 ml-4 mt-1">
                                                        <li>• Begin with retail tier limits</li>
                                                        <li>• Test with smaller trades first</li>
                                                        <li>• Get comfortable with cooldowns</li>
                                                    </ul>
                                                </div>
                                                <div>
                                                    <strong className="text-green-700">Plan Your Trades:</strong>
                                                    <ul className="text-xs text-gray-600 ml-4 mt-1">
                                                        <li>• Consider cooldown periods</li>
                                                        <li>• Monitor 24-hour rolling limits</li>
                                                        <li>• Track tier progression</li>
                                                    </ul>
                                                </div>
                                            </div>
                                        </div>
                                    </div>

                                    {/* FAQ */}
                                    <div className="space-y-3">
                                        <h4 className="font-semibold text-purple-800 mb-3 flex items-center">
                                            <span className="mr-2">❓</span>
                                            Frequently Asked Questions
                                        </h4>
                                        <div className="space-y-3 text-sm">
                                            <div className="p-3 bg-gray-50 rounded border">
                                                <strong className="text-gray-800">Q: Can I lose my tier status?</strong>
                                                <p className="text-xs text-gray-600 mt-1">A: No! Once achieved, tier status is permanent forever. Even if you sell all tokens, you keep your privileges.</p>
                                            </div>
                                            <div className="p-3 bg-gray-50 rounded border">
                                                <strong className="text-gray-800">Q: How does net position work?</strong>
                                                <p className="text-xs text-gray-600 mt-1">A: We track net change (buys minus sells) rather than total volume. Balanced trading doesn't count against limits.</p>
                                            </div>
                                            <div className="p-3 bg-gray-50 rounded border">
                                                <strong className="text-gray-800">Q: Can I day trade with $MEMER?</strong>
                                                <p className="text-xs text-gray-600 mt-1">A: Absolutely! Our system encourages day trading and market making through net position tracking.</p>
                                            </div>
                                            <div className="p-3 bg-gray-50 rounded border">
                                                <strong className="text-gray-800">Q: Do I need USD stablecoins?</strong>
                                                <p className="text-xs text-gray-600 mt-1">A: No! You only need $MEMER tokens. USD values are calculated automatically from your $MEMER holdings.</p>
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </details>
                    </div>
                </div>
            </div>
        </>
    );
};

export default TradingTiersPage;
