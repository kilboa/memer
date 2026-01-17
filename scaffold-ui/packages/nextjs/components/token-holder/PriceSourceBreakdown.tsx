"use client";

import React from "react";
import { formatUnits } from "viem";
import { useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useConfiguredPools } from "~~/hooks/memer/useConfiguredPools";
import { usePoolConfig } from "~~/hooks/memer/usePoolConfig";
import { usePoolPrice } from "~~/hooks/memer/usePoolPrice";
import { usePricingInfo } from "~~/hooks/memer/usePricingInfo";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";

/**
 * Component to display individual pool data with price and liquidity
 */
function PoolPriceRow({ poolAddress }: { poolAddress: string }) {
    const { data: config } = usePoolConfig(poolAddress);
    const { data: price } = usePoolPrice(poolAddress);

    if (!config) {
        return (
            <div className="animate-pulse flex justify-between items-center p-3 bg-gray-50 rounded-lg">
                <div className="h-4 bg-gray-200 rounded w-1/3"></div>
                <div className="h-4 bg-gray-200 rounded w-1/4"></div>
            </div>
        );
    }

    const priceFormatted = price ? parseFloat(formatUnits(price as bigint, 18)).toFixed(10) : "0.0000000000";

    return (
        <div className="flex justify-between items-center p-3 bg-white rounded-lg border border-gray-200 hover:border-memer-gold transition-colors">
            <div className="flex-1">
                <div className="font-semibold text-gray-800">{config.dexName}</div>
                <div className="text-xs text-gray-500 truncate max-w-[200px]" title={poolAddress}>
                    {poolAddress.slice(0, 6)}...{poolAddress.slice(-4)}
                </div>
            </div>
            <div className="text-right">
                <div className="font-mono text-sm text-gray-900">${priceFormatted}</div>
            </div>
        </div>
    );
}

/**
 * Pool row with weight - shows individual pool weight
 */
function PoolWeightRow({ poolAddress }: { poolAddress: string }) {
    const { data: config } = usePoolConfig(poolAddress);
    const { data: weightBasisPoints } = useReadContract({
        address: (deployedContracts as any)?.memerUSDTierManager?.address as `0x${string}`,
        abi: (deployedContracts as any)?.memerUSDTierManager?.abi,
        functionName: "getPoolWeight",
        args: [poolAddress as `0x${string}`],
        query: {
            enabled: !!poolAddress,
            refetchInterval: 30000, // 30 seconds
        },
    });

    // Convert basis points to percentage (10000 = 100%)
    const weightPercent = weightBasisPoints ? Number(weightBasisPoints) / 100 : 0;

    return (
        <div className="space-y-1">
            <div className="flex justify-between text-xs">
                <span className="text-gray-600 truncate max-w-[150px]">
                    {config?.dexName || "Loading..."}
                </span>
                <span className="text-gray-900 font-mono font-semibold">
                    {weightPercent.toFixed(2)}%
                </span>
            </div>
            <div className="h-2 bg-gray-100 rounded-full overflow-hidden">
                <div
                    className="h-full bg-gradient-to-r from-memer-gold to-yellow-400 transition-all duration-300"
                    style={{ width: `${weightPercent}%` }}
                ></div>
            </div>
        </div>
    );
}

/**
 * Dynamic weight indicator - shows relative liquidity distribution
 */
function DynamicWeightIndicator({ pools }: { pools: readonly string[] }) {
    return (
        <div className="space-y-3">
            <div className="flex items-center justify-between text-sm text-gray-600">
                <span>Liquidity Distribution</span>
                <span className="text-xs text-gray-500">Real-time weighted pricing</span>
            </div>

            <div className="space-y-2">
                {pools.map((poolAddress) => (
                    <PoolWeightRow key={poolAddress} poolAddress={poolAddress} />
                ))}
            </div>

            <div className="mt-3 p-2 bg-blue-50 rounded-lg border border-blue-200">
                <p className="text-xs text-blue-700">
                    💡 <strong>Auto-Adjusting:</strong> Weights automatically rebalance as liquidity shifts between pools.
                    Pools with zero liquidity are excluded from pricing.
                </p>
            </div>
        </div>
    );
}

/**
 * Main component showing price sources and dynamic weighting
 */
export function PriceSourceBreakdown() {
    const { data: pools, isLoading: poolsLoading } = useConfiguredPools();
    const { data: pricingInfo } = usePricingInfo();

    if (poolsLoading) {
        return (
            <div className="p-6 bg-white rounded-lg shadow-sm border border-gray-200">
                <div className="animate-pulse space-y-4">
                    <div className="h-6 bg-gray-200 rounded w-1/3"></div>
                    <div className="h-4 bg-gray-200 rounded w-2/3"></div>
                    <div className="h-4 bg-gray-200 rounded w-1/2"></div>
                </div>
            </div>
        );
    }

    const poolList = (pools as string[]) || [];

    if (poolList.length === 0) {
        return (
            <div className="p-6 bg-white rounded-lg shadow-sm border border-gray-200">
                <h3 className="text-lg font-bold text-gray-800 mb-2">💰 Price Source Breakdown</h3>
                <p className="text-sm text-gray-600">No pools configured yet. Check back after deployment.</p>
            </div>
        );
    }

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>💰 Price Source Breakdown</MemerH3>
            </MemerCardHeader>

            <MemerCardBody className="space-y-6">
                {/* Description */}
                <div className="text-center text-sm text-gray-600">
                    MEMER price is calculated as a liquidity-weighted average across all configured DEX pools.
                </div>

                {/* Weighted Average Price Display */}
                <div className="mb-6 p-4 bg-gradient-to-r from-memer-gold-light to-yellow-50 rounded-lg border-2 border-memer-gold">
                    <div className="flex justify-between items-center">
                        <div>
                            <div className="text-sm text-gray-600 mb-1">Weighted Average Price</div>
                            <div className="text-2xl font-bold text-gray-900 font-mono">
                                {pricingInfo?.memerPriceDisplay || "$0.0000000000"}
                            </div>
                        </div>
                        <div className="text-right">
                            <div className="text-xs text-gray-500">Last Updated</div>
                            <div className="text-sm text-gray-700">
                                {new Date(pricingInfo?.lastPriceUpdate || Date.now()).toLocaleTimeString()}
                            </div>
                        </div>
                    </div>
                </div>

                {/* Individual Pool Prices */}
                <div className="mb-6">
                    <h4 className="text-sm font-semibold text-gray-700 mb-3">Price Sources ({poolList.length} pools)</h4>
                    <div className="space-y-2">
                        {poolList.map((poolAddress: string) => (
                            <PoolPriceRow key={poolAddress} poolAddress={poolAddress} />
                        ))}
                    </div>
                </div>

                {/* Dynamic Weight Indicator */}
                <div className="mt-6 pt-6 border-t border-gray-200">
                    <DynamicWeightIndicator pools={poolList} />
                </div>

                {/* Explanation */}
                <div className="mt-6 p-4 bg-green-50 rounded-lg border border-green-200">
                    <h4 className="text-sm font-semibold text-green-800 mb-2">How Dynamic Pricing Works</h4>
                    <ul className="text-xs text-green-700 space-y-1">
                        <li>✅ Price is weighted by actual USD liquidity in each pool</li>
                        <li>✅ Weights automatically adjust as liquidity shifts</li>
                        <li>✅ Pools with zero liquidity are excluded automatically</li>
                        <li>✅ More liquidity = higher weight in final price</li>
                    </ul>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
}
