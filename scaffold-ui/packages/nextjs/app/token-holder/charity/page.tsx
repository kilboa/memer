"use client";

import React, { useState, useEffect } from "react";
import { CharityImpactDashboard } from "~~/components/token-holder/CharityImpactDashboard";
import { DonationInterface } from "~~/components/token-holder/DonationInterface";
import { ComingSoonCard, ComingSoonButton } from "~~/components/ui/ComingSoonWrapper";

const CharityPage: React.FC = () => {
    const [isTaxNoticeExpanded, setIsTaxNoticeExpanded] = useState(true);
    const [isPartnershipExpanded, setIsPartnershipExpanded] = useState(true);
    const [isMobile, setIsMobile] = useState(false);

    useEffect(() => {
        const checkMobile = () => {
            setIsMobile(window.innerWidth < 768);
        };

        checkMobile();
        window.addEventListener('resize', checkMobile);
        return () => window.removeEventListener('resize', checkMobile);
    }, []);

    return (
        <div className="container mx-auto px-4 py-8">
            {/* Header Banner - Consistent with Dashboard */}
            <div className="bg-memer-gold-light rounded-memer-card p-6 text-center mb-8">
                <h1 className="text-2xl md:text-4xl lg:text-5xl font-bold mb-4">
                    ❤️ Mutual Aid & Philanthropy
                </h1>
                <div className="w-24 h-1 bg-memer-gold-light mx-auto mb-4 rounded-full"></div>
                <p className="text-base md:text-lg max-w-3xl mx-auto text-memer-text-secondary">
                    Support verified charities with automatic donation matching from the community vault and transparent tracking.
                    Building global mutual aid networks through democratic philanthropy.
                </p>
            </div>

            {/* Comprehensive Tax Notice */}
            <div className="mb-6 p-8 bg-yellow-50 rounded-2xl border-2 border-yellow-200 shadow-sm">
                <div className="text-center mb-6">
                    <h3 className="text-xl font-bold text-yellow-800 mb-2 flex items-center justify-center gap-2">
                        🚨 IMPORTANT TAX NOTICE
                    </h3>
                    <p className="text-lg font-semibold text-yellow-800">
                        MEMER 么么儿 DAO charitable donations are NOT tax-deductible in ANY jurisdiction.
                    </p>
                </div>

                {/* Mobile compression toggle */}
                {isMobile && (
                    <div className="text-center mb-4">
                        <button
                            onClick={() => setIsTaxNoticeExpanded(!isTaxNoticeExpanded)}
                            className="text-yellow-700 font-medium text-sm flex items-center justify-center gap-2 mx-auto hover:text-yellow-900 transition-colors"
                        >
                            {isTaxNoticeExpanded ? 'Show Less' : 'Show More'}
                            <span className="text-lg">
                                {isTaxNoticeExpanded ? '▲' : '▼'}
                            </span>
                        </button>
                    </div>
                )}

                {/* Collapsible content */}
                <div className={`${isMobile && !isTaxNoticeExpanded ? 'hidden' : 'block'}`}>
                    {/* Educational Disclaimer */}
                    <div className="mb-6 text-center">
                        <p className="text-sm text-yellow-800 leading-relaxed">
                            This information is for educational purposes only and is not tax advice. We are not financial advisors, tax accountants, or attorneys and we do not offer tax advice. Every person's situation is different.
                        </p>
                    </div>

                    {/* Two Column Tax Information */}
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">
                        <div>
                            <h4 className="text-base font-semibold text-yellow-800 mb-3">
                                Why donations aren't tax-deductible:
                            </h4>
                            <ul className="text-sm text-yellow-800 space-y-2 pl-4">
                                <li>• MEMER 么么儿 DAO lacks required charitable organization status (501(c)(3) in US)</li>
                                <li>• Anonymous/pseudonymous giving eliminates required donor documentation</li>
                                <li>• DAO treasury donations are collective, not individual charitable contributions</li>
                                <li>• MEMER 么么儿 is classified as property, not currency, requiring complex tax documentation</li>
                            </ul>
                        </div>

                        <div>
                            <h4 className="text-base font-semibold text-yellow-800 mb-3">
                                For tax-deductible charitable giving, consider:
                            </h4>
                            <ul className="text-sm text-yellow-800 space-y-2 pl-4">
                                <li>• Direct donations to qualified 501(c)(3) organizations</li>
                                <li>• Established crypto charity platforms (
                                    <a
                                        href="https://thegivingblock.com/"
                                        target="_blank"
                                        rel="noopener noreferrer"
                                        className="text-memer-gold hover:text-yellow-600 font-medium underline"
                                    >
                                        The Giving Block
                                    </a>, <a
                                        href="https://endaoment.org/"
                                        target="_blank"
                                        rel="noopener noreferrer"
                                        className="text-memer-gold hover:text-yellow-600 font-medium underline"
                                    >
                                        Endaoment
                                    </a>)</li>
                                <li>• Traditional donor-advised funds</li>
                            </ul>
                        </div>
                    </div>

                    <div className="text-center p-4 bg-yellow-100 rounded-lg border border-yellow-300">
                        <p className="text-sm text-yellow-800 mb-3 font-semibold">
                            <strong>Please consult a qualified tax professional</strong> regarding your specific circumstances and charitable giving strategy.
                        </p>
                        <a
                            href="/docs/tax-implications"
                            className="text-memer-gold hover:text-yellow-600 font-semibold text-sm border-b border-memer-gold hover:border-yellow-600 transition-colors"
                        >
                            Learn More About Tax Implications →
                        </a>
                    </div>
                </div>
            </div>

            {/* Partnership & Logo Disclaimer */}
            <div className="mb-8 p-6 bg-blue-50 rounded-lg border border-blue-200">
                <div className="text-center">
                    {/* Mobile compression toggle */}
                    {isMobile && (
                        <button
                            onClick={() => setIsPartnershipExpanded(!isPartnershipExpanded)}
                            className="text-blue-700 font-medium text-sm flex items-center justify-center gap-2 mx-auto mb-4 hover:text-blue-900 transition-colors"
                        >
                            Partnership & Logo Disclaimer
                            <span className="text-lg">
                                {isPartnershipExpanded ? '▲' : '▼'}
                            </span>
                        </button>
                    )}

                    {/* Content */}
                    <div className={`${isMobile && !isPartnershipExpanded ? 'hidden' : 'block'}`}>
                        {!isMobile && (
                            <h4 className="text-lg font-semibold text-blue-800 mb-3">
                                Partnership & Logo Disclaimer
                            </h4>
                        )}
                        <p className="text-sm text-blue-700 leading-relaxed">
                            The organizations displayed on this page are not official partners of MEMER 么么儿. We do not represent, endorse, or speak for these charities in any capacity. Organization names and logos are shown for educational purposes only as examples of verified nonprofits that our community founders have personally supported. Display of logos does not imply endorsement by these organizations of MEMER 么么儿 or our platform.
                        </p>
                    </div>
                </div>
            </div>

            {/* Main Grid Layout */}
            <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
                {/* Impact Dashboard - Left columns */}
                <div className="xl:col-span-2">
                    <ComingSoonCard
                        message="Your Charity Impact - Coming Soon"
                    >
                        <CharityImpactDashboard />
                    </ComingSoonCard>
                </div>

                {/* Donation Interface - Right column */}
                <div className="xl:col-span-1">
                    <ComingSoonCard
                        message="Make a Donation - Coming Soon"
                    >
                        <DonationInterface />
                    </ComingSoonCard>
                </div>
            </div>

            {/* Educational Section */}
            <ComingSoonCard
                message="Understanding Charity Operations - Coming Soon"
                className="mt-12"
            >
                <div className="p-6 bg-gradient-to-r from-green-50 to-blue-50 rounded-lg border border-green-200">
                    <h2 className="text-2xl font-bold text-memer-dark mb-4">🎓 Understanding Charity Operations</h2>
                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <h3 className="font-semibold text-memer-dark mb-2">💝 Donation Process</h3>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• $MEMER tokens converted to USD at market price</li>
                                <li>• Instant processing on Base network</li>
                                <li>• Low transaction fees (~$0.01)</li>
                                <li>• Automatic donation receipts</li>
                            </ul>
                        </div>

                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <h3 className="font-semibold text-memer-dark mb-2">🤝 Matching Program</h3>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• Community-funded matching pool</li>
                                <li>• Percentage-based matching rates</li>
                                <li>• Maximum match limits per donation</li>
                                <li>• Round-based distribution cycles</li>
                            </ul>
                        </div>

                        <div className="p-4 bg-white rounded-lg shadow-sm">
                            <h3 className="font-semibold text-memer-dark mb-2">✅ Charity Verification</h3>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• DAO governance approval process</li>
                                <li>• Legal entity verification</li>
                                <li>• Impact reporting requirements</li>
                                <li>• Continuous monitoring</li>
                            </ul>
                        </div>
                    </div>

                    <div className="mt-6 p-4 bg-memer-gold bg-opacity-10 rounded-lg border border-memer-gold border-opacity-30">
                        <h4 className="font-semibold text-memer-dark mb-2">💡 Donation Flow</h4>
                        <p className="text-sm text-gray-700">
                            <strong>1. Select Charity:</strong> Choose from DAO-approved verified charities<br />
                            <strong>2. Set Amount:</strong> Enter donation in USD or $MEMER tokens<br />
                            <strong>3. Preview Impact:</strong> See matching calculation and total impact<br />
                            <strong>4. Confirm Transaction:</strong> Submit donation with low Base network fees
                        </p>
                    </div>
                </div>
            </ComingSoonCard>

            {/* Charity Categories */}
            <ComingSoonCard
                message="Charity Categories - Coming Soon"
                className="mt-8"
            >
                <div className="grid grid-cols-1 md:grid-cols-5 gap-4">
                    <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                        <div className="text-2xl font-bold text-blue-600 mb-1">🏥</div>
                        <div className="text-sm text-gray-600">Health &</div>
                        <div className="font-semibold text-gray-800">Medical</div>
                    </div>

                    <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                        <div className="text-2xl font-bold text-green-600 mb-1">📚</div>
                        <div className="text-sm text-gray-600">Education &</div>
                        <div className="font-semibold text-gray-800">Learning</div>
                    </div>

                    <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                        <div className="text-2xl font-bold text-teal-600 mb-1">🌍</div>
                        <div className="text-sm text-gray-600">Environment &</div>
                        <div className="font-semibold text-gray-800">Climate</div>
                    </div>

                    <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                        <div className="text-2xl font-bold text-orange-600 mb-1">🍽️</div>
                        <div className="text-sm text-gray-600">Food &</div>
                        <div className="font-semibold text-gray-800">Nutrition</div>
                    </div>

                    <div className="p-4 bg-white rounded-lg shadow-sm border border-gray-200 text-center">
                        <div className="text-2xl font-bold text-purple-600 mb-1">🏠</div>
                        <div className="text-sm text-gray-600">Housing &</div>
                        <div className="font-semibold text-gray-800">Shelter</div>
                    </div>
                </div>
            </ComingSoonCard>

            {/* Impact Statistics */}
            <ComingSoonCard
                message="Impact Statistics - Coming Soon"
                className="mt-8"
            >
                <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
                    <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-green-600 mb-1">💝</div>
                            <div className="text-sm text-gray-600">Total</div>
                            <div className="font-semibold text-gray-800">Donations</div>
                        </div>
                    </div>

                    <div className="p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-blue-600 mb-1">🤝</div>
                            <div className="text-sm text-gray-600">Matching</div>
                            <div className="font-semibold text-gray-800">Amplification</div>
                        </div>
                    </div>

                    <div className="p-4 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-purple-600 mb-1">✅</div>
                            <div className="text-sm text-gray-600">Verified</div>
                            <div className="font-semibold text-gray-800">Charities</div>
                        </div>
                    </div>

                    <div className="p-4 bg-gradient-to-r from-orange-50 to-red-50 rounded-lg border border-orange-200">
                        <div className="text-center">
                            <div className="text-2xl font-bold text-orange-600 mb-1">🌟</div>
                            <div className="text-sm text-gray-600">Community</div>
                            <div className="font-semibold text-gray-800">Impact</div>
                        </div>
                    </div>
                </div>
            </ComingSoonCard>

            {/* Quick Actions */}
            <div className="mt-8 grid grid-cols-1 md:grid-cols-3 gap-4">
                <ComingSoonButton
                    message="Donations - Phase 2"
                >
                    <button className="p-4 bg-green-50 hover:bg-green-100 rounded-lg border border-green-200 transition-colors text-left w-full">
                        <div className="font-semibold text-green-800 mb-1">💝 Make a Donation</div>
                        <div className="text-sm text-green-600">Support verified charities with $MEMER tokens</div>
                    </button>
                </ComingSoonButton>

                <ComingSoonButton
                    message="Browse - Phase 2"
                >
                    <button className="p-4 bg-blue-50 hover:bg-blue-100 rounded-lg border border-blue-200 transition-colors text-left w-full">
                        <div className="font-semibold text-blue-800 mb-1">🔍 Browse Charities</div>
                        <div className="text-sm text-blue-600">Explore all approved charitable organizations</div>
                    </button>
                </ComingSoonButton>

                <ComingSoonButton
                    message="Tracking - Phase 2"
                >
                    <button className="p-4 bg-purple-50 hover:bg-purple-100 rounded-lg border border-purple-200 transition-colors text-left w-full">
                        <div className="font-semibold text-purple-800 mb-1">📊 Track Impact</div>
                        <div className="text-sm text-purple-600">View your donation history and impact metrics</div>
                    </button>
                </ComingSoonButton>
            </div>

            {/* Charity Governance */}
            <div className="mt-8 p-6 bg-gray-50 rounded-lg border border-gray-200">
                <h3 className="text-xl font-bold text-memer-dark mb-4">🗳️ Charity Governance</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                    <div>
                        <h4 className="font-semibold text-gray-800 mb-2">Charity Approval Process</h4>
                        <ul className="text-sm text-gray-600 space-y-1">
                            <li>• Community members propose new charities</li>
                            <li>• DAO governance votes on approval</li>
                            <li>• Legal verification and due diligence</li>
                            <li>• Ongoing monitoring and reporting</li>
                        </ul>
                    </div>

                    <div>
                        <h4 className="font-semibold text-gray-800 mb-2">Matching Pool Management</h4>
                        <ul className="text-sm text-gray-600 space-y-1">
                            <li>• Community-funded matching reserves</li>
                            <li>• Transparent allocation algorithms</li>
                            <li>• Round-based distribution cycles</li>
                            <li>• Impact-based optimization</li>
                        </ul>
                    </div>
                </div>
            </div>

            {/* Security & Transparency */}
            <div className="mt-8 p-6 bg-gradient-to-r from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                <h3 className="text-xl font-bold text-indigo-800 mb-4">🔒 Security & Transparency</h3>
                <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
                    <div className="text-center">
                        <div className="text-3xl mb-2">🛡️</div>
                        <h4 className="font-semibold text-indigo-800 mb-2">Smart Contract Security</h4>
                        <p className="text-sm text-indigo-600">
                            All donation flows secured by audited smart contracts with multi-signature controls
                        </p>
                    </div>

                    <div className="text-center">
                        <div className="text-3xl mb-2">📊</div>
                        <h4 className="font-semibold text-indigo-800 mb-2">Transparent Tracking</h4>
                        <p className="text-sm text-indigo-600">
                            Every donation tracked on-chain with public visibility and impact reporting
                        </p>
                    </div>

                    <div className="text-center">
                        <div className="text-3xl mb-2">✅</div>
                        <h4 className="font-semibold text-indigo-800 mb-2">Verified Recipients</h4>
                        <p className="text-sm text-indigo-600">
                            All charities undergo rigorous verification and ongoing compliance monitoring
                        </p>
                    </div>
                </div>
            </div>
        </div>
    );
};

export default CharityPage;
