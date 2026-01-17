import React from 'react';
import { RPCHealthMonitor, RPCStatusIndicator, RPCHealthAlert } from '../components/RPCHealthMonitor';
import { useMultiProviderRPC, useBlockchainData } from '../hooks/useMultiProviderRPC';

/**
 * RPC Test Page - Demonstrates Multi-Provider RPC functionality
 * This page shows the RPC health monitoring and failover capabilities
 */
export default function RPCTestPage() {
    const {
        healthStatus,
        providerStats,
        isLoading,
        error,
        getBlockNumber,
        getCurrentProviderName,
        getHealthyProviderCount,
        clearError
    } = useMultiProviderRPC();

    // Test blockchain data fetching with automatic failover
    const { data: blockNumber, loading: blockLoading, error: blockError, refetch } = useBlockchainData('eth_blockNumber');

    const handleGetBlockNumber = async () => {
        try {
            const block = await getBlockNumber();
            alert(`Current block number: ${block}`);
        } catch (err) {
            alert(`Error getting block number: ${err.message}`);
        }
    };

    return (
        <div className="min-h-screen bg-gray-50 py-8">
            <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
                <div className="mb-8">
                    <h1 className="text-3xl font-bold text-gray-900">
                        Multi-Provider RPC Test Dashboard
                    </h1>
                    <p className="mt-2 text-gray-600">
                        Test and monitor the multi-provider RPC failover system for MEMER ecosystem
                    </p>
                </div>

                {/* Health Alert */}
                <RPCHealthAlert />

                {/* Quick Status Bar */}
                <div className="bg-white rounded-lg shadow-sm border p-4 mb-6">
                    <div className="flex items-center justify-between">
                        <div className="flex items-center space-x-6">
                            <RPCStatusIndicator />
                            <div className="text-sm text-gray-600">
                                Current Provider: <span className="font-medium">{getCurrentProviderName()}</span>
                            </div>
                            <div className="text-sm text-gray-600">
                                Healthy Providers: <span className="font-medium">{getHealthyProviderCount()}</span>
                            </div>
                        </div>
                        <div className="flex space-x-2">
                            <button
                                onClick={handleGetBlockNumber}
                                disabled={isLoading}
                                className="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 disabled:opacity-50"
                            >
                                {isLoading ? 'Loading...' : 'Test Block Number'}
                            </button>
                            <button
                                onClick={refetch}
                                disabled={blockLoading}
                                className="px-4 py-2 bg-green-600 text-white rounded-md hover:bg-green-700 disabled:opacity-50"
                            >
                                {blockLoading ? 'Loading...' : 'Refresh Block'}
                            </button>
                        </div>
                    </div>
                </div>

                {/* Blockchain Data Display */}
                <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Current Block</h3>
                        {blockLoading ? (
                            <div className="text-gray-500">Loading...</div>
                        ) : blockError ? (
                            <div className="text-red-600">Error: {blockError.message}</div>
                        ) : (
                            <div className="text-2xl font-bold text-blue-600">
                                {blockNumber ? parseInt(blockNumber, 16).toLocaleString() : 'N/A'}
                            </div>
                        )}
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Provider Stats</h3>
                        <div className="space-y-1 text-sm">
                            <div>Total: {providerStats.totalProviders || 0}</div>
                            <div>Healthy: {providerStats.healthyProviders || 0}</div>
                            <div>Avg Response: {providerStats.averageResponseTime || 0}ms</div>
                        </div>
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">System Status</h3>
                        <div className="space-y-1 text-sm">
                            <div>Loading: {isLoading ? 'Yes' : 'No'}</div>
                            <div>Error: {error ? 'Yes' : 'No'}</div>
                            {error && (
                                <button
                                    onClick={clearError}
                                    className="text-blue-600 hover:text-blue-800 underline"
                                >
                                    Clear Error
                                </button>
                            )}
                        </div>
                    </div>
                </div>

                {/* Error Display */}
                {error && (
                    <div className="bg-red-50 border border-red-200 rounded-lg p-4 mb-6">
                        <div className="flex items-start">
                            <div className="flex-shrink-0">
                                <span className="text-red-400">⚠️</span>
                            </div>
                            <div className="ml-3">
                                <h3 className="text-sm font-medium text-red-800">
                                    RPC Error Detected
                                </h3>
                                <div className="mt-2 text-sm text-red-700">
                                    {error.message}
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Main Health Monitor */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
                    <div>
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            Detailed Health Monitor
                        </h2>
                        <RPCHealthMonitor showDetails={true} />
                    </div>

                    <div>
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            Compact Health Monitor
                        </h2>
                        <RPCHealthMonitor compact={true} showDetails={false} />

                        <div className="mt-6">
                            <h3 className="text-lg font-medium text-gray-900 mb-3">
                                Integration Examples
                            </h3>
                            <div className="space-y-4">
                                <div className="bg-gray-50 rounded-lg p-4">
                                    <h4 className="font-medium text-gray-900 mb-2">Header Integration</h4>
                                    <div className="flex items-center justify-between bg-white p-3 rounded border">
                                        <span className="text-gray-700">MEMER Dashboard</span>
                                        <RPCStatusIndicator />
                                    </div>
                                </div>

                                <div className="bg-gray-50 rounded-lg p-4">
                                    <h4 className="font-medium text-gray-900 mb-2">Health Status</h4>
                                    <div className="text-sm text-gray-600">
                                        <pre className="bg-white p-3 rounded border overflow-x-auto">
                                            {JSON.stringify(healthStatus, null, 2)}
                                        </pre>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Usage Instructions */}
                <div className="mt-12 bg-blue-50 rounded-lg p-6">
                    <h2 className="text-xl font-semibold text-blue-900 mb-4">
                        🚀 Phase 1 Implementation Complete
                    </h2>
                    <div className="text-blue-800 space-y-2">
                        <p><strong>✅ Multi-Provider RPC Client:</strong> Automatic failover across 5 providers</p>
                        <p><strong>✅ Health Monitoring:</strong> Real-time provider status tracking</p>
                        <p><strong>✅ React Integration:</strong> Hooks and components ready for use</p>
                        <p><strong>✅ MEV Protection:</strong> Secure transaction submission</p>
                        <p><strong>✅ Local Development:</strong> Anvil prioritization for testing</p>
                    </div>
                    <div className="mt-4 text-sm text-blue-700">
                        <p><strong>Next Steps:</strong> Integrate these components into your existing UI pages and test with your Anvil setup.</p>
                    </div>
                </div>
            </div>
        </div>
    );
}
