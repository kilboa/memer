"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { MemerH1, MemerH2, MemerBody, MemerAccentLine } from "~/components/ui/Typography";
import { MemerCard } from "~/components/ui/MemerCard";
import { BridgeUtility } from "~/components/token-holder/BridgeUtility";
import { TradeValidator } from "~/components/token-holder/TradeValidator";
import { ConversionCalculator } from "~/components/token-holder/ConversionCalculator";
import { TradingWarningModal } from "~/components/token-holder/TradingWarningModal";
import { TradingPanelTips } from "~/components/token-holder/TradingPanelTips";
import { useTradingWarningModal, useScrollTriggerModal } from "~/hooks/memer/useTradingWarningModal";
import { useDEXTools } from "~/hooks/memer/useDEXTools";
import { useDEXUrls } from "~/hooks/memer/useDEXUrls";
import DisclaimerDialog from "~/components/ui/DisclaimerDialog";
import deployedContracts from "~~/contracts/deployedContracts";
import { Address } from "~/components/scaffold-eth";

// Note: TradingPoolCards component removed - pool data now displayed in DEXToolsIntegration component

// Table of Contents Component
const TableOfContents = () => {
    const scrollToSection = (sectionId: string) => {
        const element = document.getElementById(sectionId);
        if (element) {
            element.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }
    };

    return (
        <div className="mb-8">
            <MemerCard className="p-6 bg-gradient-to-r from-blue-50 to-purple-50 border-2 border-blue-200">
                <div className="text-center mb-4">
                    <h3 className="text-lg font-bold text-blue-800 mb-2">📋 What's Available on This Page</h3>
                    <p className="text-sm text-blue-600">Click any section to jump directly there</p>
                </div>

                <div className="space-y-3">
                    {/* Top Row - High Priority Tools */}
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                        <button
                            onClick={() => scrollToSection('validator-section')}
                            className="p-3 bg-white rounded-lg border-2 border-green-300 hover:border-green-500 hover:shadow-md transition-all text-left group"
                        >
                            <div className="text-2xl mb-1 group-hover:scale-110 transition-transform">🔍</div>
                            <div className="font-semibold text-green-800">Trade Validator</div>
                            <div className="text-xs text-green-600">Pre-trade validation tool</div>
                        </button>

                        <button
                            onClick={() => scrollToSection('converter-section')}
                            className="p-3 bg-white rounded-lg border-2 border-green-300 hover:border-green-500 hover:shadow-md transition-all text-left group"
                        >
                            <div className="text-2xl mb-1 group-hover:scale-110 transition-transform">💱</div>
                            <div className="font-semibold text-green-800">Price Converter</div>
                            <div className="text-xs text-green-600">$MEMER ↔ USD calculator</div>
                        </button>
                    </div>

                    {/* Second Row - Bridge & Trading */}
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
                        <button
                            onClick={() => scrollToSection('bridge-section')}
                            className="p-3 bg-white rounded-lg border border-blue-200 hover:border-blue-400 hover:shadow-md transition-all text-left group"
                        >
                            <div className="mb-1 group-hover:scale-110 transition-transform">
                                <img src="/Superbridge.png" alt="Superbridge" className="w-8 h-8 object-contain" />
                            </div>
                            <div className="font-semibold text-blue-800">Bridge on Superbridge</div>
                            <div className="text-xs text-blue-600">Ethereum ↔ Base</div>
                        </button>

                        <button
                            onClick={() => scrollToSection('uniswap-section')}
                            className="p-3 bg-white rounded-lg border border-blue-200 hover:border-blue-400 hover:shadow-md transition-all text-left group"
                        >
                            <div className="mb-1 group-hover:scale-110 transition-transform">
                                <img src="/Uniswap_icon_pink.png" alt="Uniswap" className="w-8 h-8 object-contain" />
                            </div>
                            <div className="font-semibold text-blue-800">Uniswap Trading</div>
                            <div className="text-xs text-blue-600">Leading DEX</div>
                        </button>

                        <button
                            onClick={() => scrollToSection('aerodrome-section')}
                            className="p-3 bg-white rounded-lg border border-blue-200 hover:border-blue-400 hover:shadow-md transition-all text-left group"
                        >
                            <div className="mb-1 group-hover:scale-110 transition-transform">
                                <img src="/Aerodrome_icon.png" alt="Aerodrome" className="w-8 h-8 object-contain" />
                            </div>
                            <div className="font-semibold text-blue-800">Aerodrome Trading</div>
                            <div className="text-xs text-blue-600">Base-native DEX</div>
                        </button>
                    </div>
                </div>
            </MemerCard>
        </div>
    );
};

// Collapsible Section Component
const CollapsibleSection = ({
    id,
    title,
    icon,
    preview,
    children,
    defaultExpanded = false,
    priority = "normal"
}: {
    id: string;
    title: string;
    icon: string;
    preview: string;
    children: React.ReactNode;
    defaultExpanded?: boolean;
    priority?: "high" | "normal" | "low";
}) => {
    const [isExpanded, setIsExpanded] = useState(defaultExpanded);

    const priorityStyles = {
        high: "border-2 border-green-300 bg-gradient-to-r from-green-50 to-emerald-50",
        normal: "border border-blue-200 bg-gradient-to-r from-blue-50 to-purple-50",
        low: "border border-gray-200 bg-gradient-to-r from-gray-50 to-slate-50"
    };

    const priorityTextStyles = {
        high: "text-green-800",
        normal: "text-blue-800",
        low: "text-gray-800"
    };

    return (
        <div id={id} className="mb-6">
            <MemerCard className={`overflow-hidden ${priorityStyles[priority]}`}>
                <button
                    onClick={() => setIsExpanded(!isExpanded)}
                    className="w-full p-6 text-left hover:bg-white/50 transition-colors"
                >
                    <div className="flex items-center justify-between">
                        <div className="flex items-center space-x-4">
                            <div className="text-3xl">{icon}</div>
                            <div>
                                <h3 className={`text-xl font-bold ${priorityTextStyles[priority]}`}>
                                    {title}
                                </h3>
                                <p className={`text-sm ${priorityTextStyles[priority]} opacity-75`}>
                                    {preview}
                                </p>
                            </div>
                        </div>
                        <div className={`text-2xl transition-transform duration-200 ${isExpanded ? 'rotate-180' : ''}`}>
                            ⌄
                        </div>
                    </div>
                </button>

                <div className={`transition-all duration-300 ease-in-out ${isExpanded ? 'max-h-none opacity-100' : 'max-h-0 opacity-0 overflow-hidden'
                    }`}>
                    <div className="px-6 pb-6">
                        {children}
                    </div>
                </div>
            </MemerCard>
        </div>
    );
};

export default function TradingPage() {
    const { isOpen, dexName, handleContinue, handleClose } = useTradingWarningModal();
    const { checkScrollTrigger } = useScrollTriggerModal();
    const { avgPrice } = useDEXTools();
    const { uniswapUrl, aerodromeUrl, isReady } = useDEXUrls();

    // Set up scroll listener for iframe sections
    useEffect(() => {
        const handleScroll = () => {
            checkScrollTrigger("uniswap-section", "Uniswap");
            checkScrollTrigger("aerodrome-section", "Aerodrome");
        };

        window.addEventListener("scroll", handleScroll);
        return () => window.removeEventListener("scroll", handleScroll);
    }, [checkScrollTrigger]);

    // Generate dynamic preview text for pool prices
    const getPoolPreview = () => {
        if (avgPrice > 0) {
            return `Current: ~$${avgPrice.toFixed(8)} | Retail: ~3.3M MEMER | Verified: ~13.2M MEMER`;
        }
        return "Real-time pool prices with tier-based trading amount calculations";
    };

    return (
        <>
            <DisclaimerDialog />
            <div className="min-h-screen bg-memer-bg-light">
                <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
                    {/* Hero Section */}
                    <div className="bg-memer-gold-light rounded-memer-card p-8 mb-8 text-center">
                        <div className="flex flex-col sm:flex-row items-center justify-center gap-4 mb-4">
                            <div className="relative w-16 h-16 sm:w-20 sm:h-20">
                                <Image
                                    src="/MemerLogo.png"
                                    alt="Memer Logo"
                                    fill
                                    className="object-contain"
                                />
                            </div>
                            <MemerH1 className="!mb-0">
                                Trade $MEMER
                            </MemerH1>
                        </div>
                        <MemerAccentLine className="mb-6" />
                        <div className="mb-6">
                            <div className="text-sm font-bold text-memer-text-secondary mb-1">MEMER 么么儿 CORE CONTRACT</div>
                            <div className="flex justify-center">
                                <div className="p-2 bg-white/50 rounded flex items-center gap-3 max-w-full">
                                    <div className="break-all text-xs sm:text-sm">
                                        <Address address={deployedContracts.memerCore?.address} format={false} />
                                    </div>
                                    <button
                                        onClick={() => {
                                            if (deployedContracts.memerCore?.address) {
                                                navigator.clipboard.writeText(deployedContracts.memerCore.address);
                                            }
                                        }}
                                        className="text-blue-600 hover:text-blue-800 transition-colors p-1"
                                        title="Copy Address"
                                    >
                                        📋
                                    </button>
                                </div>
                            </div>
                        </div>
                        <MemerBody className="text-xl max-w-3xl mx-auto">
                            Access decentralized trading through Uniswap and Aerodrome.
                            Trade $MEMER tokens directly from our integrated trading interfaces.
                        </MemerBody>
                    </div>

                    {/* Utility Token Disclaimer */}
                    <div className="mb-8">
                        <div className="bg-amber-50 border-2 border-amber-200 rounded-memer-card p-6 text-center">
                            <MemerBody className="text-amber-800 font-semibold mb-2 text-lg">
                                ⚠️ IMPORTANT UTILITY TOKEN NOTICE
                            </MemerBody>
                            <MemerBody className="text-amber-700 leading-relaxed">
                                $MEMER is a utility token for cultural participation and community engagement, NOT an investment or security.
                                Cryptocurrency activities carry inherent risks including total loss. You are solely responsible for compliance
                                with laws in your jurisdiction. This is not investment advice.
                            </MemerBody>
                        </div>
                    </div>

                    {/* Table of Contents */}
                    <TableOfContents />

                    {/* Trade Validator Section */}
                    <div className="mb-6" id="validator-section">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border-2 border-green-300 cursor-pointer hover:bg-gradient-to-r hover:from-green-100 hover:to-emerald-100 transition-colors">
                                <div className="flex items-center">
                                    <span className="text-2xl mr-3">🔍</span>
                                    <div>
                                        <h2 className="font-semibold text-green-800 text-2xl">Trade Validator</h2>
                                        <p className="text-sm text-green-600">Validate your trades before executing • Check limits & tier impact</p>
                                    </div>
                                </div>
                                <span className="text-green-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border-2 border-green-300 border-t-0 rounded-b-lg">
                                <TradeValidator />
                            </div>
                        </details>
                    </div>

                    {/* Conversion Calculator Section */}
                    <div className="mb-6" id="converter-section">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border-2 border-green-300 cursor-pointer hover:bg-gradient-to-r hover:from-green-100 hover:to-emerald-100 transition-colors">
                                <div className="flex items-center">
                                    <span className="text-2xl mr-3">💱</span>
                                    <div>
                                        <h2 className="font-semibold text-green-800 text-2xl">Price Converter</h2>
                                        <p className="text-sm text-green-600">Real-time $MEMER ↔ USD conversion • Live pricing from chain</p>
                                    </div>
                                </div>
                                <span className="text-green-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border-2 border-green-300 border-t-0 rounded-b-lg">
                                <ConversionCalculator />
                            </div>
                        </details>
                    </div>

                    {/* Bridge on Superbridge - Accordion Style */}
                    <div className="mb-6" id="bridge-section">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-purple-50 to-indigo-50 rounded-lg border border-purple-200 cursor-pointer hover:bg-gradient-to-r hover:from-purple-100 hover:to-indigo-100 transition-colors">
                                <div className="flex items-center">
                                    <img src="/Superbridge.png" alt="Superbridge" className="w-8 h-8 object-contain mr-3" />
                                    <div>
                                        <h2 className="font-semibold text-purple-800 text-2xl">Bridge on Superbridge</h2>
                                        <p className="text-sm text-purple-600">Bridge ETH between Ethereum L1 ↔ Base L2 • Official Base bridge</p>
                                    </div>
                                </div>
                                <span className="text-purple-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-purple-200 border-t-0 rounded-b-lg">
                                <div className="mb-6">
                                    <MemerBody className="text-center text-memer-text-secondary mb-6">
                                        Bridge ETH between Ethereum L1 and Base L2 for lower trading fees and access to Base-native DEXs.
                                    </MemerBody>
                                </div>

                                <BridgeUtility />
                            </div>
                        </details>
                    </div>

                    {/* Uniswap Trading - Accordion Style */}
                    <div className="mb-6" id="uniswap-section">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200 cursor-pointer hover:bg-gradient-to-r hover:from-green-100 hover:to-emerald-100 transition-colors">
                                <div className="flex items-center">
                                    <img src="/Uniswap_icon_pink.png" alt="Uniswap" className="w-8 h-8 object-contain mr-3" />
                                    <div>
                                        <h2 className="font-semibold text-green-800 text-2xl">Trade on Uniswap</h2>
                                        <p className="text-sm text-green-600">Leading DEX with deep liquidity • 0.3% and 1.0% fee pools available</p>
                                    </div>
                                </div>
                                <span className="text-green-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-green-200 border-t-0 rounded-b-lg">
                                <TradingPanelTips />

                                <div className="relative w-full">
                                    <div className="bg-memer-bg-white rounded-lg overflow-hidden shadow-lg">
                                        <iframe
                                            src={uniswapUrl}
                                            className="w-full h-[500px] sm:h-[600px] border-0"
                                            title="Uniswap Trading Interface"
                                            sandbox="allow-scripts allow-same-origin allow-popups allow-forms"
                                            loading="lazy"
                                            style={{
                                                minHeight: '400px',
                                                maxHeight: '80vh'
                                            }}
                                        />
                                    </div>
                                </div>

                                <div className="mt-4 text-center">
                                    <MemerBody className="text-sm text-memer-text-secondary">
                                        Powered by Uniswap Protocol • Always use official interfaces
                                    </MemerBody>
                                </div>
                            </div>
                        </details>
                    </div>

                    {/* Aerodrome Trading - Accordion Style */}
                    <div className="mb-6" id="aerodrome-section">
                        <details className="group">
                            <summary className="flex items-center justify-between p-4 bg-gradient-to-r from-blue-50 to-cyan-50 rounded-lg border border-blue-200 cursor-pointer hover:bg-gradient-to-r hover:from-blue-100 hover:to-cyan-100 transition-colors">
                                <div className="flex items-center">
                                    <img src="/Aerodrome_icon.png" alt="Aerodrome" className="w-8 h-8 object-contain mr-3" />
                                    <div>
                                        <h2 className="font-semibold text-blue-800 text-2xl">Trade on Aerodrome</h2>
                                        <p className="text-sm text-blue-600">Base-native DEX with optimized trading • Lower fees on Base network</p>
                                    </div>
                                </div>
                                <span className="text-blue-600 group-open:rotate-180 transition-transform">▼</span>
                            </summary>
                            <div className="p-6 bg-white border border-blue-200 border-t-0 rounded-b-lg">
                                <TradingPanelTips />

                                <div className="relative w-full">
                                    <div className="bg-memer-bg-white rounded-lg overflow-hidden shadow-lg">
                                        <iframe
                                            src={aerodromeUrl}
                                            className="w-full h-[500px] sm:h-[600px] border-0"
                                            title="Aerodrome Trading Interface"
                                            sandbox="allow-scripts allow-same-origin allow-popups allow-forms"
                                            loading="lazy"
                                            style={{
                                                minHeight: '400px',
                                                maxHeight: '80vh'
                                            }}
                                        />
                                    </div>
                                </div>

                                <div className="mt-4 text-center">
                                    <MemerBody className="text-sm text-memer-text-secondary">
                                        Powered by Aerodrome Finance • Optimized for Base Network
                                    </MemerBody>
                                </div>
                            </div>
                        </details>
                    </div>

                    {/* Mobile Optimization Notice with Direct Links */}
                    <div className="mt-8">
                        <MemerCard className="p-6 bg-gradient-to-r from-purple-50 to-pink-50 border-2 border-purple-200">
                            <div className="text-center mb-4">
                                <MemerBody className="text-lg font-semibold text-purple-800 mb-2">
                                    📱 Direct DEX Links
                                </MemerBody>
                                <MemerBody className="text-sm text-purple-600">
                                    Trade $MEMER directly on these platforms
                                </MemerBody>
                            </div>

                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                {/* Uniswap Direct Link */}
                                <a
                                    href={uniswapUrl}
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="flex items-center justify-center gap-3 p-4 bg-white rounded-lg border-2 border-pink-300 hover:border-pink-500 hover:shadow-lg transition-all group"
                                >
                                    <img src="/Uniswap_icon_pink.png" alt="Uniswap" className="w-8 h-8 object-contain group-hover:scale-110 transition-transform" />
                                    <div className="text-left">
                                        <div className="font-semibold text-pink-800">Trade on Uniswap</div>
                                        <div className="text-xs text-pink-600">Opens in new tab →</div>
                                    </div>
                                </a>

                                {/* Aerodrome Direct Link */}
                                <a
                                    href={aerodromeUrl}
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="flex items-center justify-center gap-3 p-4 bg-white rounded-lg border-2 border-blue-300 hover:border-blue-500 hover:shadow-lg transition-all group"
                                >
                                    <img src="/Aerodrome_icon.png" alt="Aerodrome" className="w-8 h-8 object-contain group-hover:scale-110 transition-transform" />
                                    <div className="text-left">
                                        <div className="font-semibold text-blue-800">Trade on Aerodrome</div>
                                        <div className="text-xs text-blue-600">Opens in new tab →</div>
                                    </div>
                                </a>
                            </div>

                            <div className="mt-4 text-center">
                                <MemerBody className="text-xs text-purple-600">
                                    💡 These links pre-populate the $MEMER token for easy trading
                                </MemerBody>
                            </div>
                        </MemerCard>
                    </div>
                </div>

                {/* Trading Warning Modal */}
                <TradingWarningModal
                    isOpen={isOpen}
                    onClose={handleClose}
                    onContinue={handleContinue}
                    dexName={dexName}
                />
            </div>
        </>
    );
}
