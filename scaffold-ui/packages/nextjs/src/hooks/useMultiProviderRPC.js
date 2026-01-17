import { useState, useEffect, useCallback } from 'react';
import { rpcProvider } from '../utils/MultiProviderRPC';

/**
 * React hook for Multi-Provider RPC Client
 * Provides health monitoring and convenient RPC methods for MEMER ecosystem
 */
export const useMultiProviderRPC = () => {
    const [healthStatus, setHealthStatus] = useState({});
    const [providerStats, setProviderStats] = useState({});
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState(null);

    // Update health status and stats periodically
    useEffect(() => {
        const updateStatus = () => {
            setHealthStatus(rpcProvider.getHealthStatus());
            setProviderStats(rpcProvider.getProviderStats());
        };

        // Initial update
        updateStatus();

        // Update every 10 seconds
        const interval = setInterval(updateStatus, 10000);

        return () => clearInterval(interval);
    }, []);

    // Generic request method with loading and error handling
    const makeRequest = useCallback(async (method, params, options = {}) => {
        setIsLoading(true);
        setError(null);

        try {
            const result = await rpcProvider.makeRequest(method, params, options);
            return result;
        } catch (err) {
            setError(err);
            throw err;
        } finally {
            setIsLoading(false);
        }
    }, []);

    // Convenience methods with error handling
    const getBalance = useCallback(async (address) => {
        try {
            const balance = await rpcProvider.getBalance(address);
            return balance;
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    const getBlockNumber = useCallback(async () => {
        try {
            const blockNumber = await rpcProvider.getBlockNumber();
            return parseInt(blockNumber, 16);
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    const call = useCallback(async (transaction) => {
        try {
            const result = await rpcProvider.call(transaction);
            return result;
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    const sendTransaction = useCallback(async (transaction) => {
        setIsLoading(true);
        setError(null);

        try {
            const txHash = await rpcProvider.sendTransaction(transaction);
            return txHash;
        } catch (err) {
            setError(err);
            throw err;
        } finally {
            setIsLoading(false);
        }
    }, []);

    const estimateGas = useCallback(async (transaction) => {
        try {
            const gasEstimate = await rpcProvider.estimateGas(transaction);
            return parseInt(gasEstimate, 16);
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    const getTransactionReceipt = useCallback(async (hash) => {
        try {
            const receipt = await rpcProvider.getTransactionReceipt(hash);
            return receipt;
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    const getTransactionCount = useCallback(async (address) => {
        try {
            const nonce = await rpcProvider.getTransactionCount(address);
            return parseInt(nonce, 16);
        } catch (err) {
            setError(err);
            throw err;
        }
    }, []);

    // Health check utilities
    const isHealthy = useCallback(() => {
        return providerStats.healthyProviders > 0;
    }, [providerStats]);

    const getHealthyProviderCount = useCallback(() => {
        return providerStats.healthyProviders || 0;
    }, [providerStats]);

    const getCurrentProviderName = useCallback(() => {
        return providerStats.currentProvider || 'Unknown';
    }, [providerStats]);

    const getAverageResponseTime = useCallback(() => {
        return providerStats.averageResponseTime || 0;
    }, [providerStats]);

    // Clear error manually
    const clearError = useCallback(() => {
        setError(null);
    }, []);

    return {
        // Core RPC methods
        makeRequest,
        getBalance,
        getBlockNumber,
        call,
        sendTransaction,
        estimateGas,
        getTransactionReceipt,
        getTransactionCount,

        // Status and monitoring
        healthStatus,
        providerStats,
        isLoading,
        error,
        clearError,

        // Health utilities
        isHealthy,
        getHealthyProviderCount,
        getCurrentProviderName,
        getAverageResponseTime,

        // Direct access to provider instance
        rpcProvider
    };
};

/**
 * Hook for monitoring RPC provider health with real-time updates
 */
export const useRPCHealthMonitor = () => {
    const [healthData, setHealthData] = useState({
        providers: {},
        stats: {},
        lastUpdate: null
    });

    useEffect(() => {
        const updateHealthData = () => {
            const providers = rpcProvider.getHealthStatus();
            const stats = rpcProvider.getProviderStats();

            setHealthData({
                providers,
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

    const getProviderStatus = useCallback((providerName) => {
        return healthData.providers[providerName] || { status: 'unknown' };
    }, [healthData.providers]);

    const getHealthySummary = useCallback(() => {
        const total = healthData.stats.totalProviders || 0;
        const healthy = healthData.stats.healthyProviders || 0;
        const unhealthy = healthData.stats.unhealthyProviders || 0;

        return {
            total,
            healthy,
            unhealthy,
            healthPercentage: total > 0 ? Math.round((healthy / total) * 100) : 0
        };
    }, [healthData.stats]);

    return {
        healthData,
        getProviderStatus,
        getHealthySummary,
        isMonitoring: healthData.lastUpdate !== null
    };
};

/**
 * Hook for blockchain data with automatic retry and failover
 */
export const useBlockchainData = (method, params = [], options = {}) => {
    const [data, setData] = useState(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState(null);
    const { makeRequest } = useMultiProviderRPC();

    const fetchData = useCallback(async () => {
        if (!method) return;

        setLoading(true);
        setError(null);

        try {
            const result = await makeRequest(method, params, options);
            setData(result);
        } catch (err) {
            setError(err);
            console.error(`Failed to fetch blockchain data for ${method}:`, err);
        } finally {
            setLoading(false);
        }
    }, [method, JSON.stringify(params), JSON.stringify(options), makeRequest]);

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
