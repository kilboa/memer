import React, { useState } from 'react';
import { useSubgraphHealthMonitor } from '../hooks/useMultiSubgraphClient';

/**
 * Subgraph Health Monitor Component (Tailwind CSS)
 * Displays real-time health status of all subgraph endpoints
 */
export const SubgraphHealthMonitor = ({ compact = false, showDetails = true }) => {
    const { healthData, getHealthySummary } = useSubgraphHealthMonitor();
    const [isExpanded, setIsExpanded] = useState(!compact);

    const summary = getHealthySummary();

    const getStatusColor = (status) => {
        switch (status) {
            case 'healthy':
                return 'text-green-600 bg-green-100';
            case 'degraded':
                return 'text-yellow-600 bg-yellow-100';
            case 'unhealthy':
                return 'text-red-600 bg-red-100';
            default:
                return 'text-gray-600 bg-gray-100';
        }
    };

    const getStatusIcon = (status) => {
        switch (status) {
            case 'healthy':
                return '✅';
            case 'degraded':
                return '⚠️';
            case 'unhealthy':
                return '❌';
            default:
                return '❓';
        }
    };

    const formatResponseTime = (time) => {
        if (!time) return 'N/A';
        return `${time}ms`;
    };

    const formatTimestamp = (timestamp) => {
        if (!timestamp) return 'Never';
        return new Date(timestamp).toLocaleTimeString();
    };

    const getSeverityColor = (percentage) => {
        if (percentage >= 80) return 'bg-green-500';
        if (percentage >= 50) return 'bg-yellow-500';
        return 'bg-red-500';
    };

    const formatBlockNumber = (blockNumber) => {
        if (!blockNumber) return 'N/A';
        return blockNumber.toLocaleString();
    };

    if (compact && !isExpanded) {
        return (
            <div
                className="bg-white rounded-lg shadow-sm border p-3 cursor-pointer hover:shadow-md transition-shadow"
                onClick={() => setIsExpanded(true)}
            >
                <div className="flex items-center gap-3">
                    <span className="text-sm font-medium text-gray-700">Subgraph:</span>
                    <span className={`px-2 py-1 rounded-full text-xs font-medium ${getSeverityColor(summary.healthPercentage)} text-white`}>
                        {summary.healthy}/{summary.total}
                    </span>
                    <span className="text-xs text-gray-500">
                        {summary.healthPercentage}% healthy
                    </span>
                </div>
            </div>
        );
    }

    return (
        <div className="bg-white rounded-lg shadow-sm border">
            <div className="px-6 py-4 border-b border-gray-200">
                <div className="flex items-center justify-between">
                    <div>
                        <h3 className="text-lg font-semibold text-gray-900">Subgraph Health</h3>
                        <div className="flex items-center gap-3 mt-2">
                            <span className={`px-3 py-1 rounded-full text-sm font-medium ${getSeverityColor(summary.healthPercentage)} text-white`}>
                                {summary.healthy}/{summary.total} Healthy ({summary.healthPercentage}%)
                            </span>
                            {healthData.lastUpdate && (
                                <span className="text-sm text-gray-500">
                                    Last updated: {healthData.lastUpdate.toLocaleTimeString()}
                                </span>
                            )}
                        </div>
                    </div>
                    {compact && (
                        <button
                            onClick={() => setIsExpanded(false)}
                            className="text-gray-400 hover:text-gray-600"
                        >
                            ✕
                        </button>
                    )}
                </div>
            </div>

            {showDetails && (
                <div className="p-6">
                    {/* Endpoint Status Cards */}
                    <div className="space-y-4 mb-6">
                        {Object.entries(healthData.endpoints).map(([endpointName, status]) => (
                            <div key={endpointName} className="border border-gray-200 rounded-lg p-4">
                                <div className="flex items-center justify-between">
                                    <div className="flex items-center gap-3">
                                        <span className="text-2xl">{getStatusIcon(status.status)}</span>
                                        <div>
                                            <h4 className="font-medium text-gray-900">{endpointName}</h4>
                                            <p className="text-sm text-gray-500">
                                                {status.status === 'healthy' ? 'Operational' :
                                                    status.status === 'degraded' ? 'Degraded Performance' : 'Issues detected'}
                                            </p>
                                        </div>
                                    </div>
                                    <div className="text-right">
                                        <span className={`px-2 py-1 rounded-full text-xs font-medium ${getStatusColor(status.status)}`}>
                                            {status.status}
                                        </span>
                                        <p className="text-sm text-gray-500 mt-1">
                                            {formatResponseTime(status.responseTime)}
                                        </p>
                                    </div>
                                </div>
                            </div>
                        ))}
                    </div>

                    {/* Detailed Endpoint Information */}
                    {showDetails && Object.keys(healthData.endpoints).length > 0 && (
                        <div className="mb-6">
                            <h4 className="text-lg font-medium text-gray-900 mb-4">Endpoint Details</h4>
                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                {Object.entries(healthData.endpoints).map(([endpointName, status]) => (
                                    <div key={endpointName} className="border border-gray-200 rounded-lg p-4">
                                        <h5 className="font-medium text-gray-900 mb-3">{endpointName}</h5>
                                        <div className="space-y-2 text-sm">
                                            <div className="flex justify-between">
                                                <span className="text-gray-500">Response Time:</span>
                                                <span className="font-medium">{formatResponseTime(status.responseTime)}</span>
                                            </div>
                                            <div className="flex justify-between">
                                                <span className="text-gray-500">Last Success:</span>
                                                <span className="font-medium">{formatTimestamp(status.lastSuccess)}</span>
                                            </div>
                                            {status.blockNumber && (
                                                <div className="flex justify-between">
                                                    <span className="text-gray-500">Block Number:</span>
                                                    <span className="font-medium">{formatBlockNumber(status.blockNumber)}</span>
                                                </div>
                                            )}
                                            {status.syncStatus && (
                                                <div className="flex justify-between">
                                                    <span className="text-gray-500">Sync Status:</span>
                                                    <span className={`font-medium ${status.syncStatus === 'synced' ? 'text-green-600' : 'text-yellow-600'}`}>
                                                        {status.syncStatus}
                                                    </span>
                                                </div>
                                            )}
                                            {status.lastFailure && (
                                                <div className="flex justify-between">
                                                    <span className="text-gray-500">Last Failure:</span>
                                                    <span className="font-medium text-red-600">{formatTimestamp(status.lastFailure)}</span>
                                                </div>
                                            )}
                                            {status.consecutiveFailures > 0 && (
                                                <div className="flex justify-between">
                                                    <span className="text-gray-500">Consecutive Failures:</span>
                                                    <span className="font-medium text-red-600">{status.consecutiveFailures}</span>
                                                </div>
                                            )}
                                            {status.hasIndexingErrors && (
                                                <div className="flex justify-between">
                                                    <span className="text-gray-500">Indexing Errors:</span>
                                                    <span className="font-medium text-red-600">Yes</span>
                                                </div>
                                            )}
                                            {status.lastError && (
                                                <div className="mt-2">
                                                    <span className="text-gray-500 text-xs">Last Error:</span>
                                                    <p className="text-red-600 text-xs mt-1 break-words">{status.lastError}</p>
                                                </div>
                                            )}
                                        </div>
                                    </div>
                                ))}
                            </div>
                        </div>
                    )}

                    {/* Summary Statistics */}
                    <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-center">
                        <div>
                            <div className="text-2xl font-bold text-green-600">{summary.healthy}</div>
                            <div className="text-sm text-gray-500">Healthy</div>
                        </div>
                        <div>
                            <div className="text-2xl font-bold text-red-600">{summary.unhealthy}</div>
                            <div className="text-sm text-gray-500">Unhealthy</div>
                        </div>
                        <div>
                            <div className="text-2xl font-bold text-blue-600">{healthData.stats.averageResponseTime || 0}ms</div>
                            <div className="text-sm text-gray-500">Avg Response</div>
                        </div>
                        <div>
                            <div className="text-2xl font-bold text-purple-600">{healthData.stats.currentEndpoint || 'N/A'}</div>
                            <div className="text-sm text-gray-500">Current Endpoint</div>
                        </div>
                    </div>

                    {/* Cache and Subscription Stats */}
                    <div className="mt-6 pt-6 border-t border-gray-200">
                        <div className="grid grid-cols-2 md:grid-cols-3 gap-4 text-center">
                            <div>
                                <div className="text-xl font-bold text-indigo-600">{healthData.stats.cacheSize || 0}</div>
                                <div className="text-sm text-gray-500">Cached Queries</div>
                            </div>
                            <div>
                                <div className="text-xl font-bold text-teal-600">{healthData.stats.activeSubscriptions || 0}</div>
                                <div className="text-sm text-gray-500">Active Subscriptions</div>
                            </div>
                            <div>
                                <div className="text-xl font-bold text-orange-600">{healthData.stats.totalEndpoints || 0}</div>
                                <div className="text-sm text-gray-500">Total Endpoints</div>
                            </div>
                        </div>
                    </div>
                </div>
            )}
        </div>
    );
};

/**
 * Simple Subgraph Status Indicator for header/navbar
 */
export const SubgraphStatusIndicator = () => {
    const { getHealthySummary } = useSubgraphHealthMonitor();
    const summary = getHealthySummary();

    const getIndicatorColor = () => {
        if (summary.healthPercentage >= 80) return 'bg-green-500';
        if (summary.healthPercentage >= 50) return 'bg-yellow-500';
        return 'bg-red-500';
    };

    return (
        <div className="flex items-center gap-2">
            <div className={`w-2 h-2 rounded-full ${getIndicatorColor()}`}></div>
            <span className="text-sm text-gray-600">
                Subgraph: {summary.healthy}/{summary.total}
            </span>
        </div>
    );
};

/**
 * Subgraph Health Alert Component
 * Shows warnings when endpoints are unhealthy
 */
export const SubgraphHealthAlert = () => {
    const { getHealthySummary } = useSubgraphHealthMonitor();
    const [isDismissed, setIsDismissed] = useState(false);
    const summary = getHealthySummary();

    if (isDismissed || summary.healthPercentage >= 80) {
        return null;
    }

    const getAlertStyle = () => {
        if (summary.healthPercentage === 0) return 'bg-red-50 border-red-200 text-red-800';
        if (summary.healthPercentage < 50) return 'bg-red-50 border-red-200 text-red-800';
        return 'bg-yellow-50 border-yellow-200 text-yellow-800';
    };

    const getAlertMessage = () => {
        if (summary.healthPercentage === 0) {
            return 'All subgraph endpoints are currently unavailable. Data may be stale.';
        }
        if (summary.healthPercentage < 50) {
            return `Most subgraph endpoints are experiencing issues (${summary.healthy}/${summary.total} healthy). Data updates may be delayed.`;
        }
        return `Some subgraph endpoints are experiencing issues (${summary.healthy}/${summary.total} healthy). Automatic failover is active.`;
    };

    return (
        <div className={`rounded-lg border p-4 mb-4 ${getAlertStyle()}`}>
            <div className="flex items-start">
                <div className="flex-shrink-0">
                    <span className="text-xl">⚠️</span>
                </div>
                <div className="ml-3 flex-1">
                    <h3 className="text-sm font-medium">
                        Subgraph Issues Detected
                    </h3>
                    <div className="mt-2 text-sm">
                        {getAlertMessage()}
                    </div>
                </div>
                <div className="ml-auto pl-3">
                    <button
                        onClick={() => setIsDismissed(true)}
                        className="inline-flex text-gray-400 hover:text-gray-600"
                    >
                        <span className="sr-only">Dismiss</span>
                        ✕
                    </button>
                </div>
            </div>
        </div>
    );
};

/**
 * Subgraph Query Debugger Component
 * Shows query performance and cache statistics
 */
export const SubgraphQueryDebugger = ({ queries = [] }) => {
    const { healthData } = useSubgraphHealthMonitor();

    if (process.env.NODE_ENV !== 'development') {
        return null;
    }

    return (
        <div className="bg-gray-50 rounded-lg p-4 mt-4">
            <h4 className="text-sm font-medium text-gray-900 mb-3">Query Debugger (Development)</h4>
            <div className="space-y-2 text-xs">
                <div className="flex justify-between">
                    <span>Cache Size:</span>
                    <span className="font-mono">{healthData.stats.cacheSize || 0}</span>
                </div>
                <div className="flex justify-between">
                    <span>Active Subscriptions:</span>
                    <span className="font-mono">{healthData.stats.activeSubscriptions || 0}</span>
                </div>
                <div className="flex justify-between">
                    <span>Current Endpoint:</span>
                    <span className="font-mono">{healthData.stats.currentEndpoint || 'N/A'}</span>
                </div>
                <div className="flex justify-between">
                    <span>Avg Response Time:</span>
                    <span className="font-mono">{healthData.stats.averageResponseTime || 0}ms</span>
                </div>
            </div>

            {queries.length > 0 && (
                <div className="mt-4">
                    <h5 className="text-xs font-medium text-gray-700 mb-2">Recent Queries:</h5>
                    <div className="space-y-1">
                        {queries.slice(-5).map((query, index) => (
                            <div key={index} className="text-xs text-gray-600 font-mono bg-white p-2 rounded">
                                {query.substring(0, 100)}...
                            </div>
                        ))}
                    </div>
                </div>
            )}
        </div>
    );
};

export default SubgraphHealthMonitor;
