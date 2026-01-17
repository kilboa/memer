"use client";

import React, { useState, useEffect } from "react";
import { useAccount } from "wagmi";
import Image from "next/image";
import { MemerH1, MemerH2, MemerBodyLarge, MemerAccentLine } from "~~/components/ui/Typography";
import { useBasescanTransactions, useBasescanNetworkActivity } from "~~/hooks/memer/useBasescanTransactions";
import { useMemerBalance } from "~~/hooks/memer/useMemerBalance";
import DisclaimerDialog from "~~/components/ui/DisclaimerDialog";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";
import { ComingSoonSection } from "~~/components/ui/ComingSoonWrapper";

// Simple TransactionHash component (inline to avoid blockexplorer dependency)
const TransactionHash = ({ hash }: { hash: string }) => (
    <span className="font-mono text-xs">
        {hash.slice(0, 6)}...{hash.slice(-4)}
    </span>
);

// Simplified MEMER Analytics - Block Explorer Integration
const MemerAnalyticsPage = () => {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();
    const [activeTab, setActiveTab] = useState<'personal' | 'network'>('personal');
    const [memerTokenAddress, setMemerTokenAddress] = useState<string>("");

    // Dynamically load MEMER token address from deployed contracts
    useEffect(() => {
        const loadMemerAddress = async () => {
            try {
                const chainId = targetNetwork.id;
                // Dynamically import the chain-specific contracts
                const deployedContracts = await import(`~~/contracts/deployedContracts${chainId}`);
                const contracts = deployedContracts.default;

                if (contracts?.memerCore?.address) {
                    setMemerTokenAddress(contracts.memerCore.address);
                    console.log(`Loaded MEMER token address for chain ${chainId}:`, contracts.memerCore.address);
                } else {
                    console.error(`No memerCore contract found for chain ${chainId}`);
                }
            } catch (error) {
                console.error("Failed to load MEMER token address:", error);
            }
        };

        loadMemerAddress();
    }, [targetNetwork.id]);

    // Hooks for data - Using Basescan public API
    const { transactions: personalTransactions, isLoading: personalLoading, error: personalError } = useBasescanTransactions(memerTokenAddress);
    const { transactions: networkTransactions, isLoading: networkLoading, error: networkError } = useBasescanNetworkActivity(memerTokenAddress, 100);
    const { data: balanceData, isLoading: balanceLoading } = useMemerBalance();

    const TabButton = ({ tabKey, label, isActive, onClick }: {
        tabKey: string;
        label: string;
        isActive: boolean;
        onClick: () => void;
    }) => (
        <button
            onClick={onClick}
            className={`px-4 py-2 rounded-lg font-medium transition-all ${isActive
                ? 'bg-memer-gold text-memer-dark shadow-md'
                : 'bg-base-200 text-base-content hover:bg-base-300'
                }`}
        >
            {label}
        </button>
    );

    const StatCard = ({ title, value, subtitle, icon, color = "blue" }: {
        title: string;
        value: string;
        subtitle?: string;
        icon: React.ReactNode;
        color?: "blue" | "green" | "gold" | "red";
    }) => {
        const colorClasses = {
            blue: "bg-blue-50 border-blue-200 text-blue-800",
            green: "bg-green-50 border-green-200 text-green-800",
            gold: "bg-yellow-50 border-yellow-200 text-yellow-800",
            red: "bg-red-50 border-red-200 text-red-800"
        };

        return (
            <div className={`p-4 rounded-lg border-2 ${colorClasses[color]}`}>
                <div className="flex items-center justify-between">
                    <div>
                        <p className="text-sm font-medium opacity-75">{title}</p>
                        <p className="text-2xl font-bold">{value}</p>
                        {subtitle && <p className="text-xs opacity-60">{subtitle}</p>}
                    </div>
                    <div className="text-3xl opacity-60">
                        {icon}
                    </div>
                </div>
            </div>
        );
    };

    const TransactionRow = ({ tx, showUser = false }: { tx: any; showUser?: boolean }) => (
        <tr className="hover:bg-base-50">
            <td className="px-4 py-3">
                <TransactionHash hash={tx.hash} />
            </td>
            <td className="px-4 py-3">
                <span className={`badge ${tx.type === 'mint' ? 'badge-success' :
                    tx.type === 'burn' ? 'badge-error' :
                        'badge-info'
                    }`}>
                    {tx.type.toUpperCase()}
                </span>
            </td>
            {showUser && (
                <>
                    <td className="px-4 py-3 font-mono text-xs">
                        {tx.from.slice(0, 6)}...{tx.from.slice(-4)}
                    </td>
                    <td className="px-4 py-3 font-mono text-xs">
                        {tx.to.slice(0, 6)}...{tx.to.slice(-4)}
                    </td>
                </>
            )}
            <td className="px-4 py-3 font-mono">
                {parseFloat(tx.tokenAmount || '0').toLocaleString('en-US', {
                    minimumFractionDigits: 2,
                    maximumFractionDigits: 6
                })} MEMER
            </td>
            <td className="px-4 py-3 text-sm">
                {new Date(tx.timestamp).toLocaleString()}
            </td>
            <td className="px-4 py-3">
                <a
                    href={`https://basescan.org/tx/${tx.hash}`}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="text-blue-600 hover:text-blue-800 text-xs underline"
                >
                    View on BaseScan
                </a>
            </td>
        </tr>
    );

    return (
        <>
            <DisclaimerDialog />
            <div className="flex flex-col py-4 md:py-8 px-4 gap-6 w-full max-w-4xl mx-auto">
                {/* Header Section */}
                <div className="bg-memer-gold-light rounded-memer-card p-6 text-center">
                    <div className="flex items-center justify-center gap-3 mb-4">
                        <Image
                            src="/BasescanIcon.png"
                            alt="Basescan"
                            width={48}
                            height={48}
                            className="h-12 w-12"
                        />
                        <MemerH1 className="text-2xl md:text-4xl lg:text-5xl">
                            BaseScan Block Explorer
                        </MemerH1>
                    </div>
                    <MemerAccentLine className="mb-4" />
                    <MemerBodyLarge className="text-base md:text-lg max-w-3xl mx-auto">
                        View your $MEMER transactions and network activity powered by BaseScan.
                        All data is fetched directly from the Base blockchain.
                    </MemerBodyLarge>
                </div>

                {/* Localhost Notice */}
                {targetNetwork.id === 31337 && (
                    <div className="alert alert-info">
                        <div className="flex items-start">
                            <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" className="stroke-info flex-shrink-0 w-6 h-6"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path></svg>
                            <div className="ml-3">
                                <p className="font-bold">📍 Running on Localhost (Anvil)</p>
                                <p className="text-sm mt-1">
                                    BaseScan only indexes transactions on <strong>Base Mainnet (chain 8453)</strong>.
                                    Your local Anvil deployment (chain 31337) transactions won't appear here.
                                    Deploy to Base Mainnet to see live BaseScan data.
                                </p>
                            </div>
                        </div>
                    </div>
                )}

                {/* Basescan Quick Links */}
                {memerTokenAddress && (
                    <section className="bg-gradient-to-r from-blue-50 to-purple-50 rounded-lg border-2 border-blue-200 p-6">
                        <div className="flex items-center gap-3 mb-4">
                            <Image
                                src="/BasescanIcon.png"
                                alt="Basescan"
                                width={24}
                                height={24}
                                className="h-6 w-auto"
                            />
                            <h3 className="text-xl font-bold text-blue-900">BaseScan Quick Links</h3>
                        </div>
                        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                            {address && (
                                <a
                                    href={`https://basescan.org/address/${address}`}
                                    target="_blank"
                                    rel="noopener noreferrer"
                                    className="p-4 bg-white rounded-lg border border-blue-300 hover:shadow-md transition-all text-center"
                                >
                                    <div className="text-2xl mb-2">👤</div>
                                    <div className="font-semibold text-blue-900">Your Wallet</div>
                                    <div className="text-xs text-blue-600 mt-1">View on BaseScan</div>
                                </a>
                            )}
                            <a
                                href={`https://basescan.org/token/${memerTokenAddress}`}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="p-4 bg-white rounded-lg border border-blue-300 hover:shadow-md transition-all text-center"
                            >
                                <div className="flex justify-center mb-2">
                                    <Image
                                        src="/favicon copy.png"
                                        alt="MEMER"
                                        width={32}
                                        height={32}
                                        className="h-8 w-8"
                                    />
                                </div>
                                <div className="font-semibold text-blue-900">$MEMER Token</div>
                                <div className="text-xs text-blue-600 mt-1">View Contract</div>
                            </a>
                            <a
                                href={`https://basescan.org/token/${memerTokenAddress}#balances`}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="p-4 bg-white rounded-lg border border-blue-300 hover:shadow-md transition-all text-center"
                            >
                                <div className="text-2xl mb-2">👥</div>
                                <div className="font-semibold text-blue-900">Token Holders</div>
                                <div className="text-xs text-blue-600 mt-1">View All Holders</div>
                            </a>
                        </div>
                    </section>
                )}

                {/* Tab Navigation */}
                <div className="flex flex-wrap gap-2 p-1 bg-base-100 rounded-lg border">
                    <TabButton
                        tabKey="personal"
                        label="🏠 Your Transactions"
                        isActive={activeTab === 'personal'}
                        onClick={() => setActiveTab('personal')}
                    />
                    <TabButton
                        tabKey="network"
                        label="🌐 Network Activity"
                        isActive={activeTab === 'network'}
                        onClick={() => setActiveTab('network')}
                    />
                </div>

                {/* BaseScan Buttons - Above Container */}
                {activeTab === 'personal' && address && memerTokenAddress && (
                    <div className="flex justify-center">
                        <a
                            href={`https://basescan.org/token/${memerTokenAddress}?a=${address}`}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="btn btn-primary"
                        >
                            View Full History on BaseScan →
                        </a>
                    </div>
                )}
                {activeTab === 'network' && memerTokenAddress && (
                    <div className="flex justify-center">
                        <a
                            href={`https://basescan.org/token/${memerTokenAddress}`}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="btn btn-primary"
                        >
                            View All on BaseScan →
                        </a>
                    </div>
                )}

                {/* Tab Content with Coming Soon Overlay */}
                <ComingSoonSection
                    message="Coming Soon: GraphQL Integration - Use the buttons above to view on BaseScan"
                    disabled={true}
                >
                    <div className="bg-base-100 rounded-lg border shadow-sm">
                        {activeTab === 'personal' && (
                            <div className="p-6">
                                <div className="flex items-center gap-3 mb-4">
                                    <Image
                                        src="/Basescan-logo-light.svg"
                                        alt="Basescan"
                                        width={20}
                                        height={20}
                                        className="h-5 w-auto"
                                    />
                                    <MemerH2>Your $MEMER Transactions</MemerH2>
                                </div>
                                {!address ? (
                                    <div className="text-center py-8">
                                        <p className="text-lg mb-4">Connect your wallet to view your transactions</p>
                                        <div className="text-6xl mb-4">🔌</div>
                                        <p className="text-sm text-gray-600">
                                            Or visit{" "}
                                            <a
                                                href="https://basescan.org"
                                                target="_blank"
                                                rel="noopener noreferrer"
                                                className="text-blue-600 hover:underline"
                                            >
                                                BaseScan.org
                                            </a>
                                            {" "}to search for any wallet address
                                        </p>
                                    </div>
                                ) : personalLoading ? (
                                    <div className="flex justify-center items-center py-8">
                                        <span className="loading loading-spinner loading-lg"></span>
                                        <span className="ml-2">Loading your transactions from BaseScan...</span>
                                    </div>
                                ) : personalError ? (
                                    <div className="alert alert-warning">
                                        <div>
                                            <svg xmlns="http://www.w3.org/2000/svg" className="stroke-current flex-shrink-0 h-6 w-6" fill="none" viewBox="0 0 24 24"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" /></svg>
                                            <div>
                                                <p className="font-bold">Unable to load transactions</p>
                                                <p className="text-sm">{personalError} - You can view your full history on BaseScan</p>
                                            </div>
                                        </div>
                                    </div>
                                ) : personalTransactions.length === 0 ? (
                                    <div className="text-center py-8">
                                        <div className="text-6xl mb-4">📭</div>
                                        <p className="text-lg">No MEMER transactions found for your wallet</p>
                                        <p className="text-sm opacity-60 mt-2">Start trading to see your transaction history here</p>
                                    </div>
                                ) : (
                                    <>
                                        <div className="overflow-x-auto">
                                            <table className="table w-full">
                                                <thead>
                                                    <tr>
                                                        <th>Transaction Hash</th>
                                                        <th>Type</th>
                                                        <th>$MEMER Amount</th>
                                                        <th>Timestamp</th>
                                                        <th>Details</th>
                                                    </tr>
                                                </thead>
                                                <tbody>
                                                    {personalTransactions.slice(0, 50).map((tx) => (
                                                        <TransactionRow key={tx.hash} tx={tx} />
                                                    ))}
                                                </tbody>
                                            </table>
                                        </div>
                                        <div className="mt-4 text-center text-sm text-gray-500">
                                            Showing {Math.min(50, personalTransactions.length)} of {personalTransactions.length} transactions
                                            {personalTransactions.length > 50 && memerTokenAddress && (
                                                <span className="ml-2">
                                                    -{" "}
                                                    <a
                                                        href={`https://basescan.org/token/${memerTokenAddress}?a=${address}`}
                                                        target="_blank"
                                                        rel="noopener noreferrer"
                                                        className="text-blue-600 hover:underline"
                                                    >
                                                        View all on BaseScan
                                                    </a>
                                                </span>
                                            )}
                                        </div>
                                    </>
                                )}
                            </div>
                        )}

                        {activeTab === 'network' && (
                            <div className="p-6">
                                <div className="flex items-center gap-3 mb-4">
                                    <MemerH2>🌐 Recent Network Activity</MemerH2>
                                </div>
                                {networkLoading ? (
                                    <div className="flex justify-center items-center py-8">
                                        <span className="loading loading-spinner loading-lg"></span>
                                        <span className="ml-2">Loading network activity from BaseScan...</span>
                                    </div>
                                ) : networkError ? (
                                    <div className="alert alert-warning">
                                        <div>
                                            <svg xmlns="http://www.w3.org/2000/svg" className="stroke-current flex-shrink-0 h-6 w-6" fill="none" viewBox="0 0 24 24"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" /></svg>
                                            <div>
                                                <p className="font-bold">Unable to load network activity</p>
                                                <p className="text-sm">{networkError} - You can view all activity on BaseScan</p>
                                            </div>
                                        </div>
                                    </div>
                                ) : networkTransactions.length === 0 ? (
                                    <div className="text-center py-8">
                                        <div className="text-6xl mb-4">🌐</div>
                                        <p className="text-lg">No recent $MEMER network activity</p>
                                        <p className="text-sm opacity-60 mt-2">Network transactions will appear here as they happen</p>
                                    </div>
                                ) : (
                                    <>
                                        <div className="overflow-x-auto">
                                            <table className="table w-full">
                                                <thead>
                                                    <tr>
                                                        <th>Transaction Hash</th>
                                                        <th>Type</th>
                                                        <th>From</th>
                                                        <th>To</th>
                                                        <th>$MEMER Amount</th>
                                                        <th>Timestamp</th>
                                                        <th>Details</th>
                                                    </tr>
                                                </thead>
                                                <tbody>
                                                    {networkTransactions.map((tx) => (
                                                        <TransactionRow key={tx.hash} tx={tx} showUser={true} />
                                                    ))}
                                                </tbody>
                                            </table>
                                        </div>
                                        <div className="mt-4 text-center text-sm text-gray-500">
                                            Showing last {networkTransactions.length} $MEMER transactions on the network
                                        </div>
                                    </>
                                )}
                            </div>
                        )}
                    </div>

                </ComingSoonSection>

                {/* Footer Info */}
                <div className="bg-base-200 rounded-lg p-4 text-center">
                    <p className="text-sm opacity-60">
                        📊 Powered by BaseScan Public API • 🔄 Data updates automatically •
                        🌐 View complete history on{" "}
                        <a
                            href="https://basescan.org"
                            target="_blank"
                            rel="noopener noreferrer"
                            className="text-blue-600 hover:underline"
                        >
                            BaseScan.org
                        </a>
                    </p>
                </div>
            </div>
        </>
    );
};

export default MemerAnalyticsPage;
