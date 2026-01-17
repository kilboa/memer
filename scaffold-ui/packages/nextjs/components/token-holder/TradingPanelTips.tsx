"use client";

import { TokenAddressCopy } from "~/components/TokenAddressCopy";

/**
 * Trading tips component for DEX panels
 * Displays helpful tips for wallet connection, token import, and MEMER address
 */
export const TradingPanelTips = () => {
    return (
        <div className="mb-6 bg-gradient-to-r from-blue-50 to-indigo-50 border-2 border-blue-200 rounded-lg p-4">
            <div className="flex items-center gap-2 mb-3">
                <span className="text-xl">💡</span>
                <h3 className="font-semibold text-blue-800">Trading Tips</h3>
            </div>

            <div className="space-y-3 text-sm">
                {/* Wallet Connection Tip */}
                <div className="flex items-start gap-2 p-2 bg-white/60 rounded">
                    <span className="text-lg flex-shrink-0">💼</span>
                    <p className="text-blue-700">
                        <strong>Wallet connection issue?</strong> Scroll down for direct links to this DEX
                    </p>
                </div>

                {/* Token Import Tip */}
                <div className="flex items-start gap-2 p-2 bg-white/60 rounded">
                    <span className="text-lg flex-shrink-0">🔍</span>
                    <p className="text-blue-700">
                        <strong>Don't see $MEMER in your wallet?</strong> Look for the ⋮ (kebab) menu to Import tokens and add $MEMER as a Custom token
                    </p>
                </div>

                {/* Token Address Display */}
                <div className="flex items-start gap-2 p-2 bg-white/60 rounded">
                    <span className="text-lg flex-shrink-0">📋</span>
                    <div className="flex items-center gap-2 flex-wrap">
                        <span className="text-blue-700 font-semibold">Token Address:</span>
                        <TokenAddressCopy variant="full" />
                    </div>
                </div>
            </div>
        </div>
    );
};
