import React, { useState, useEffect } from 'react';
import { getSubgraphStatus, checkAllSubgraphsHealth, areSubgraphsAvailable } from '../utils/subgraph/client';
import { getEnvironmentConfig, getFeatureFlags } from '../utils/environment';

interface SubgraphStatusProps {
    showDetails?: boolean;
    refreshInterval?: number;
}

interface SubgraphHealth {
    healthy: boolean;
    latency?: number;
    error?: string;
}

interface HealthCheckResult {
    overall: boolean;
    environment: string;
    chainId?: number;
    healthyCount?: number;
    totalCount?: number;
    subgraphs: Record<string, SubgraphHealth>;
    reason?: string;
    error?: string;
}

const SubgraphStatus: React.FC<SubgraphStatusProps> = ({
    showDetails = false,
    refreshInterval = 30000
}) => {
    const [status, setStatus] = useState<any>(null);
    const [healthCheck, setHealthCheck] = useState<HealthCheckResult | null>(null);
    const [loading, setLoading] = useState(true);
    const [lastUpdate, setLastUpdate] = useState<Date | null>(null);

    const config = getEnvironmentConfig();
    const featureFlags = getFeatureFlags();

    const fetchStatus = async () => {
        try {
            setLoading(true);
            const [statusResult, healthResult] = await Promise.all([
                getSubgraphStatus(),
                checkAllSubgraphsHealth()
            ]);

            setStatus(statusResult);
            setHealthCheck(healthResult);
            setLastUpdate(new Date());
        } catch (error) {
            console.error('Failed to fetch subgraph status:', error);
        } finally {
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchStatus();

        const interval = setInterval(fetchStatus, refreshInterval);
        return () => clearInterval(interval);
    }, [refreshInterval]);

    if (!areSubgraphsAvailable()) {
        return (
            <div className="bg-yellow-50 border border-yellow-200 rounded-lg p-4">
                <div className="flex items-center">
                    <div className="w-3 h-3 bg-yellow-400 rounded-full mr-3"></div>
                    <div>
                        <h3 className="text-sm font-medium text-yellow-800">
                            Subgraphs Disabled
                        </h3>
                        <p className="text-sm text-yellow-700 mt-1">
                            Subgraphs are disabled in {config.environment} environment.
                            Using direct contract calls for data queries.
                        </p>
                    </div>
                </div>
            </div>
        );
    }

    if (loading && !status) {
        return (
            <div className="bg-gray-50 border border-gray-200 rounded-lg p-4">
                <div className="flex items-center">
                    <div className="w-3 h-3 bg-gray-400 rounded-full mr-3 animate-pulse"></div>
                    <div>
                        <h3 className="text-sm font-medium text-gray-800">
                            Checking Subgraph Status...
                        </h3>
                    </div>
                </div>
            </div>
        );
    }

    const getStatusColor = () => {
        if (!healthCheck) return 'gray';
        if (healthCheck.overall) return 'green';
        return 'red';
    };

    const getStatusText = () => {
        if (!healthCheck) return 'Unknown';
        if (healthCheck.overall) {
            return `${healthCheck.healthyCount}/${healthCheck.totalCount} Healthy`;
        }
        return healthCheck.reason || 'Unhealthy';
    };

    const statusColor = getStatusColor();
    const statusText = getStatusText();

    return (
        <div className={`border rounded-lg p-4 ${statusColor === 'green' ? 'bg-green-50 border-green-200' :
                statusColor === 'red' ? 'bg-red-50 border-red-200' :
                    'bg-gray-50 border-gray-200'
            }`}>
            <div className="flex items-center justify-between">
                <div className="flex items-center">
                    <div className={`w-3 h-3 rounded-full mr-3 ${statusColor === 'green' ? 'bg-green-400' :
                            statusColor === 'red' ? 'bg-red-400' :
                                'bg-gray-400'
                        }`}></div>
                    <div>
                        <h3 className={`text-sm font-medium ${statusColor === 'green' ? 'text-green-800' :
                                statusColor === 'red' ? 'text-red-800' :
                                    'text-gray-800'
                            }`}>
                            Subgraph Status: {statusText}
                        </h3>
                        <p className={`text-sm mt-1 ${statusColor === 'green' ? 'text-green-700' :
                                statusColor === 'red' ? 'text-red-700' :
                                    'text-gray-700'
                            }`}>
                            Environment: {config.environment} | Chain: {config.chainId}
                            {lastUpdate && (
                                <span className="ml-2">
                                    Last updated: {lastUpdate.toLocaleTimeString()}
                                </span>
                            )}
                        </p>
                    </div>
                </div>

                <button
                    onClick={fetchStatus}
                    disabled={loading}
                    className={`px-3 py-1 text-xs rounded ${loading
                            ? 'bg-gray-200 text-gray-500 cursor-not-allowed'
                            : 'bg-blue-100 text-blue-700 hover:bg-blue-200'
                        }`}
                >
                    {loading ? 'Refreshing...' : 'Refresh'}
                </button>
            </div>

            {showDetails && healthCheck && (
                <div className="mt-4 space-y-2">
                    <h4 className="text-sm font-medium text-gray-800">
                        Individual Subgraph Status:
                    </h4>
                    {Object.entries(healthCheck.subgraphs).map(([name, health]) => (
                        <div key={name} className="flex items-center justify-between py-2 px-3 bg-white rounded border">
                            <div className="flex items-center">
                                <div className={`w-2 h-2 rounded-full mr-2 ${health.healthy ? 'bg-green-400' : 'bg-red-400'
                                    }`}></div>
                                <span className="text-sm font-medium text-gray-700">
                                    {name}
                                </span>
                            </div>
                            <div className="text-right">
                                {health.healthy ? (
                                    <div className="text-xs text-green-600">
                                        {health.latency && `${health.latency}ms`}
                                    </div>
                                ) : (
                                    <div className="text-xs text-red-600">
                                        {health.error || 'Error'}
                                    </div>
                                )}
                            </div>
                        </div>
                    ))}
                </div>
            )}

            {featureFlags.showDebugInfo && status && (
                <div className="mt-4 p-3 bg-gray-100 rounded text-xs">
                    <details>
                        <summary className="cursor-pointer font-medium text-gray-700">
                            Debug Information
                        </summary>
                        <pre className="mt-2 text-gray-600 overflow-x-auto">
                            {JSON.stringify({ status, healthCheck }, null, 2)}
                        </pre>
                    </details>
                </div>
            )}
        </div>
    );
};

export default SubgraphStatus;
