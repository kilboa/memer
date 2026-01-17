"use client";

import React from "react";
import { useAccount } from "wagmi";
import { useRouter } from "next/navigation";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { TradingWarningModal } from "./TradingWarningModal";
import { useDEXTools, PoolData } from "~~/hooks/memer/useDEXTools";
import { useTradingWarningModal } from "~~/hooks/memer/useTradingWarningModal";

// Format number with appropriate decimals
const formatNumber = (value: number, decimals = 2): string => {
    if (isNaN(value)) return "0";
    return value.toLocaleString(undefined, {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals,
    });
};

// Pool Data Cards Component (Dynamic)
const PoolDataSection: React.FC<{ pools: PoolData[]; totalLiquidity: number; isLoading: boolean }> = ({
    pools,
    totalLiquidity,
    isLoading,
}) => {
    if (isLoading) {
        return (
            <div className="p-6 bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border border-blue-200">
                <div className="flex justify-center items-center py-8">
                    <span className="loading loading-spinner loading-lg"></span>
                    <span className="ml-3 text-lg">Loading pool data...</span>
                </div>
            </div>
        );
    }

    if (pools.length === 0) {
        return (
            <div className="p-6 bg-gradient-to-r from-yellow-50 to-orange-50 rounded-lg border border-yellow-200">
                <h4 className="font-semibold text-yellow-800 mb-2">⚠️ No Active Pools Found</h4>
                <p className="text-sm text-yellow-600">
                    Unable to load pool data. Please check your network connection or try refreshing the page.
                </p>
            </div>
        );
    }

    return (
        <div>
            <div className="flex justify-between items-center mb-6">
                <h4 className="text-xl font-bold text-blue-800">💰 Active MEMER Pools</h4>
                <span className="text-sm text-blue-600">{pools.length} pools with liquidity</span>
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
                {pools.map(pool => (
                    <div
                        key={pool.poolAddress}
                        className="p-6 bg-gradient-to-br from-white to-blue-50 rounded-xl border-2 border-blue-200 hover:shadow-lg transition-all duration-300"
                    >
                        {/* Pool Header */}
                        <div className="flex justify-between items-start mb-4">
                            <div>
                                <h5 className="text-lg font-bold text-blue-800">{pool.dexName}</h5>
                                <p className="text-sm text-blue-600">{pool.feeRate} fee</p>
                            </div>
                            <a
                                href={pool.explorerLink}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="text-xs text-blue-500 hover:text-blue-700 underline"
                            >
                                View Pool
                            </a>
                        </div>

                        {/* Pool Balances */}
                        <div className="mb-4 p-3 bg-purple-50 rounded-lg border border-purple-100">
                            <div className="text-xs text-purple-600 mb-2 font-bold uppercase tracking-wider">
                                Pool Composition
                            </div>
                            <div className="space-y-2">
                                <div className="text-sm">
                                    <div className="text-gray-600 mb-1">MEMER:</div>
                                    <div className="font-mono text-purple-800 text-xs break-all">
                                        {pool.memerBalance.toLocaleString(undefined, {
                                            minimumFractionDigits: 10,
                                            maximumFractionDigits: 18,
                                        })}
                                    </div>
                                </div>
                                <div className="text-sm">
                                    <div className="text-gray-600 mb-1">ETH:</div>
                                    <div className="font-mono text-purple-800 text-xs break-all">
                                        {pool.ethBalance.toLocaleString(undefined, {
                                            minimumFractionDigits: 16,
                                            maximumFractionDigits: 18,
                                        })}
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Total Liquidity */}
                        <div className="mb-4 p-3 bg-green-50 rounded-lg border border-green-100">
                            <div className="text-xs text-green-600 mb-1">Total Liquidity (USD)</div>
                            <div className="text-lg font-bold text-green-800">${formatNumber(pool.totalLiquidityUSD, 0)}</div>
                            <div className="text-xs text-gray-600 mt-1">
                                ({formatNumber(pool.totalLiquidityUSD / pool.ethPriceUSD, 2)} ETH)
                            </div>
                        </div>

                        {/* MEMER Price */}
                        <div className="mb-4 p-3 bg-blue-50 rounded-lg border border-blue-100">
                            <div className="text-xs text-blue-600 mb-1">1 MEMER Price</div>
                            <div className="space-y-1">
                                <div className="text-sm font-mono text-blue-800">
                                    ${formatNumber(pool.memerPriceUSD, 10)}
                                </div>
                                <div className="text-sm font-mono text-blue-800">
                                    {formatNumber(pool.memerPriceETH, 12)} ETH
                                </div>
                            </div>
                        </div>

                        {/* Pool Activity Link */}
                        <div className="mb-3">
                            <a
                                href={pool.explorerLink}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="block w-full p-3 bg-gradient-to-r from-blue-500 to-purple-500 text-white text-center rounded-lg hover:from-blue-600 hover:to-purple-600 transition-colors font-medium text-sm"
                            >
                                📊 View Pool Transactions
                            </a>
                        </div>

                        {/* Trading Button */}
                        <a
                            href={pool.tradingLink}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="block w-full p-3 bg-blue-600 text-white text-center rounded-lg hover:bg-blue-700 transition-colors font-medium text-sm"
                        >
                            Trade on {pool.dexName}
                        </a>
                    </div>
                ))}
            </div>

            {/* Market Activity Summary */}
            <div className="mt-6 p-4 bg-gradient-to-r from-cyan-50 to-blue-50 rounded-lg border border-cyan-200">
                <h4 className="font-semibold text-cyan-800 mb-3">📈 Market Activity</h4>
                <div className="grid grid-cols-2 gap-3">
                    <div className="p-3 bg-white rounded-lg border border-cyan-100 text-center">
                        <div className="text-xs text-cyan-600 mb-1">24h Volume</div>
                        <div className="text-lg font-bold text-cyan-800">Coming Soon</div>
                        <div className="text-xs text-gray-500 mt-1">Requires Subgraph</div>
                    </div>
                    <div className="p-3 bg-white rounded-lg border border-cyan-100 text-center">
                        <div className="text-xs text-cyan-600 mb-1">Total Liquidity</div>
                        <div className="text-lg font-bold text-cyan-800">${formatNumber(totalLiquidity, 0)}</div>
                        <div className="text-xs text-gray-500 mt-1">Across all pools</div>
                    </div>
                </div>
            </div>
        </div>
    );
};

// Static External Links Section (Always Visible)
const ExternalLinksSection: React.FC<{
    externalLinks: {
        uniswap: string;
        aerodrome: string;
        dextools: string;
        dexscreener: string;
    };
    onUniswapClick: (e: React.MouseEvent) => void;
    onAerodromeClick: (e: React.MouseEvent) => void;
}> = ({ externalLinks, onUniswapClick, onAerodromeClick }) => {
    return (
        <div className="space-y-6">
            {/* Track MEMER Section */}
            <div>
                <h4 className="font-semibold text-memer-dark mb-3">🎯 Track MEMER</h4>
                <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
                    <a
                        href="https://www.dextools.io/app/token/memer"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img src="/DexTools.png" alt="DEXTools" className="h-48 w-auto max-w-full" />
                        </div>
                        <div className="text-xs text-gray-600">Advanced charts & analytics</div>
                    </a>

                    <a
                        href="https://dexscreener.com/base/0xf66F158dAfCDb37e7F3a3d76151Ed076941c17dB"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center items-center mb-3 h-48">
                            <img src="/DexScreener.png" alt="DEXScreener" className="max-h-full max-w-full object-contain" />
                        </div>
                        <div className="text-xs text-gray-600">Price tracking & alerts</div>
                    </a>

                    <a
                        href="https://coinpaprika.com/"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img src="/coinpaprika.png" alt="CoinPaprika" className="h-48 w-auto max-w-full" />
                        </div>
                        <div className="text-xs text-gray-600">Market data & research</div>
                    </a>
                </div>
            </div>

            {/* Track the Market Section */}
            <div>
                <h4 className="font-semibold text-memer-dark mb-3">📊 Track the Market</h4>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                    <a
                        href="https://www.coingecko.com/"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img src="/coingecko.png" alt="CoinGecko" className="h-12 w-auto max-w-full" />
                        </div>
                        <div className="text-xs text-gray-600">Market data & rankings</div>
                    </a>

                    <a
                        href="https://coinmarketcap.com/"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img src="/CoinMarketCap.png" alt="CoinMarketCap" className="h-16 w-auto max-w-full" />
                        </div>
                        <div className="text-xs text-gray-600">Global market data</div>
                    </a>
                </div>
            </div>

            {/* Trade MEMER Section */}
            <div>
                <h4 className="font-semibold text-memer-dark mb-3">💱 Trade $MEMER</h4>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                    <button
                        onClick={onUniswapClick}
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img
                                src="/Uniswap_horizontallogo_black.png"
                                alt="Uniswap"
                                className="h-12 w-auto max-w-full"
                            />
                        </div>
                        <div className="text-xs text-gray-600">Decentralized trading</div>
                    </button>

                    <button
                        onClick={onAerodromeClick}
                        className="p-4 bg-white hover:bg-gray-50 rounded-lg border border-gray-200 transition-colors text-center shadow-sm hover:shadow-md"
                    >
                        <div className="flex justify-center mb-3">
                            <img src="/Aerodrome-logo-dark.png" alt="Aerodrome" className="h-12 w-auto max-w-full" />
                        </div>
                        <div className="text-xs text-gray-600">Base native DEX</div>
                    </button>
                </div>
            </div>
        </div>
    );
};

// Main Component
export const DEXToolsIntegration: React.FC = () => {
    const { address } = useAccount();
    const router = useRouter();
    const { pools, totalLiquidity, externalLinks, isLoading, hasData } = useDEXTools();
    const { isOpen, dexName, handleContinue, handleClose, showUniswapWarning, showAerodromeWarning } =
        useTradingWarningModal();

    const handleUniswapClick = (e: React.MouseEvent) => {
        e.preventDefault();
        showUniswapWarning(() => {
            router.push("/token-holder/trading#uniswap-section");
        });
    };

    const handleAerodromeClick = (e: React.MouseEvent) => {
        e.preventDefault();
        showAerodromeWarning(() => {
            router.push("/token-holder/trading#aerodrome-section");
        });
    };

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>📊 DEX Tools & Analytics</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-6">
                {/* Pool Data Section (Dynamic) */}
                <PoolDataSection pools={pools} totalLiquidity={totalLiquidity} isLoading={isLoading} />

                {/* External Links Section (Static - Always Visible) */}
                <ExternalLinksSection
                    externalLinks={externalLinks}
                    onUniswapClick={handleUniswapClick}
                    onAerodromeClick={handleAerodromeClick}
                />

                {/* Educational Note (Static) */}
                <div className="p-3 bg-gray-50 rounded-lg border border-gray-200">
                    <h4 className="font-semibold text-gray-800 mb-2">💡 About DEX Tools</h4>
                    <div className="text-sm text-gray-700 space-y-1">
                        <div>
                            • <strong>DEXTools:</strong> Advanced charting and trading analytics (post-listing)
                        </div>
                        <div>
                            • <strong>DEXScreener:</strong> Real-time price tracking across multiple DEXes (post-listing)
                        </div>
                        <div>
                            • <strong>CoinGecko/CMC:</strong> Market data and token rankings (post-listing)
                        </div>
                        <div>
                            • <strong>Basescan:</strong> View all pool transactions and swaps in real-time
                        </div>
                    </div>
                </div>
            </MemerCardBody>

            {/* Trading Warning Modal */}
            <TradingWarningModal isOpen={isOpen} onClose={handleClose} onContinue={handleContinue} dexName={dexName} />
        </MemerCard>
    );
};
