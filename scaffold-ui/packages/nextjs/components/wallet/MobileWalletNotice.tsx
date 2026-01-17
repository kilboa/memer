"use client";

import { useEffect, useState } from "react";

/**
 * MobileWalletNotice - Displays helpful messaging for iOS/mobile wallet limitations
 * 
 * Known Issue: iOS Safari doesn't properly handle deep links for MetaMask, Rainbow, Ledger
 * Solution: Inform users of alternatives while keeping all wallet options available
 */
export const MobileWalletNotice = () => {
    const [showNotice, setShowNotice] = useState(false);

    useEffect(() => {
        // Detect mobile devices
        const isMobile = /iPhone|iPad|iPod|Android/i.test(navigator.userAgent);
        const isMetaMaskBrowser = typeof window.ethereum !== 'undefined' && window.ethereum.isMetaMask;
        const isInAppBrowser = /(Instagram|FBAN|FBAV|Twitter)/i.test(navigator.userAgent);

        // Show notice on mobile Safari/Chrome, but not in wallet app browsers
        if (isMobile && !isMetaMaskBrowser && !isInAppBrowser) {
            setShowNotice(true);
        }
    }, []);

    if (!showNotice) return null;

    return (
        <div className="fixed bottom-4 left-4 right-4 z-50 md:left-auto md:right-4 md:max-w-md">
            <div className="bg-blue-50 border-l-4 border-blue-500 p-4 rounded-lg shadow-lg">
                <div className="flex items-start">
                    <div className="flex-shrink-0">
                        <svg className="h-5 w-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                            <path fillRule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clipRule="evenodd" />
                        </svg>
                    </div>
                    <div className="ml-3 flex-1">
                        <p className="text-sm font-medium text-blue-800">
                            📱 Mobile Wallet Connection
                        </p>
                        <div className="mt-2 text-sm text-blue-700">
                            <p className="mb-2"><strong>✅ Recommended:</strong> Use WalletConnect or Coinbase Wallet</p>
                            <details className="mt-2">
                                <summary className="cursor-pointer font-medium hover:text-blue-900">
                                    Why WalletConnect?
                                </summary>
                                <ul className="mt-2 ml-4 list-disc space-y-1 text-xs">
                                    <li>Works with MetaMask, Rainbow, Trust Wallet, and 100+ wallets</li>
                                    <li>Best compatibility across all mobile browsers (Safari, Chrome, Firefox, etc.)</li>
                                    <li>Scan QR code or choose from wallet list for easy connection</li>
                                    <li>Direct wallet links don't work well on mobile browsers</li>
                                </ul>
                            </details>
                        </div>
                    </div>
                    <button
                        onClick={() => setShowNotice(false)}
                        className="ml-3 flex-shrink-0 text-blue-500 hover:text-blue-700"
                    >
                        <svg className="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                            <path fillRule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clipRule="evenodd" />
                        </svg>
                    </button>
                </div>
            </div>
        </div>
    );
};
