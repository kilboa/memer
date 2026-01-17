import { useState, useEffect, useCallback, useRef } from 'react';
import { subgraphClient } from '../utils/MultiSubgraphClient';

/**
 * React hook for Multi-Subgraph Client (Next.js)
 * Provides GraphQL query capabilities with automatic failover and caching
 */
export const useMultiSubgraphClient = () => {
    const [healthStatus, setHealthStatus] = useState({});
    const [endpointStats, setEndpointStats] = useState({
        totalEndpoints: 0,
        currentEndpoint: '',
        healthyEndpoints: 0,
        unhealthyEndpoints: 0,
        averageResponseTime: 0,
        cacheSize: 0,
        activeSubscriptions: 0
    });
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState(null);

    // Update health status and stats periodically
    useEffect(() => {
        const updateStatus = () => {
            setHealthStatus(subgraphClient.getHealthStatus());
            setEndpointStats(subgraphClient.getEndpointStats());
        };

        // Initial update
        updateStatus();

        // Update every 10 seconds
        const interval = setInterval(updateStatus, 10000);

        return () => clearInterval(interval);
    }, []);

    // Generic query method with loading and error handling
    const query = useCallback(async (query, variables = {}, options = {}) => {
        setIsLoading(true);
        setError(null);

        try {
            const result = await subgraphClient.query(query, variables, options);
            return result;
        } catch (err) {
            const error = err instanceof Error ? err : new Error(String(err));
            setError(error);
            throw error;
        } finally {
            setIsLoading(false);
        }
    }, []);

    // Batch query method
    const batchQuery = useCallback(async (queries, options = {}) => {
        setIsLoading(true);
        setError(null);

        try {
            const results = await subgraphClient.batchQuery(queries, options);
            return results;
        } catch (err) {
            const error = err instanceof Error ? err : new Error(String(err));
            setError(error);
            throw error;
        } finally {
            setIsLoading(false);
        }
    }, []);

    // Subscription method
    const subscribe = useCallback(async (query, variables = {}, callback, options = {}) => {
        try {
            const subscription = await subgraphClient.subscribe(query, variables, callback, options);
            return subscription;
        } catch (err) {
            const error = err instanceof Error ? err : new Error(String(err));
            setError(error);
            throw error;
        }
    }, []);

    // Cache management
    const clearCache = useCallback(() => {
        subgraphClient.clearCache();
    }, []);

    // Health utilities
    const isHealthy = useCallback(() => {
        return endpointStats.healthyEndpoints > 0;
    }, [endpointStats]);

    const getHealthyEndpointCount = useCallback(() => {
        return endpointStats.healthyEndpoints || 0;
    }, [endpointStats]);

    const getCurrentEndpointName = useCallback(() => {
        return endpointStats.currentEndpoint || 'Unknown';
    }, [endpointStats]);

    const getAverageResponseTime = useCallback(() => {
        return endpointStats.averageResponseTime || 0;
    }, [endpointStats]);

    // Clear error manually
    const clearError = useCallback(() => {
        setError(null);
    }, []);

    return {
        // Core query methods
        query,
        batchQuery,
        subscribe,

        // Cache management
        clearCache,

        // Status and monitoring
        healthStatus,
        endpointStats,
        isLoading,
        error,
        clearError,

        // Health utilities
        isHealthy,
        getHealthyEndpointCount,
        getCurrentEndpointName,
        getAverageResponseTime,

        // Direct access to client instance
        subgraphClient
    };
};

/**
 * Hook for executing a single GraphQL query with automatic retry and caching
 */
export const useSubgraphQuery = (query, variables = {}, options = {}) => {
    const [data, setData] = useState(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState(null);
    const { query: executeQuery } = useMultiSubgraphClient();
    const optionsRef = useRef(options);

    // Update options ref when options change
    useEffect(() => {
        optionsRef.current = options;
    }, [options]);

    const fetchData = useCallback(async () => {
        if (!query) return;

        setLoading(true);
        setError(null);

        try {
            const result = await executeQuery(query, variables, optionsRef.current);
            setData(result);
        } catch (err) {
            const error = err instanceof Error ? err : new Error(String(err));
            setError(error);
            console.error(`Failed to fetch subgraph data:`, error);
        } finally {
            setLoading(false);
        }
    }, [query, JSON.stringify(variables), executeQuery]);

    // Auto-fetch on mount and when dependencies change
    useEffect(() => {
        fetchData();
    }, [fetchData]);

    // Manual refetch
    const refetch = useCallback(() => {
        fetchData();
    }, [fetchData]);

    return {
        data,
        loading,
        error,
        refetch
    };
};

/**
 * Hook for managing GraphQL subscriptions with automatic reconnection
 */
export const useSubgraphSubscription = (query, variables = {}, options = {}) => {
    const [data, setData] = useState(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState(null);
    const [isConnected, setIsConnected] = useState(false);
    const { subscribe } = useMultiSubgraphClient();
    const subscriptionRef = useRef(null);

    const handleData = useCallback((newData) => {
        setData(newData);
        setLoading(false);
        setIsConnected(true);
    }, []);

    const handleError = useCallback((err) => {
        const error = err instanceof Error ? err : new Error(String(err));
        setError(error);
        setLoading(false);
        setIsConnected(false);
    }, []);

    // Establish subscription
    useEffect(() => {
        if (!query) return;

        const establishSubscription = async () => {
            try {
                setLoading(true);
                setError(null);

                const subscription = await subscribe(query, variables, handleData, options);
                subscriptionRef.current = subscription;
                setIsConnected(true);

            } catch (err) {
                handleError(err);
            }
        };

        establishSubscription();

        // Cleanup on unmount
        return () => {
            if (subscriptionRef.current) {
                subscriptionRef.current.unsubscribe();
                subscriptionRef.current = null;
            }
            setIsConnected(false);
        };
    }, [query, JSON.stringify(variables), JSON.stringify(options), subscribe, handleData, handleError]);

    // Manual reconnect
    const reconnect = useCallback(() => {
        if (subscriptionRef.current) {
            subscriptionRef.current.unsubscribe();
        }
        // Re-trigger the effect by updating a dependency
        setLoading(true);
    }, []);

    return {
        data,
        loading,
        error,
        isConnected,
        reconnect
    };
};

/**
 * Hook for monitoring subgraph health with real-time updates
 */
export const useSubgraphHealthMonitor = () => {
    const [healthData, setHealthData] = useState({
        endpoints: {},
        stats: {
            totalEndpoints: 0,
            currentEndpoint: '',
            healthyEndpoints: 0,
            unhealthyEndpoints: 0,
            averageResponseTime: 0,
            cacheSize: 0,
            activeSubscriptions: 0
        },
        lastUpdate: null
    });

    useEffect(() => {
        const updateHealthData = () => {
            const endpoints = subgraphClient.getHealthStatus();
            const stats = subgraphClient.getEndpointStats();

            setHealthData({
                endpoints,
                stats,
                lastUpdate: new Date()
            });
        };

        // Initial update
        updateHealthData();

        // Update every 5 seconds for health monitoring
        const interval = setInterval(updateHealthData, 5000);

        return () => clearInterval(interval);
    }, []);

    const getEndpointStatus = useCallback((endpointName) => {
        return healthData.endpoints[endpointName] || { status: 'unknown', consecutiveFailures: 0 };
    }, [healthData.endpoints]);

    const getHealthySummary = useCallback(() => {
        const total = healthData.stats.totalEndpoints || 0;
        const healthy = healthData.stats.healthyEndpoints || 0;
        const unhealthy = healthData.stats.unhealthyEndpoints || 0;

        return {
            total,
            healthy,
            unhealthy,
            healthPercentage: total > 0 ? Math.round((healthy / total) * 100) : 0
        };
    }, [healthData.stats]);

    return {
        healthData,
        getEndpointStatus,
        getHealthySummary,
        isMonitoring: healthData.lastUpdate !== null
    };
};

/**
 * Hook for MEMER-specific subgraph queries
 */
export const useMemerSubgraphData = () => {
    const { query } = useMultiSubgraphClient();

    // Token metrics query
    const getTokenMetrics = useCallback(async (tokenAddress) => {
        const tokenQuery = `
            query TokenMetrics($tokenAddress: String!) {
                token(id: $tokenAddress) {
                    id
                    name
                    symbol
                    decimals
                    totalSupply
                    holders: holdersCount
                    transfers: transfersCount
                    volume24h
                    priceUSD
                    marketCapUSD
                    createdAtTimestamp
                    createdAtBlockNumber
                }
            }
        `;

        return await query(tokenQuery, { tokenAddress: tokenAddress.toLowerCase() });
    }, [query]);

    // Liquidity pools query
    const getLiquidityPools = useCallback(async (tokenAddress) => {
        const poolsQuery = `
            query LiquidityPools($tokenAddress: String!) {
                pools(where: { or: [{ token0: $tokenAddress }, { token1: $tokenAddress }] }) {
                    id
                    token0 {
                        id
                        symbol
                        name
                    }
                    token1 {
                        id
                        symbol
                        name
                    }
                    token0Price
                    token1Price
                    volumeUSD
                    liquidity
                    liquidityUSD
                    feeTier
                    txCount
                    createdAtTimestamp
                }
            }
        `;

        return await query(poolsQuery, { tokenAddress: tokenAddress.toLowerCase() });
    }, [query]);

    // Governance data query
    const getGovernanceData = useCallback(async () => {
        const governanceQuery = `
            query GovernanceData {
                proposals(orderBy: createdAt, orderDirection: desc, first: 20) {
                    id
                    title
                    description
                    proposer
                    status
                    votesFor
                    votesAgainst
                    startTime
                    endTime
                    executionTime
                    createdAt
                    updatedAt
                }
                voters(orderBy: votingPower, orderDirection: desc, first: 50) {
                    id
                    votingPower
                    proposalsCreated
                    votes
                }
            }
        `;

        return await query(governanceQuery);
    }, [query]);

    // Charity metrics query
    const getCharityMetrics = useCallback(async () => {
        const charityQuery = `
            query CharityMetrics {
                charityPools(orderBy: totalDonations, orderDirection: desc) {
                    id
                    name
                    description
                    totalDonations
                    totalDonationsUSD
                    activeProjects
                    beneficiaries
                    donorsCount
                    createdAt
                    lastDonationAt
                }
                donations(orderBy: timestamp, orderDirection: desc, first: 100) {
                    id
                    donor
                    recipient
                    amount
                    amountUSD
                    timestamp
                    transactionHash
                    charityPool {
                        id
                        name
                    }
                }
            }
        `;

        return await query(charityQuery);
    }, [query]);

    // Recent transactions query
    const getRecentTransactions = useCallback(async (tokenAddress, limit = 50) => {
        const transactionsQuery = `
            query RecentTransactions($tokenAddress: String!, $limit: Int!) {
                transfers(
                    where: { token: $tokenAddress }
                    orderBy: timestamp
                    orderDirection: desc
                    first: $limit
                ) {
                    id
                    from
                    to
                    value
                    valueUSD
                    timestamp
                    transactionHash
                    blockNumber
                    token {
                        id
                        symbol
                        decimals
                    }
                }
            }
        `;

        return await query(transactionsQuery, {
            tokenAddress: tokenAddress.toLowerCase(),
            limit
        });
    }, [query]);

    return {
        getTokenMetrics,
        getLiquidityPools,
        getGovernanceData,
        getCharityMetrics,
        getRecentTransactions
    };
};
