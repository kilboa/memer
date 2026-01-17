"use client";

import React from "react";
import { VestingSchedulePanel } from "~~/components/token-holder/VestingSchedulePanel";
import { LPTokenLockerPanel } from "~~/components/token-holder/LPTokenLockerPanel";
import deployedContracts from "~~/contracts/deployedContracts";

const TrustPage: React.FC = () => {
    return (
        <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
            {/* Header Banner - Consistent with Dashboard */}
            <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                    🔒 Trust Dashboard
                </h1>
                <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                    Monitor vesting schedules, LP token locks, and NFT position locks with verifiable on-chain data that protects the MEMER 么么儿 ecosystem.
                    Complete transparency and security for community trust.
                </p>
            </div>

            {/* Why This Matters - Trader Protection */}
            <div className="mb-8 p-6 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border-2 border-green-300">
                <div className="flex items-start space-x-4">
                    <div className="text-4xl">🛡️</div>
                    <div>
                        <h2 className="text-xl font-bold text-green-800 mb-3">Why This Page Exists: Protecting You From Rug Pulls</h2>
                        <div className="text-sm text-green-700 space-y-3">
                            <p>
                                <strong>For Traders & Investors:</strong> This dashboard proves that $MEMER cannot be rug pulled. Our two-fold protection system locks both team tokens AND liquidity, making it mathematically impossible for founders to exit scam.
                            </p>

                            <div className="pl-4 border-l-4 border-green-400 space-y-2">
                                <p>
                                    <strong>🔒 Protection #1 - Team Token Vesting:</strong> Founding team members and early contributors CANNOT dump their tokens. All team allocations (15% of supply) are locked with a <strong>3-month cliff</strong> (zero tokens available), then vest monthly over 3 additional months. <a href="#token-vesting" className="underline hover:text-green-900 font-semibold">See full vesting details →</a>
                                </p>
                                <p>
                                    <strong>🔐 Protection #2 - Liquidity Token Locking:</strong> When we supplied initial liquidity to Uniswap and Aerodrome, we received LP tokens and NFT positions that represent ownership of that liquidity. These are LOCKED for 6 months with phased unlocks (25% at month 5, 75% at month 6). This means we cannot suddenly remove liquidity and crash the market. <a href="#lp-token-management" className="underline hover:text-green-900 font-semibold">See full LP lock details →</a>
                                </p>
                            </div>

                            <p>
                                <strong>The Problem We're Solving:</strong> In most crypto projects, founders can: (1) dump their personal token holdings to crash the price, or (2) remove liquidity from DEXes making tokens unsellable. Both are forms of "rug pulls" that devastate regular investors.
                            </p>

                            <p>
                                <strong>Our Solution:</strong> MEMER 么么儿 locks BOTH team tokens AND liquidity on-chain using time-locked smart contracts with transparent, verifiable schedules. No exceptions, no backdoors, no trust required - just provable math and blockchain guarantees.
                            </p>
                        </div>
                    </div>
                </div>
            </div>

            {/* Main Grid Layout */}
            <div className="grid grid-cols-1 xl:grid-cols-2 gap-6">
                {/* Vesting Schedule Panel - Left column */}
                <div className="xl:col-span-1">
                    <VestingSchedulePanel />
                </div>

                {/* LP & NFT Lock Monitoring Dashboard - Right column */}
                <div className="xl:col-span-1">
                    <LPTokenLockerPanel />
                </div>
            </div>

            {/* Comprehensive Trust & Security Guide */}
            <div className="mt-12 space-y-8">
                {/* Token Vesting System */}
                <div id="token-vesting" className="p-6 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border border-blue-200">
                    <h2 className="text-2xl font-bold text-memer-dark mb-4">🔒 Token Vesting System</h2>
                    <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-blue-800 mb-2">📅 The 3+3 Vesting Model</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>3-Month Pure Cliff:</strong> Zero token releases during first three months</li>
                                    <li>• <strong>Discrete Monthly Releases:</strong> 33.33% released at months 4, 5, and 6</li>
                                    <li>• <strong>Complete Vesting:</strong> All tokens fully vested by month 6</li>
                                    <li>• <strong>Predictable Schedule:</strong> Clear, predetermined timeline</li>
                                </ul>
                            </div>
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-blue-800 mb-2">👥 Vesting Allocations</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Founding Team:</strong> 100M $MEMER (10% of total supply)</li>
                                    <li>• <strong>Early Contributors:</strong> 50M $MEMER (5% of total supply)</li>
                                    <li>• <strong>Individual Schedules:</strong> Each member receives 3 separate schedules</li>
                                    <li>• <strong>Revocable Terms:</strong> Schedules can be revoked if members leave</li>
                                </ul>
                            </div>
                        </div>
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-blue-800 mb-2">⚙️ Technical Implementation</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Schedule 1:</strong> 33.33% at month 4 (10.368M seconds cliff)</li>
                                    <li>• <strong>Schedule 2:</strong> 33.33% at month 5 (12.96M seconds cliff)</li>
                                    <li>• <strong>Schedule 3:</strong> 33.34% at month 6 (15.552M seconds cliff)</li>
                                    <li>• <strong>Immediate Release:</strong> Instant release after cliff period</li>
                                </ul>
                            </div>
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-blue-800 mb-2">🛡️ Community Protection</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Timelock Governance:</strong> MultiSig Timelock Controller management</li>
                                    <li>• <strong>Transparent Tracking:</strong> All schedules visible on-chain</li>
                                    <li>• <strong>Revocation Capability:</strong> Team accountability measures</li>
                                    <li>• <strong>No Early Release:</strong> No mechanism for early access</li>
                                </ul>
                            </div>
                        </div>
                    </div>
                </div>

                {/* LP Token Management System */}
                <div id="lp-token-management" className="p-6 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                    <h2 className="text-2xl font-bold text-memer-dark mb-4">🔐 LP Token Management System</h2>
                    <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-green-800 mb-2">🏗️ Dual Locking Architecture</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Uniswap V3:</strong> NFT-based liquidity position locking (ERC-721)</li>
                                    <li>• <strong>Aerodrome:</strong> Traditional ERC-20 LP token locking</li>
                                    <li>• <strong>Unified Security:</strong> Equivalent protection across platforms</li>
                                    <li>• <strong>Governance Integration:</strong> MultiSig Timelock Controller</li>
                                </ul>
                            </div>
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-green-800 mb-2">📊 Multi-DEX Distribution</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Uniswap V3:</strong> 320M $MEMER + 1.2 ETH (0.3% tier)</li>
                                    <li>• <strong>Aerodrome V2:</strong> 80M $MEMER + 0.3 ETH (Base-native)</li>
                                    <li>• <strong>Total Liquidity:</strong> 400M $MEMER + 1.5 ETH</li>
                                </ul>
                            </div>
                        </div>
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-green-800 mb-2">⏰ Phased Unlock Schedule</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Total Lock Duration:</strong> 6 months (180 days) from deployment</li>
                                    <li>• <strong>First Unlock (Month 5):</strong> 25% of LP tokens available</li>
                                    <li>• <strong>Second Unlock (Month 6):</strong> Remaining 75% available</li>
                                    <li>• <strong>Predictable Timeline:</strong> Fixed schedule prevents speculation</li>
                                </ul>
                            </div>
                            <div className="p-4 bg-white rounded-lg shadow-sm">
                                <h3 className="font-semibold text-green-800 mb-2">🔧 LPTokenLocker Features</h3>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Role-Based Access:</strong> LOCK_MANAGER & TOKEN_RECOVERY roles</li>
                                    <li>• <strong>Phased Withdrawal:</strong> Automated 25%/75% enforcement</li>
                                    <li>• <strong>Emergency Controls:</strong> Pause/unpause for crisis management</li>
                                    <li>• <strong>Lock Extension:</strong> Up to 365 additional days capability</li>
                                </ul>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Security & Governance Features */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    <div className="p-6 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">🛡️ Security Layers</h3>
                        <div className="space-y-3">
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-purple-800 mb-1">🏛️ Timelock Governance</div>
                                <div className="text-sm text-gray-600">All major LP operations require MultiSig approval with time delays</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-purple-800 mb-1">🔍 Transparent Tracking</div>
                                <div className="text-sm text-gray-600">All lock schedules and releases fully visible on-chain</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-purple-800 mb-1">⏸️ Emergency Pause</div>
                                <div className="text-sm text-gray-600">Ability to pause operations during security incidents</div>
                            </div>
                        </div>
                    </div>

                    <div className="p-6 bg-gradient-to-r from-orange-50 to-red-50 rounded-lg border border-orange-200">
                        <h3 className="text-xl font-bold text-memer-dark mb-4">🎯 Community Benefits</h3>
                        <div className="space-y-3">
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-orange-800 mb-1">🚫 Rug Pull Prevention</div>
                                <div className="text-sm text-gray-600">Locked liquidity cannot be suddenly removed by team</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-orange-800 mb-1">📈 Market Stability</div>
                                <div className="text-sm text-gray-600">Phased unlocks prevent large liquidity shocks</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-orange-800 mb-1">💰 Price Support</div>
                                <div className="text-sm text-gray-600">Guaranteed liquidity maintains healthy trading conditions</div>
                            </div>
                            <div className="p-3 bg-white rounded-lg shadow-sm">
                                <div className="font-semibold text-orange-800 mb-1">🔮 Predictable Schedule</div>
                                <div className="text-sm text-gray-600">Known unlock dates allow market planning</div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Technical Implementation & Monitoring */}
                <div className="p-6 bg-gradient-to-r from-gray-50 to-slate-50 rounded-lg border border-gray-200">
                    <h3 className="text-xl font-bold text-memer-dark mb-4">⚙️ Technical Implementation & Monitoring</h3>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm border-l-4 border-blue-500">
                                <h4 className="font-semibold text-gray-800 mb-2">🔧 Smart Contract Patterns</h4>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Access Control:</strong> OpenZeppelin's role-based permissions</li>
                                    <li>• <strong>Reentrancy Protection:</strong> ReentrancyGuard prevents attacks</li>
                                    <li>• <strong>Safe Transfers:</strong> SafeERC20 library for reliable operations</li>
                                    <li>• <strong>Pausable Operations:</strong> Emergency pause for crisis management</li>
                                    <li>• <strong>Precise Math:</strong> Basis point calculations (10,000 system)</li>
                                    <li>• <strong>Event Logging:</strong> Comprehensive monitoring and transparency</li>
                                </ul>
                            </div>
                        </div>
                        <div className="space-y-4">
                            <div className="p-4 bg-white rounded-lg shadow-sm border-l-4 border-green-500">
                                <h4 className="font-semibold text-gray-800 mb-2">📊 Verification & Monitoring</h4>
                                <ul className="text-sm text-gray-600 space-y-1">
                                    <li>• <strong>Contract Verification:</strong> View source code on Basescan</li>
                                    <li>• <strong>Lock Status Monitoring:</strong> Check schedules and remaining time</li>
                                    <li>• <strong>Unlock Tracking:</strong> Monitor partial withdrawals and balances</li>
                                    <li>• <strong>Role Verification:</strong> Confirm governance roles and permissions</li>
                                    <li>• <strong>Transaction History:</strong> Review all operations and actions</li>
                                    <li>• <strong>Real-time Balances:</strong> Track locked tokens across platforms</li>
                                </ul>
                            </div>
                        </div>
                    </div>
                </div>
            </div>

            {/* Security Features Overview */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-4 gap-4">
                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                    <div className="text-2xl font-bold text-green-600 mb-1">🛡️</div>
                    <div className="text-sm text-gray-600">Smart Contract</div>
                    <div className="font-semibold text-gray-800">Security</div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                    <div className="text-2xl font-bold text-blue-600 mb-1">⏰</div>
                    <div className="text-sm text-gray-600">Timelock</div>
                    <div className="font-semibold text-gray-800">Protection</div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                    <div className="text-2xl font-bold text-purple-600 mb-1">📊</div>
                    <div className="text-sm text-gray-600">Transparent</div>
                    <div className="font-semibold text-gray-800">Operations</div>
                </div>

                <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                    <div className="text-2xl font-bold text-orange-600 mb-1">🔍</div>
                    <div className="text-sm text-gray-600">Public</div>
                    <div className="font-semibold text-gray-800">Verification</div>
                </div>
            </div>

            {/* Verifiable Lock Metrics */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-3 gap-4">
                <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-green-600 mb-1">🔒</div>
                        <div className="text-sm text-gray-600">Vesting</div>
                        <div className="font-semibold text-gray-800">Compliance</div>
                        <div className="text-xs text-gray-500 mt-1">Tokens still locked</div>
                    </div>
                </div>

                <div className="p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-blue-600 mb-1">🔐</div>
                        <div className="text-sm text-gray-600">LP Lock</div>
                        <div className="font-semibold text-gray-800">Status</div>
                        <div className="text-xs text-gray-500 mt-1">Liquidity secured</div>
                    </div>
                </div>

                <div className="p-4 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                    <div className="text-center">
                        <div className="text-2xl font-bold text-purple-600 mb-1">⏰</div>
                        <div className="text-sm text-gray-600">Lock Duration</div>
                        <div className="font-semibold text-gray-800">Remaining</div>
                        <div className="text-xs text-gray-500 mt-1">Until next unlock</div>
                    </div>
                </div>
            </div>

            {/* Security & Transparency Report */}
            <div className="mt-12 p-8 bg-gradient-to-r from-blue-50 via-indigo-50 to-purple-50 rounded-lg border-2 border-blue-300">
                <div className="text-center mb-6">
                    <h2 className="text-3xl font-bold text-memer-dark mb-3">🛡️ Security & Transparency Report</h2>
                    <p className="text-lg text-gray-700 max-w-3xl mx-auto">
                        This is an experimental, speculative utility/meme project, but the contracts are treated seriously. While a formal third‑party audit has not been commissioned yet, the codebase undergoes continuous automated analysis and manual review, and all contracts are open‑source and verified on‑chain..
                    </p>
                </div>

                {/* Security Metrics Grid */}
                <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-8">
                    <div className="p-6 bg-white rounded-lg shadow-md text-center border-l-4 border-green-500">
                        <div className="text-4xl font-bold text-green-600 mb-2">172</div>
                        <div className="text-sm text-gray-600">Contracts</div>
                        <div className="text-xs text-gray-500 mt-1">Analyzed</div>
                    </div>
                    <div className="p-6 bg-white rounded-lg shadow-md text-center border-l-4 border-blue-500">
                        <div className="text-4xl font-bold text-blue-600 mb-2">0</div>
                        <div className="text-sm text-gray-600">Known Critical Issues</div>
                        <div className="text-xs text-gray-500 mt-1">from Current Analysis</div>
                    </div>
                    <div className="p-6 bg-white rounded-lg shadow-md text-center border-l-4 border-purple-500">
                        <div className="text-4xl font-bold text-purple-600 mb-2">100%</div>
                        <div className="text-sm text-gray-600">Open Source</div>
                        <div className="text-xs text-gray-500 mt-1">Verifiable</div>
                    </div>
                    <div className="p-6 bg-white rounded-lg shadow-md text-center border-l-4 border-orange-500">
                        <div className="text-4xl font-bold text-orange-600 mb-2">✓</div>
                        <div className="text-sm text-gray-600">On-Chain</div>
                        <div className="text-xs text-gray-500 mt-1">Verified</div>
                    </div>
                </div>

                {/* Our Security Approach */}
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">
                    <div className="p-6 bg-white rounded-lg shadow-sm">
                        <h3 className="text-xl font-bold text-blue-800 mb-4 flex items-center">
                            <span className="text-2xl mr-2">🔍</span>
                            Automated Security Analysis
                        </h3>
                        <ul className="space-y-3 text-sm text-gray-700">
                            <li className="flex items-start">
                                <span className="text-green-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Slither v0.10.3:</strong> Industry-standard Solidity static analyzer, run regularly during development and before deployments</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-green-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Solhint v5.0.5:</strong> Linting and style enforcement following Cyfrin/Patrick Collins conventions</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-green-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Comprehensive Testing:</strong> Foundry test coverage with edge case scenarios and invariants</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-green-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Verified Contracts:</strong> All production contracts verified on BaseScan for community review</span>
                            </li>
                        </ul>
                    </div>

                    <div className="p-6 bg-white rounded-lg shadow-sm">
                        <h3 className="text-xl font-bold text-purple-800 mb-4 flex items-center">
                            <span className="text-2xl mr-2">🛡️</span>
                            Key Security Features
                        </h3>
                        <ul className="space-y-3 text-sm text-gray-700">
                            <li className="flex items-start">
                                <span className="text-purple-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>ReentrancyGuard:</strong> All external value-transfer functions protected</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-purple-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Access Control:</strong> Owner-only admin functions via OpenZeppelin</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-purple-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Upgradeable:</strong> UUPS proxy pattern with timelock governance to avoid unilateral instant upgrades</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-purple-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Price Feeds:</strong> Chainlink-validated ETH/USD pricing</span>
                            </li>
                            <li className="flex items-start">
                                <span className="text-purple-600 font-bold mr-2 mt-1">✓</span>
                                <span><strong>Rate Limiting:</strong> Multi-tier transaction limits with cooldowns to mitigate abuse</span>
                            </li>
                        </ul>
                    </div>
                </div>

                {/* Our Commitment to Security */}
                <div className="p-6 bg-gradient-to-r from-green-100 to-emerald-100 rounded-lg border-2 border-green-400">
                    <h3 className="text-xl font-bold text-green-900 mb-4 flex items-center">
                        <span className="text-2xl mr-2">🚀</span>
                        Our Commitment to Security
                    </h3>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4 text-sm text-gray-800">
                        <div>
                            <div className="font-semibold text-green-800 mb-2">Post-Launch Security Roadmap:</div>
                            <ul className="space-y-1 list-disc list-inside">
                                <li>
                                    Target commissioning a professional third-party audit once protocol TVL sustains &gt; $1M
                                    and there is sufficient non‑pool treasury/founder capital to fund a reputable firm. Audit costs
                                    will not be taken from user liquidity or pool rewards.
                                </li>
                                <li>
                                    Implement a bug bounty program (e.g., ImmuneFi or Code4rena) as soon as
                                    there is sufficient activity to attract security researchers.
                                </li>
                                <li>
                                    Continue monthly automated security scans, dependency checks, and monitoring of on‑chain activity.
                                </li>
                            </ul>
                        </div>
                        <div>
                            <div className="font-semibold text-green-800 mb-2">Ongoing Security:</div>
                            <ul className="space-y-1 list-disc list-inside">
                                <li>Continuously monitor DeFi security best practices and emerging threats</li>
                                <li>Engage with the security community and incorporate responsible disclosures</li>
                                <li>Maintain a transparent incident response and communication plan if issues are discovered</li>
                            </ul>
                        </div>
                    </div>
                </div>
            </div>

            {/* Quick Actions */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-2 gap-4">
                <button className="p-4 bg-green-50 hover:bg-green-100 rounded-lg border border-green-200 transition-colors text-left">
                    <div className="font-semibold text-green-800 mb-1">🔒 View Vesting Details</div>
                    <div className="text-sm text-green-600">Our vesting contracts clearly outline token release schedules for founders and contributors</div>
                </button>

                <button className="p-4 bg-purple-50 hover:bg-purple-100 rounded-lg border border-purple-200 transition-colors text-left">
                    <div className="font-semibold text-purple-800 mb-1">📊 Verify Contracts</div>
                    <div className="text-sm text-purple-600">Any and all of our Memer ecosystem contracts can be independently verified on-chain. See contract addresses below</div>
                </button>
            </div>


            {/* Enhanced Security Features */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-2 gap-6">
                {/* Team Token Security */}
                <div className="p-6 bg-gradient-to-r from-memer-gold-light to-yellow-50 rounded-lg border border-memer-gold border-opacity-30">
                    <div className="flex items-center mb-4">
                        <div className="w-12 h-12 bg-memer-gold rounded-full flex items-center justify-center mr-4">
                            <svg className="w-6 h-6 text-memer-dark" fill="currentColor" viewBox="0 0 24 24">
                                <path d="M12,1L3,5V11C3,16.55 6.84,21.74 12,23C17.16,21.74 21,16.55 21,11V5L12,1M12,7C13.4,7 14.8,8.6 14.8,10V11H16V16H8V11H9.2V10C9.2,8.6 10.6,7 12,7M12,8.2C11.2,8.2 10.4,8.7 10.4,10V11H13.6V10C13.6,8.7 12.8,8.2 12,8.2Z" />
                            </svg>
                        </div>
                        <h3 className="text-xl font-bold text-memer-dark">🔒 Team Token Security</h3>
                    </div>
                    <ul className="space-y-2 text-sm text-memer-medium">
                        <li className="flex items-start">
                            <span className="text-memer-green font-bold mr-2">✓</span>
                            <span>15% total team allocation (10% team + 5% contributors)</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-memer-green font-bold mr-2">✓</span>
                            <span>3-month cliff period - zero team tokens at launch</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-memer-green font-bold mr-2">✓</span>
                            <span>Monthly vesting over 24 months</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-memer-green font-bold mr-2">✓</span>
                            <span>All vesting contracts publicly verifiable</span>
                        </li>
                    </ul>
                </div>

                {/* Infrastructure Security */}
                <div className="p-6 bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border border-blue-200">
                    <div className="flex items-center mb-4">
                        <div className="w-12 h-12 bg-blue-500 rounded-full flex items-center justify-center mr-4">
                            <svg className="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 24 24">
                                <path d="M12,2A3,3 0 0,1 15,5V11A3,3 0 0,1 12,14A3,3 0 0,1 9,11V5A3,3 0 0,1 12,2M19,11C19,14.53 16.39,17.44 13,17.93V21H11V17.93C7.61,17.44 5,14.53 5,11H7A5,5 0 0,0 12,16A5,5 0 0,0 17,11H19Z" />
                            </svg>
                        </div>
                        <h3 className="text-xl font-bold text-memer-dark">⚙️ Infrastructure Security</h3>
                    </div>
                    <ul className="space-y-2 text-sm text-memer-medium">
                        <li className="flex items-start">
                            <span className="text-blue-600 font-bold mr-2">✓</span>
                            <span>ERC20 standard - battle-tested token infrastructure</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-blue-600 font-bold mr-2">✓</span>
                            <span>OpenZeppelin contracts - audit-centric security</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-blue-600 font-bold mr-2">✓</span>
                            <span>Base L2 - Ethereum security with low costs</span>
                        </li>
                        <li className="flex items-start">
                            <span className="text-blue-600 font-bold mr-2">✓</span>
                            <span>Open-source code - community verifiable</span>
                        </li>
                    </ul>
                </div>
            </div>

            {/* Contract Addresses */}
            <div className="mt-8 p-6 bg-yellow-50 rounded-lg border border-yellow-200">
                <h3 className="text-xl font-bold text-yellow-800 mb-4">📋 Key Contract Addresses</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                    {/* MEMER Token Contract */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">$MEMER Token Contract</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.memerCore?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.memerCore?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">Main ERC20 token contract</div>
                    </div>

                    {/* Vesting Contract */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">Vesting Contract</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.memerVesting?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.memerVesting?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">Verify token release schedules</div>
                    </div>

                    {/* LP Token Locker */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">LP Token Locker</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.lpTokenLocker?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.lpTokenLocker?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">Verify liquidity lock status</div>
                    </div>

                    {/* Uniswap Low Fee Pool */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">Uniswap Pool (0.3%)</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.uniswapLowFeePool?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.uniswapLowFeePool?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">Low fee tier liquidity pool</div>
                    </div>

                    {/* Uniswap High Fee Pool */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">Uniswap Pool (1.0%)</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.uniswapHighFeePool?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.uniswapHighFeePool?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">High fee tier liquidity pool</div>
                    </div>

                    {/* Aerodrome Pool */}
                    <div className="p-3 bg-white rounded border">
                        <div className="flex items-center justify-between mb-2">
                            <div className="font-semibold text-gray-800">Aerodrome Pool</div>
                            <button
                                onClick={() => navigator.clipboard.writeText(deployedContracts.aerodromePool?.address || 'Not deployed')}
                                className="text-xs text-blue-600 hover:text-blue-800 transition-colors"
                            >
                                📋 Copy
                            </button>
                        </div>
                        <div className="text-xs text-gray-600 font-mono break-all mb-1">
                            {deployedContracts.aerodromePool?.address || 'Not deployed on this chain'}
                        </div>
                        <div className="text-xs text-gray-500">Base-native DEX liquidity pool</div>
                    </div>
                </div>

                <div className="mt-4 p-3 bg-yellow-100 rounded border border-yellow-300">
                    <p className="text-sm text-yellow-800">
                        <strong>⚠️ Security Notice:</strong> Always verify contract addresses independently.
                        Never interact with contracts from unverified sources. Click addresses to copy to clipboard.
                    </p>
                </div>
            </div>

        </div>
    );
};

export default TrustPage;
