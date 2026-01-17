"use client";

import React from "react";
import Image from "next/image";
import { useAccount } from "wagmi";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";
import { MemerConnectPrompt } from "../ui/MemerLoadingCard";

export const BridgeUtility: React.FC = () => {
    const { address } = useAccount();

    if (!address) {
        return (
            <MemerConnectPrompt
                message="Connect your wallet to bridge ETH to Base"
                feature="Bridge Utility"
            />
        );
    }

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🌉 Bridge ETH to Base</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* MEMER is Base-Only Notice */}
                <div className="p-4 bg-amber-50 rounded-lg border-2 border-amber-300">
                    <div className="flex items-start space-x-3">
                        <div className="text-2xl">ℹ️</div>
                        <div>
                            <h4 className="font-semibold text-amber-800 mb-2">MEMER is Base-Only</h4>
                            <div className="text-sm text-amber-700 space-y-1">
                                <p><strong>$MEMER only exists on Base L2</strong> - it cannot be bridged between chains.</p>
                                <p>Use this bridge to move <strong>ETH from Ethereum to Base</strong>, so you can:</p>
                                <ul className="list-disc ml-5 mt-2 space-y-1">
                                    <li>Purchase MEMER on Base DEXs (Uniswap, Aerodrome)</li>
                                    <li>Pay lower gas fees on Base network</li>
                                    <li>Access Base-native DeFi ecosystem</li>
                                </ul>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Superbridge Widget */}
                <div className="relative w-full">
                    <div className="bg-white rounded-lg overflow-hidden shadow-lg">
                        <iframe
                            src="https://superbridge.app/base?widget=true"
                            width="100%"
                            height="650px"
                            style={{ border: 0, borderRadius: '8px' }}
                            title="Superbridge Widget - Bridge ETH to Base"
                            sandbox="allow-scripts allow-same-origin allow-popups allow-forms allow-popups-to-escape-sandbox"
                            allow="clipboard-write"
                            loading="lazy"
                        />
                    </div>
                    <div className="text-center mt-2">
                        <p className="text-xs text-gray-500">
                            Powered by <a href="https://superbridge.app" target="_blank" rel="noopener noreferrer" className="underline hover:text-gray-700">Superbridge</a> - Official Base Bridge
                        </p>
                        <p className="text-xs text-gray-400 mt-1">
                            Note: Some API warnings in console are expected from the embedded widget and don't affect functionality
                        </p>
                    </div>
                </div>

                {/* After-Bridge Next Steps */}
                <div className="p-4 bg-blue-50 rounded-lg border border-blue-200">
                    <h4 className="font-semibold text-blue-800 mb-2">🎯 After Your ETH Arrives on Base</h4>
                    <div className="text-sm text-blue-700 space-y-2">
                        <p className="mb-3">Your ETH will arrive on Base in ~10 minutes. Then you can:</p>
                        <div className="flex flex-col gap-2">
                            <a
                                href="https://app.uniswap.org/#/swap?inputCurrency=ETH&chain=base"
                                target="_blank"
                                rel="noopener noreferrer"
                                className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 transition-colors text-center font-medium flex items-center justify-center gap-2"
                            >
                                <Image
                                    src="/Uniswap_icon_pink.png"
                                    alt="Uniswap"
                                    width={20}
                                    height={20}
                                />
                                Trade $MEMER on Uniswap below or click here to go to Uniswap
                            </a>
                            <a
                                href="https://aerodrome.finance/swap"
                                target="_blank"
                                rel="noopener noreferrer"
                                className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 transition-colors text-center font-medium flex items-center justify-center gap-2"
                            >
                                <Image
                                    src="/Aerodrome_icon.png"
                                    alt="Aerodrome"
                                    width={20}
                                    height={20}
                                />
                                Trade $MEMER on Aerodrome below or click here to go to Aerodrome
                            </a>
                            <a
                                href="/token-holder/trading"
                                className="px-4 py-2 bg-green-600 text-white rounded hover:bg-green-700 transition-colors text-center font-medium"
                            >
                                📊 Use our Trade Validator and Price Converter tools above
                            </a>
                        </div>
                    </div>
                </div>

                {/* Bridge Information */}
                <div className="p-3 bg-gray-50 rounded-lg border border-gray-200">
                    <h4 className="font-semibold text-gray-800 mb-2">💡 Bridge Information</h4>
                    <div className="text-sm text-gray-700 space-y-1">
                        <div>• <strong>Bridge Time:</strong> Minutes for ETH to arrive on Base</div>
                        <div>• <strong>Security:</strong> Approved Base bridge used by Coinbase</div>
                        <div>• <strong>Fees:</strong> Ethereum gas fees + small bridge protocol fee</div>
                        <div>• <strong>Direction:</strong> This bridge supports Ethereum ↔ Base</div>
                        <div>• <strong>Wallet Support:</strong> MetaMask, Coinbase Wallet, WalletConnect, and more</div>
                    </div>
                </div>

                {/* Important Reminders */}
                <div className="p-3 bg-purple-50 rounded-lg border border-purple-200">
                    <h4 className="font-semibold text-purple-800 mb-2">⚠️ Important Reminders</h4>
                    <div className="text-sm text-purple-700 space-y-1">
                        <div>• Always verify you're bridging to the correct network (Base)</div>
                        <div>• Keep some ETH for gas fees on Base (~$0.01-0.30 per transaction)</div>
                        <div>• Double-check transaction details before confirming</div>
                    </div>
                </div>

                {/* Help Section */}
                <div className="p-3 bg-indigo-50 rounded-lg border border-indigo-200">
                    <h4 className="font-semibold text-indigo-800 mb-2">🆘 Need Help?</h4>
                    <div className="text-sm text-indigo-700 space-y-2">
                        <p>If you encounter issues with the bridge:</p>
                        <div className="flex flex-col gap-2 mt-2">
                            <a
                                href="https://superbridge.app/support"
                                target="_blank"
                                rel="noopener noreferrer"
                                className="text-indigo-600 hover:text-indigo-800 underline"
                            >
                                → Superbridge Support Documentation
                            </a>
                            <a
                                href="https://docs.base.org/tools/bridges"
                                target="_blank"
                                rel="noopener noreferrer"
                                className="text-indigo-600 hover:text-indigo-800 underline"
                            >
                                → Base Bridge Documentation
                            </a>
                        </div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
