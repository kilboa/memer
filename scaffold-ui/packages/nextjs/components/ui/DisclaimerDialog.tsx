"use client";

import React, { useState, useEffect } from "react";
import { MemerButton } from "./MemerButton";

interface DisclaimerDialogProps {
    shouldShow?: boolean;
}

const DisclaimerDialog: React.FC<DisclaimerDialogProps> = ({ shouldShow = true }) => {
    const [open, setOpen] = useState(false);

    useEffect(() => {
        // Check if user has already acknowledged the disclaimer
        const hasAcknowledged = localStorage.getItem("scaffoldDisclaimerAcknowledged");

        if (!hasAcknowledged && shouldShow) {
            setOpen(true);
        }
    }, [shouldShow]);

    const handleAcknowledge = () => {
        localStorage.setItem("scaffoldDisclaimerAcknowledged", "true");
        setOpen(false);
    };

    if (!open) return null;

    return (
        <>
            {/* Backdrop */}
            <div className="fixed inset-0 bg-black bg-opacity-50 z-50 flex items-center justify-center p-4">
                {/* Modal */}
                <div className="bg-white rounded-2xl shadow-2xl max-w-2xl w-full max-h-[90vh] overflow-y-auto">
                    {/* Header */}
                    <div className="bg-memer-gold-light rounded-t-2xl p-6 text-center border-b-2 border-memer-gold">
                        <h2 className="text-2xl md:text-3xl font-bold text-memer-dark font-memer-serif">
                            🚨 IMPORTANT UTILITY TOKEN NOTICE
                        </h2>
                    </div>

                    {/* Content */}
                    <div className="p-6 space-y-6">
                        {/* Utility Token Notice */}
                        <div className="bg-memer-gold-light rounded-lg p-4 border-l-4 border-memer-gold">
                            <h3 className="font-bold text-lg text-memer-dark mb-2">
                                Utility Token Purpose
                            </h3>
                            <p className="text-memer-dark text-sm leading-relaxed">
                                <strong>$MEMER is a utility token designed for cultural participation and community engagement, NOT an investment or security.</strong> This dashboard enables you to manage your tokens for utility purposes within our ecosystem, not for profit expectations.
                            </p>
                        </div>

                        {/* Trading System Warning */}
                        <div className="bg-red-50 rounded-lg p-4 border-l-4 border-red-400">
                            <h3 className="font-bold text-lg text-red-800 mb-2">
                                Trading System Notice
                            </h3>
                            <p className="text-red-700 text-sm leading-relaxed mb-3">
                                $MEMER operates a tier-based trading system with transaction limits, cooldown periods, and graduation requirements. All trades are subject to tier restrictions that limit transaction sizes ($50-$1,000) and daily net positions.
                            </p>
                            <ul className="text-red-700 text-sm space-y-1 ml-4">
                                <li>• <strong>Retail Tier:</strong> $50-$250 transaction limits</li>
                                <li>• <strong>Verified Tier:</strong> $250-$500 transaction limits</li>
                                <li>• <strong>Institutional Tier:</strong> $500-$1,000 transaction limits</li>
                                <li>• <strong>Cooldown Periods:</strong> Required between transactions</li>
                            </ul>
                        </div>

                        {/* Dashboard Context */}
                        <div className="bg-blue-50 rounded-lg p-4 border-l-4 border-blue-400">
                            <h3 className="font-bold text-lg text-blue-800 mb-2">
                                Dashboard Responsibilities
                            </h3>
                            <p className="text-blue-700 text-sm leading-relaxed">
                                This dashboard provides access to wallet management, trading functions, and governance participation. You are solely responsible for:
                            </p>
                            <ul className="text-blue-700 text-sm space-y-1 ml-4 mt-2">
                                <li>• Securing your wallet and private keys</li>
                                <li>• Understanding tier restrictions before trading</li>
                                <li>• Compliance with your local regulations</li>
                                <li>• All transaction decisions and outcomes</li>
                            </ul>
                        </div>

                        {/* Risk Disclosure */}
                        <div className="bg-yellow-50 rounded-lg p-4 border-l-4 border-yellow-400">
                            <h3 className="font-bold text-lg text-yellow-800 mb-2">
                                Risks & Responsibilities
                            </h3>
                            <p className="text-yellow-700 text-sm leading-relaxed">
                                Cryptocurrency and DeFi activities carry inherent risks including total loss, market volatility, smart contract vulnerabilities, and regulatory uncertainty. You acknowledge these risks and accept full responsibility for any resulting losses.
                            </p>
                        </div>

                        {/* Regulatory Notice */}
                        <div className="bg-purple-50 rounded-lg p-4 border-l-4 border-purple-400">
                            <h3 className="font-bold text-lg text-purple-800 mb-2">
                                Geographic Restrictions & Compliance
                            </h3>
                            <p className="text-purple-700 text-sm leading-relaxed">
                                This dashboard is not directed toward persons in jurisdictions where cryptocurrency activities are prohibited. You must consult local laws and ensure compliance before proceeding. Neither the MEMER development team nor ecosystem participants provide investment advice.
                            </p>
                        </div>

                        {/* Final Acknowledgment */}
                        <div className="bg-gray-50 rounded-lg p-4 text-center">
                            <p className="text-gray-700 text-sm font-semibold mb-4">
                                By proceeding, you acknowledge understanding $MEMER's utility purpose, the tier-based trading system, and accept all associated risks and responsibilities.
                            </p>

                            <div className="flex items-center justify-center gap-2 mb-4">
                                <div className="text-memer-gold text-xl">✓</div>
                                <span className="text-memer-dark font-semibold">
                                    I understand and agree to these terms
                                </span>
                            </div>
                        </div>
                    </div>

                    {/* Footer */}
                    <div className="p-6 bg-gray-50 rounded-b-2xl text-center">
                        <MemerButton
                            variant="primary"
                            size="lg"
                            onClick={handleAcknowledge}
                            className="px-8 py-3"
                        >
                            I Understand - Access Dashboard
                        </MemerButton>
                    </div>
                </div>
            </div>
        </>
    );
};

export default DisclaimerDialog;
