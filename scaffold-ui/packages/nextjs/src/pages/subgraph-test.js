import React, { useState } from 'react';
import { SubgraphHealthMonitor, SubgraphStatusIndicator, SubgraphHealthAlert } from '../components/SubgraphHealthMonitor';
import { useMultiSubgraphClient, useSubgraphQuery, useMemerSubgraphData } from '../hooks/useMultiSubgraphClient';

/**
 * Subgraph Test Page - Demonstrates Multi-Subgraph functionality
 * This page shows the subgraph health monitoring and query capabilities
 */
export default function SubgraphTestPage() {
    const [tokenAddress, setTokenAddress] = useState('0x1234567890123456789012345678901234567890'); // Example MEMER token address
    const [queryResults, setQueryResults] = useState({});
    const [isLoading, setIsLoading] = useState(false);

    const {
        query,
        batchQuery,
        healthStatus,
        endpointStats,
        isLoading: clientLoading,
        error: clientError,
        clearCache,
        getCurrentEndpointName,
        getHealthyEndpointCount
    } = useMultiSubgraphClient();

    const {
        getTokenMetrics,
        getLiquidityPools,
        getGovernanceData,
        getCharityMetrics,
        getRecentTransactions
    } = useMemerSubgraphData();

    // Test basic GraphQL query
    const handleBasicQuery = async () => {
        setIsLoading(true);
        try {
            const basicQuery = `
                query BasicTest {
                    _meta {
                        block {
                            number
                            timestamp
                        }
                        deployment
                        hasIndexingErrors
                    }
                }
            `;

            const result = await query(basicQuery);
            setQueryResults(prev => ({ ...prev, basicQuery: result }));
            alert(`Basic query successful! Block: ${result._meta?.block?.number || 'N/A'}`);
        } catch (error) {
            alert(`Basic query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test token metrics query
    const handleTokenMetrics = async () => {
        if (!tokenAddress) {
            alert('Please enter a token address');
            return;
        }

        setIsLoading(true);
        try {
            const result = await getTokenMetrics(tokenAddress);
            setQueryResults(prev => ({ ...prev, tokenMetrics: result }));

            if (result.token) {
                alert(`Token found: ${result.token.name} (${result.token.symbol})`);
            } else {
                alert('Token not found in subgraph');
            }
        } catch (error) {
            alert(`Token metrics query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test liquidity pools query
    const handleLiquidityPools = async () => {
        if (!tokenAddress) {
            alert('Please enter a token address');
            return;
        }

        setIsLoading(true);
        try {
            const result = await getLiquidityPools(tokenAddress);
            setQueryResults(prev => ({ ...prev, liquidityPools: result }));
            alert(`Found ${result.pools?.length || 0} liquidity pools`);
        } catch (error) {
            alert(`Liquidity pools query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test governance data query
    const handleGovernanceData = async () => {
        setIsLoading(true);
        try {
            const result = await getGovernanceData();
            setQueryResults(prev => ({ ...prev, governance: result }));
            alert(`Found ${result.proposals?.length || 0} proposals and ${result.voters?.length || 0} voters`);
        } catch (error) {
            alert(`Governance query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test charity metrics query
    const handleCharityMetrics = async () => {
        setIsLoading(true);
        try {
            const result = await getCharityMetrics();
            setQueryResults(prev => ({ ...prev, charity: result }));
            alert(`Found ${result.charityPools?.length || 0} charity pools and ${result.donations?.length || 0} donations`);
        } catch (error) {
            alert(`Charity metrics query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test batch query
    const handleBatchQuery = async () => {
        setIsLoading(true);
        try {
            const queries = [
                {
                    query: `query Meta { _meta { block { number } } }`,
                    variables: {}
                },
                {
                    query: `query Health { _meta { hasIndexingErrors deployment } }`,
                    variables: {}
                }
            ];

            const results = await batchQuery(queries);
            setQueryResults(prev => ({ ...prev, batchQuery: results }));

            const successCount = results.filter(r => r.status === 'fulfilled').length;
            alert(`Batch query completed: ${successCount}/${results.length} queries successful`);
        } catch (error) {
            alert(`Batch query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Test recent transactions
    const handleRecentTransactions = async () => {
        if (!tokenAddress) {
            alert('Please enter a token address');
            return;
        }

        setIsLoading(true);
        try {
            const result = await getRecentTransactions(tokenAddress, 10);
            setQueryResults(prev => ({ ...prev, transactions: result }));
            alert(`Found ${result.transfers?.length || 0} recent transactions`);
        } catch (error) {
            alert(`Recent transactions query failed: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    return (
        <div className="min-h-screen bg-gray-50 py-8">
            <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
                <div className="mb-8">
                    <h1 className="text-3xl font-bold text-gray-900">
                        Multi-Subgraph Test Dashboard
                    </h1>
                    <p className="mt-2 text-gray-600">
                        Test and monitor the multi-subgraph failover system for MEMER ecosystem
                    </p>
                </div>

                {/* Health Alert */}
                <SubgraphHealthAlert />

                {/* Quick Status Bar */}
                <div className="bg-white rounded-lg shadow-sm border p-4 mb-6">
                    <div className="flex items-center justify-between">
                        <div className="flex items-center space-x-6">
                            <SubgraphStatusIndicator />
                            <div className="text-sm text-gray-600">
                                Current Endpoint: <span className="font-medium">{getCurrentEndpointName()}</span>
                            </div>
                            <div className="text-sm text-gray-600">
                                Healthy Endpoints: <span className="font-medium">{getHealthyEndpointCount()}</span>
                            </div>
                        </div>
                        <div className="flex space-x-2">
                            <button
                                onClick={clearCache}
                                className="px-4 py-2 bg-gray-600 text-white rounded-md hover:bg-gray-700"
                            >
                                Clear Cache
                            </button>
                        </div>
                    </div>
                </div>

                {/* Token Address Input */}
                <div className="bg-white rounded-lg shadow-sm border p-6 mb-6">
                    <h3 className="text-lg font-medium text-gray-900 mb-4">Test Configuration</h3>
                    <div className="flex items-center space-x-4">
                        <label className="text-sm font-medium text-gray-700">Token Address:</label>
                        <input
                            type="text"
                            value={tokenAddress}
                            onChange={(e) => setTokenAddress(e.target.value)}
                            placeholder="0x..."
                            className="flex-1 px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
                        />
                    </div>
                </div>

                {/* Query Test Buttons */}
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4 mb-8">
                    <button
                        onClick={handleBasicQuery}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Test Basic Query'}
                    </button>

                    <button
                        onClick={handleTokenMetrics}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-green-600 text-white rounded-lg hover:bg-green-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Get Token Metrics'}
                    </button>

                    <button
                        onClick={handleLiquidityPools}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-purple-600 text-white rounded-lg hover:bg-purple-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Get Liquidity Pools'}
                    </button>

                    <button
                        onClick={handleGovernanceData}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-indigo-600 text-white rounded-lg hover:bg-indigo-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Get Governance Data'}
                    </button>

                    <button
                        onClick={handleCharityMetrics}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-pink-600 text-white rounded-lg hover:bg-pink-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Get Charity Metrics'}
                    </button>

                    <button
                        onClick={handleRecentTransactions}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-teal-600 text-white rounded-lg hover:bg-teal-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Get Recent Transactions'}
                    </button>

                    <button
                        onClick={handleBatchQuery}
                        disabled={isLoading || clientLoading}
                        className="p-4 bg-orange-600 text-white rounded-lg hover:bg-orange-700 disabled:opacity-50"
                    >
                        {isLoading ? 'Loading...' : 'Test Batch Query'}
                    </button>
                </div>

                {/* Endpoint Statistics */}
                <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Total Endpoints</h3>
                        <div className="text-2xl font-bold text-blue-600">
                            {endpointStats.totalEndpoints || 0}
                        </div>
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Healthy Endpoints</h3>
                        <div className="text-2xl font-bold text-green-600">
                            {endpointStats.healthyEndpoints || 0}
                        </div>
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Cache Size</h3>
                        <div className="text-2xl font-bold text-purple-600">
                            {endpointStats.cacheSize || 0}
                        </div>
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h3 className="text-lg font-medium text-gray-900 mb-2">Avg Response</h3>
                        <div className="text-2xl font-bold text-orange-600">
                            {endpointStats.averageResponseTime || 0}ms
                        </div>
                    </div>
                </div>

                {/* Error Display */}
                {clientError && (
                    <div className="bg-red-50 border border-red-200 rounded-lg p-4 mb-6">
                        <div className="flex items-start">
                            <div className="flex-shrink-0">
                                <span className="text-red-400">⚠️</span>
                            </div>
                            <div className="ml-3">
                                <h3 className="text-sm font-medium text-red-800">
                                    Subgraph Error Detected
                                </h3>
                                <div className="mt-2 text-sm text-red-700">
                                    {clientError.message}
                                </div>
                            </div>
                        </div>
                    </div>
                )}

                {/* Query Results */}
                {Object.keys(queryResults).length > 0 && (
                    <div className="bg-white rounded-lg shadow-sm border p-6 mb-8">
                        <h3 className="text-lg font-medium text-gray-900 mb-4">Query Results</h3>
                        <div className="space-y-4">
                            {Object.entries(queryResults).map(([queryType, result]) => (
                                <div key={queryType} className="border border-gray-200 rounded-lg p-4">
                                    <h4 className="font-medium text-gray-900 mb-2 capitalize">
                                        {queryType.replace(/([A-Z])/g, ' $1').trim()}
                                    </h4>
                                    <pre className="text-xs text-gray-600 bg-gray-50 p-3 rounded overflow-x-auto">
                                        {JSON.stringify(result, null, 2)}
                                    </pre>
                                </div>
                            ))}
                        </div>
                    </div>
                )}

                {/* Main Health Monitor */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
                    <div>
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            Detailed Health Monitor
                        </h2>
                        <SubgraphHealthMonitor showDetails={true} />
                    </div>

                    <div>
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            Compact Health Monitor
                        </h2>
                        <SubgraphHealthMonitor compact={true} showDetails={false} />

                        <div className="mt-6">
                            <h3 className="text-lg font-medium text-gray-900 mb-3">
                                Health Status Data
                            </h3>
                            <div className="bg-gray-50 rounded-lg p-4">
                                <pre className="text-xs text-gray-600 overflow-x-auto">
                                    {JSON.stringify(healthStatus, null, 2)}
                                </pre>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Usage Instructions */}
                <div className="mt-12 bg-blue-50 rounded-lg p-6">
                    <h2 className="text-xl font-semibold text-blue-900 mb-4">
                        🚀 Phase 2 Implementation Progress
                    </h2>
                    <div className="text-blue-800 space-y-2">
                        <p><strong>✅ Multi-Subgraph Client:</strong> Automatic failover across 4 endpoints</p>
                        <p><strong>✅ GraphQL Query Engine:</strong> Caching, batching, and optimization</p>
                        <p><strong>✅ Health Monitoring:</strong> Real-time endpoint status tracking</p>
                        <p><strong>✅ React Integration:</strong> Hooks and components ready for use</p>
                        <p><strong>🔄 Real-time Subscriptions:</strong> Polling-based implementation (WebSocket coming)</p>
                        <p><strong>✅ MEMER-specific Queries:</strong> Token, governance, and charity data</p>
                    </div>
                    <div className="mt-4 text-sm text-blue-700">
                        <p><strong>Next Steps:</strong> Test with actual subgraph endpoints and integrate into existing UI pages.</p>
                    </div>
                </div>
            </div>
        </div>
    );
}
