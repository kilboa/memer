"use client";

import React, { useState, useEffect } from "react";
import { MemerCard, MemerCardHeader, MemerCardBody } from "../ui/MemerCard";
import { MemerH3, MemerBody } from "../ui/Typography";
import { MemerLoadingCard } from "../ui/MemerLoadingCard";
import { useSecurityGetters } from "~~/hooks/memer/useSecurityGetters";
import { useBlacklistCheck } from "~~/hooks/memer/useBlacklistCheck";

export const SecurityGettersCard: React.FC = () => {
    const { data: getters, isLoading } = useSecurityGetters();
    const [blacklistAddress, setBlacklistAddress] = useState("");
    const [checkAddress, setCheckAddress] = useState<string | undefined>(undefined);
    const { isBlacklisted, isLoading: blacklistLoading, isValidAddress } = useBlacklistCheck(checkAddress);
    const [isHydrated, setIsHydrated] = useState(false);

    useEffect(() => {
        setIsHydrated(true);
    }, []);

    const handleCheckBlacklist = () => {
        if (blacklistAddress.trim()) {
            setCheckAddress(blacklistAddress.trim());
        }
    };

    const handleClearBlacklist = () => {
        setBlacklistAddress("");
        setCheckAddress(undefined);
    };

    if (!isHydrated || isLoading) {
        return <MemerLoadingCard title="Loading security information..." />;
    }

    if (!getters) {
        return (
            <MemerCard className="border-red-200 bg-red-50">
                <MemerCardHeader>
                    <MemerH3>Error Loading Data</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <MemerBody>Unable to load security information. Please try again.</MemerBody>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const formatSupply = (supply: string) => {
        const num = parseFloat(supply);
        return num.toLocaleString(undefined, { maximumFractionDigits: 0 });
    };

    return (
        <MemerCard>
            <MemerCardHeader>
                <MemerH3>🔍 Live On-Chain Verification</MemerH3>
            </MemerCardHeader>
            <MemerCardBody className="space-y-4">
                <MemerBody className="mb-4">
                    These values are read directly from the smart contracts on Base mainnet and update every 30 seconds:
                </MemerBody>

                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-6 gap-4">
                    {/* Token Name */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="stat-title text-sm">🏷️ Token Name</div>
                        <div className="stat-value text-2xl text-memer-dark">{getters.name}</div>
                        <div className="stat-desc text-xs mt-2">
                            MEMER ecosystem's official token
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.name()
                        </div>
                    </div>

                    {/* Token Symbol */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="flex items-center gap-2 mb-2">
                            <img src="/MemerLogo.png" alt="MEMER" className="w-8 h-8 object-contain" />
                            <div className="stat-title text-sm">Token Symbol</div>
                        </div>
                        <div className="stat-value text-2xl text-memer-dark">{getters.symbol}</div>
                        <div className="stat-desc text-xs mt-2">
                            Trading ticker symbol on DEXes
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.symbol()
                        </div>
                    </div>

                    {/* Total Supply */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="stat-title text-sm">💰 Total Supply</div>
                        <div className="stat-value text-xl text-success">
                            {formatSupply(getters.totalSupply)}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            Fixed supply at 1 billion MEMER tokens
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.totalSupply()
                        </div>
                    </div>

                    {/* Owner - 1.5x width */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-3">
                        <div className="stat-title text-sm">🛡️ Token Owner/Governance</div>
                        <div className="stat-value text-xs break-all font-mono text-info">
                            {getters.owner}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            TimelockController requires 2-of-4 signatures + 24h delay
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.owner()
                        </div>
                    </div>

                    {/* Controller - 1.5x width */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-3">
                        <div className="stat-title text-sm">🔄 Transfer Controller</div>
                        <div className="stat-value text-xs break-all font-mono text-warning">
                            {getters.controller}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            MemerController validates all transfers
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.controller()
                        </div>
                    </div>

                    {/* Paused Status */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="stat-title text-sm">⏸️ Pause Status</div>
                        <div className={`stat-value text-xl ${getters.paused ? "text-error" : "text-success"}`}>
                            {getters.paused ? "True" : "False"}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            Emergency circuit-breaker only
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.paused()
                        </div>
                    </div>

                    {/* Charity Enabled */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="stat-title text-sm">🎁 Charity System</div>
                        <div className={`stat-value text-lg ${getters.isCharityEnabled ? "text-warning" : "text-gray-500"}`}>
                            {getters.isCharityEnabled ? "Enabled" : "Disabled"}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            Launches with philanthropy ecosystem
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerFeatures.isCharityEnabled()
                        </div>
                    </div>

                    {/* Trading Enabled */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-2">
                        <div className="stat-title text-sm">📈 Trading System</div>
                        <div className={`stat-value text-lg ${getters.isTradingEnabled ? "text-success" : "text-error"}`}>
                            {getters.isTradingEnabled ? "Active" : "Inactive"}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            Trading and transfer system status
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerFeatures.isTradingEnabled()
                        </div>
                    </div>

                    {/* Blacklist Checker - Interactive */}
                    <div className="stat bg-base-200 rounded-lg p-4 lg:col-span-6">
                        <div className="stat-figure">
                            <span className="text-3xl">🔍</span>
                        </div>
                        <div className="stat-title text-sm mb-2">Check Blacklist Status</div>
                        <div className="space-y-2">
                            <div className="flex gap-2">
                                <input
                                    type="text"
                                    placeholder="Enter address to check (0x...)"
                                    value={blacklistAddress}
                                    onChange={(e) => setBlacklistAddress(e.target.value)}
                                    className="input input-bordered input-sm flex-1 font-mono text-xs"
                                />
                                <button
                                    onClick={handleCheckBlacklist}
                                    disabled={!blacklistAddress.trim() || blacklistLoading}
                                    className="btn btn-sm btn-primary"
                                >
                                    {blacklistLoading ? "Checking..." : "Check"}
                                </button>
                                {checkAddress && (
                                    <button
                                        onClick={handleClearBlacklist}
                                        className="btn btn-sm btn-ghost"
                                    >
                                        Clear
                                    </button>
                                )}
                            </div>

                            {checkAddress && (
                                <div className="mt-2">
                                    {!isValidAddress ? (
                                        <div className="alert alert-warning py-2">
                                            <span className="text-xs">⚠️ Invalid address format</span>
                                        </div>
                                    ) : blacklistLoading ? (
                                        <div className="alert alert-info py-2">
                                            <span className="text-xs">🔄 Checking...</span>
                                        </div>
                                    ) : isBlacklisted ? (
                                        <div className="alert alert-error py-2">
                                            <span className="text-xs">🚫 This address is blacklisted</span>
                                        </div>
                                    ) : (
                                        <div className="alert alert-success py-2">
                                            <span className="text-xs">✅ This address is not blacklisted</span>
                                        </div>
                                    )}
                                </div>
                            )}
                        </div>
                        <div className="stat-desc text-xs mt-2">
                            Verify any address is not blacklisted from trading
                        </div>
                        <div className="stat-desc text-xs font-mono mt-1 text-gray-500">
                            MemerCore.isBlacklisted(address)
                        </div>
                    </div>
                </div>

                <div className="mt-6 pt-4 border-t border-gray-200">
                    <p className="text-xs text-gray-500 italic text-center">
                        All values are read-only and safe to verify on{" "}
                        <a
                            href="https://basescan.org/address/0xf66f158dafcdb37e7f3a3d76151ed076941c17db#readContract"
                            target="_blank"
                            rel="noopener noreferrer"
                            className="text-memer-gold hover:underline font-medium"
                        >
                            Basescan Read Contract
                        </a>
                    </p>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
