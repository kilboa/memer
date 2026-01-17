"use client";

import React, { useState } from "react";
import { VotingPowerCard } from "~~/components/token-holder/VotingPowerCard";
import { ActiveProposalsPanel } from "~~/components/token-holder/ActiveProposalsPanel";
import { ComingSoonCard, ComingSoonButton } from "~~/components/ui/ComingSoonWrapper";

const DAOPage: React.FC = () => {
    return (
        <div className="container mx-auto px-4 py-8">
            {/* Header Banner - Consistent with Dashboard */}
            <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                    🗳️ DAO Governance
                </h1>
                <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                    Participate in MEMER 么么儿 DAO governance by voting on charity proposals and managing your voting power.
                    Democratic decision-making for global mutual aid networks.
                </p>
            </div>

            {/* DAO Governance Disclaimer */}
            <div className="mb-8 p-6 bg-blue-50 rounded-lg border border-blue-200">
                <div className="text-center mb-4">
                    <h3 className="text-lg font-semibold text-blue-800 mb-2 flex items-center justify-center gap-2">
                        📋 Before You Participate
                    </h3>
                    <p className="text-sm text-blue-700 mb-3 leading-relaxed">
                        <strong>Important:</strong> Participating in MEMER 么么儿 DAO philanthropy decisions is community governance, not tax-deductible charitable giving. We are not financial advisors or tax professionals. For tax-deductible donations, consider direct giving to qualified charities.
                    </p>
                    <p className="text-sm text-blue-700 leading-relaxed italic">
                        <strong>Partnership & Logo Disclaimer:</strong> The organizations referenced on this page are not official partners of MEMER 么么儿. We do not represent, endorse, or speak for these charities in any capacity. Organization names and logos are shown for educational purposes only as examples of verified nonprofits that our community founders have personally supported. Display of logos does not imply endorsement by these organizations of MEMER 么么儿 or our platform.
                    </p>
                </div>
            </div>

            {/* Main Grid Layout */}
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
                {/* Voting Power - Left column */}
                <div className="lg:col-span-1">
                    <ComingSoonCard
                        message="Voting Power - Coming Soon"
                        opacity={0.6}
                    >
                        <VotingPowerCard />
                    </ComingSoonCard>
                </div>

                {/* Active Proposals - Right columns */}
                <div className="lg:col-span-2">
                    <ComingSoonCard
                        message="DAO Proposals - Coming Soon"
                        opacity={0.6}
                    >
                        <ActiveProposalsPanel />
                    </ComingSoonCard>
                </div>
            </div>

            {/* Comprehensive Governance Guide */}
            <div className="mt-12 space-y-8">
                {/* How to Participate Section */}
                <div className="p-6 bg-gradient-to-r from-yellow-50 to-orange-50 rounded-lg border border-yellow-200">
                    <h2 className="text-2xl font-bold text-memer-dark mb-4">🗳️ How to Participate in Charity Voting</h2>
                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">1. Acquire Tokens</div>
                            <p className="text-sm text-gray-600">Get $MEMER tokens through trading or community participation and hold them in your wallet</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">2. Human Verification</div>
                            <p className="text-sm text-gray-600">Use Gitcoin Passport to verify your humanity and associate it with your wallet</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">3. Register Wallet</div>
                            <p className="text-sm text-gray-600">Register your wallet holding information to enable voting power calculation</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">4. Join Community</div>
                            <p className="text-sm text-gray-600">Participate in discussions about upcoming proposals</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">5. Review Proposals</div>
                            <p className="text-sm text-gray-600">Examine charity proposals and their verification documents</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <div className="text-lg font-bold text-yellow-600 mb-2">6. Cast Your Vote</div>
                            <p className="text-sm text-gray-600">Vote For, Against, or Abstain on each proposal</p>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm md:col-span-2 lg:col-span-1">
                            <div className="text-lg font-bold text-yellow-600 mb-2">7. Track Impact</div>
                            <p className="text-sm text-gray-600">See the real-world impact of your governance participation</p>
                        </div>
                    </div>
                </div>

                {/* Proposal Process & Governance Principles */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    <div className="p-6 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border border-blue-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">📋 Proposal Process</h3>
                        <div className="space-y-3">
                            <div className="flex items-start gap-3">
                                <div className="w-6 h-6 bg-blue-500 text-white rounded-full flex items-center justify-center text-sm font-bold">1</div>
                                <div>
                                    <div className="font-semibold text-blue-800">Proposal Creation</div>
                                    <div className="text-sm text-gray-600">Verified humans propose charitable donations with detailed information</div>
                                </div>
                            </div>
                            <div className="flex items-start gap-3">
                                <div className="w-6 h-6 bg-blue-500 text-white rounded-full flex items-center justify-center text-sm font-bold">2</div>
                                <div>
                                    <div className="font-semibold text-blue-800">Charity Verification</div>
                                    <div className="text-sm text-gray-600">Proposed charities must be pre-approved and verified</div>
                                </div>
                            </div>
                            <div className="flex items-start gap-3">
                                <div className="w-6 h-6 bg-blue-500 text-white rounded-full flex items-center justify-center text-sm font-bold">3</div>
                                <div>
                                    <div className="font-semibold text-blue-800">Community Review</div>
                                    <div className="text-sm text-gray-600">7-day period for community discussion and analysis</div>
                                </div>
                            </div>
                            <div className="flex items-start gap-3">
                                <div className="w-6 h-6 bg-blue-500 text-white rounded-full flex items-center justify-center text-sm font-bold">4</div>
                                <div>
                                    <div className="font-semibold text-blue-800">Democratic Voting</div>
                                    <div className="text-sm text-gray-600">All verified participants can vote For, Against, or Abstain</div>
                                </div>
                            </div>
                            <div className="flex items-start gap-3">
                                <div className="w-6 h-6 bg-blue-500 text-white rounded-full flex items-center justify-center text-sm font-bold">5</div>
                                <div>
                                    <div className="font-semibold text-blue-800">Execution</div>
                                    <div className="text-sm text-gray-600">Successful proposals are executed after a 1-day delay</div>
                                </div>
                            </div>
                        </div>
                    </div>

                    <div className="p-6 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">⚖️ Governance Principles</h3>
                        <div className="space-y-4">
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-green-800 mb-1">🤝 One Human, One Voice</div>
                                <div className="text-sm text-gray-600">Human verification ensures real community participation</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-green-800 mb-1">⚖️ Weighted Participation</div>
                                <div className="text-sm text-gray-600">Long-term holders and active participants have enhanced influence</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-green-800 mb-1">🔍 Transparent Process</div>
                                <div className="text-sm text-gray-600">All governance activities are publicly visible and auditable</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-green-800 mb-1">🏛️ Community Control</div>
                                <div className="text-sm text-gray-600">Major decisions require broad community consensus</div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* How Our Governance Works */}
                <div className="p-6 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                    <h3 className="text-xl font-bold text-memer-dark mb-4">🏛️ How Our Governance Works</h3>
                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
                        <div className="p-4 bg-white rounded-lg shadow-sm text-center">
                            <div className="text-2xl mb-2">✅</div>
                            <div className="font-semibold text-purple-800 mb-1">Human Verification</div>
                            <div className="text-sm text-gray-600">Only verified humans can participate</div>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm text-center">
                            <div className="text-2xl mb-2">51%</div>
                            <div className="font-semibold text-purple-800 mb-1">Quorum Required</div>
                            <div className="text-sm text-gray-600">51% of verified members must participate</div>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm text-center">
                            <div className="text-2xl mb-2">📊</div>
                            <div className="font-semibold text-purple-800 mb-1">Simple Majority</div>
                            <div className="text-sm text-gray-600">More "for" votes than "against" to pass</div>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm text-center">
                            <div className="text-2xl mb-2">📅</div>
                            <div className="font-semibold text-purple-800 mb-1">7-Day Voting</div>
                            <div className="text-sm text-gray-600">Full week for everyone to participate</div>
                        </div>
                        <div className="p-4 bg-white rounded-lg shadow-sm text-center">
                            <div className="text-2xl mb-2">⏰</div>
                            <div className="font-semibold text-purple-800 mb-1">1-Day Delay</div>
                            <div className="text-sm text-gray-600">24-hour waiting period before execution</div>
                        </div>
                    </div>
                </div>

                {/* Voting Power Mathematics */}
                <div className="p-6 bg-gradient-to-r from-gray-50 to-slate-50 rounded-lg border border-gray-200">
                    <h3 className="text-xl font-bold text-memer-dark mb-4">🧮 Voting Power Mathematics</h3>
                    <div className="mb-6 p-4 bg-white rounded-lg shadow-sm border-l-4 border-blue-500">
                        <div className="text-lg font-bold text-gray-800 mb-2">Voting Power = Human Weight + Token Component + Time Bonus</div>
                        <div className="space-y-2 text-sm text-gray-600">
                            <div><strong>Human Weight:</strong> 500 points (fixed for all verified humans)</div>
                            <div><strong>Token Component:</strong> (Your Wallet Balance × 50,000) ÷ Total Supply</div>
                            <div><strong>Time Bonus:</strong> Token Component × 20% × (Your Holding Duration ÷ Project Age)</div>
                        </div>
                    </div>

                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                        <div className="p-4 bg-green-50 rounded-lg border border-green-200">
                            <h4 className="font-semibold text-green-800 mb-2">📊 Your Voting Influence</h4>
                            <div className="p-3 bg-white rounded border-l-4 border-green-500">
                                <div className="font-bold text-gray-800">Your Vote Weight = Your Voting Power ÷ Total Community Voting Power</div>
                                <div className="text-sm text-gray-600 mt-1">See exactly how much influence your vote carries in each proposal</div>
                            </div>
                        </div>

                        <div className="p-4 bg-blue-50 rounded-lg border border-blue-200">
                            <h4 className="font-semibold text-blue-800 mb-2">📈 Real Examples (Wallet-Based)</h4>
                            <div className="space-y-2 text-sm">
                                <div className="flex justify-between">
                                    <span>Small Holder (1M tokens):</span>
                                    <span className="font-semibold">~90% human-weighted</span>
                                </div>
                                <div className="flex justify-between">
                                    <span>Medium Holder (10M tokens):</span>
                                    <span className="font-semibold">~45% human-weighted</span>
                                </div>
                                <div className="flex justify-between">
                                    <span>Large Holder (100M tokens):</span>
                                    <span className="font-semibold">~8% human-weighted</span>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Security & Benefits */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    <div className="p-6 bg-gradient-to-r from-red-50 to-orange-50 rounded-lg border border-red-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">🔒 Voting Security</h3>
                        <div className="space-y-3">
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-red-800 mb-1">✅ Human Verification</div>
                                <div className="text-sm text-gray-600">Only verified humans can participate in governance</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-red-800 mb-1">⚡ Flash Loan Protection</div>
                                <div className="text-sm text-gray-600">24-hour waiting period prevents flash loan attacks</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-red-800 mb-1">⏰ Time Delays</div>
                                <div className="text-sm text-gray-600">Execution delays allow for final review of proposals</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-red-800 mb-1">🔍 Transparent Tracking</div>
                                <div className="text-sm text-gray-600">All votes and outcomes are publicly recorded on-chain</div>
                            </div>
                        </div>
                    </div>

                    <div className="p-6 bg-gradient-to-r from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">🎯 Why This System Works</h3>
                        <div className="grid grid-cols-1 gap-2 text-sm">
                            <div className="flex items-center gap-2">
                                <span className="text-green-600">🤝</span>
                                <span><strong>True Democracy:</strong> Every verified human has meaningful voting power</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-blue-600">⚡</span>
                                <span><strong>Efficient Decisions:</strong> Simple majority with clear timelines</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-purple-600">⚖️</span>
                                <span><strong>Balanced Influence:</strong> Large holders get more power, but not overwhelmingly</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-red-600">🔒</span>
                                <span><strong>Secure Process:</strong> Human verification prevents manipulation</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-yellow-600">🏆</span>
                                <span><strong>Loyalty Rewards:</strong> Long-term holders earn time bonuses</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-indigo-600">🛡️</span>
                                <span><strong>Sybil Resistant:</strong> Each wallet requires separate verification</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-teal-600">📊</span>
                                <span><strong>Transparent Results:</strong> All voting data publicly available</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-pink-600">🎯</span>
                                <span><strong>Focused Mission:</strong> Centers on charitable giving and mutual aid</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-orange-600">📈</span>
                                <span><strong>Fair Scaling:</strong> Works from small holders to whales</span>
                            </div>
                            <div className="flex items-center gap-2">
                                <span className="text-emerald-600">🌟</span>
                                <span><strong>Fair Distribution:</strong> Doesn't penalize token distribution</span>
                            </div>
                        </div>
                    </div>
                </div>
            </div>

            {/* Governance Statistics */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-4 gap-4">
                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-purple-600 mb-1">🏛️</div>
                        <div className="text-sm text-gray-600">Decentralized</div>
                        <div className="font-semibold text-gray-800">Governance</div>
                    </div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-blue-600 mb-1">🤖</div>
                        <div className="text-sm text-gray-600">Anti-Bot</div>
                        <div className="font-semibold text-gray-800">Protection</div>
                    </div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-green-600 mb-1">❤️</div>
                        <div className="text-sm text-gray-600">Charity</div>
                        <div className="font-semibold text-gray-800">Focused</div>
                    </div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-orange-600 mb-1">🔍</div>
                        <div className="text-sm text-gray-600">Transparent</div>
                        <div className="font-semibold text-gray-800">Process</div>
                    </div>
                </div>
            </div>

            {/* Quick Actions */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-3 gap-4">
                <ComingSoonButton
                    message="Voting - Phase 2"
                    opacity={0.4}
                >
                    <button className="p-4 bg-purple-50 hover:bg-purple-100 rounded-lg border border-purple-200 transition-colors text-left w-full">
                        <div className="font-semibold text-purple-800 mb-1">🗳️ Vote on Proposals</div>
                        <div className="text-sm text-purple-600">Review and vote on active charity proposals</div>
                    </button>
                </ComingSoonButton>

                <ComingSoonButton
                    message="Proposals - Phase 2"
                    opacity={0.4}
                >
                    <button className="p-4 bg-blue-50 hover:bg-blue-100 rounded-lg border border-blue-200 transition-colors text-left w-full">
                        <div className="font-semibold text-blue-800 mb-1">📝 Create Proposal</div>
                        <div className="text-sm text-blue-600">Submit a new charity for DAO consideration</div>
                    </button>
                </ComingSoonButton>

                <ComingSoonButton
                    message="Verification - Phase 2"
                    opacity={0.4}
                >
                    <button className="p-4 bg-green-50 hover:bg-green-100 rounded-lg border border-green-200 transition-colors text-left w-full">
                        <div className="font-semibold text-green-800 mb-1">✅ Get Verified</div>
                        <div className="text-sm text-green-600">Complete human verification to unlock voting</div>
                    </button>
                </ComingSoonButton>
            </div>

        </div>
    );
};

export default DAOPage;
