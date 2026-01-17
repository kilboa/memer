import React, { useState } from 'react';
import { useRPCHealthMonitor } from '../hooks/useMultiProviderRPC';

/**
 * RPC Health Monitor Component
 * Displays real-time health status of all RPC providers
 */
export const RPCHealthMonitor = ({ compact = false, showDetails = true }) => {
    const { healthData, getProviderStatus, getHealthySummary } = useRPCHealthMonitor();
    const [isExpanded, setIsExpanded] = useState(!compact);

    const summary = getHealthySummary();

    const getStatusColor = (status) => {
        switch (status) {
            case 'healthy':
                return 'text-green-600 bg-green-100';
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
            case 'unhealthy':
                return '❌';
            default:
                return '⚪';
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

    if (compact && !isExpanded) {
        return (
            <div
                className="flex items-center space-x-2 p-2 bg-white rounded-lg shadow-sm border cursor-pointer hover:shadow-md transition-shadow"
                onClick={() => setIsExpanded(true)}
            >
                <div className="flex items-center space-x-1">
                    <span className="text-sm font-medium">RPC:</span>
                    <span className={`px-2 py-1 rounded-full text-xs font-medium ${summary.healthPercentage >= 80 ? 'text-green-600 bg-green-100' :
                            summary.healthPercentage >= 50 ? 'text-yellow-600 bg-yellow-100' :
                                'text-red-600 bg-red-100'
                        }`}>
                        {summary.healthy}/{summary.total}
                    </span>
                </div>
                <span className="text-xs text-gray-500">
                    {summary.healthPercentage}% healthy
                </span>
            </div>
        );
    }

    return (
        <div className="bg-white rounded-lg shadow-sm border">
            <div className="p-4 border-b border-gray-200">
                <div className="flex items-center justify-between">
                    <h3 className="text-lg font-semibold text-gray-900">
                        RPC Provider Health
                    </h3>
                    {compact && (
                        <button
                            onClick={() => setIsExpanded(false)}
                            className="text-gray-400 hover:text-gray-600"
                        >
                            ✕
                        </button>
                    )}
                </div>

                <div className="mt-2 flex items-center space-x-4">
                    <div className="flex items-center space-x-2">
                        <span className="text-sm text-gray-600">Status:</span>
                        <span className={`px-3 py-1 rounded-full text-sm font-medium ${summary.healthPercentage >= 80 ? 'text-green-600 bg-green-100' :
                                summary.healthPercentage >= 50 ? 'text-yellow-600 bg-yellow-100' :
                                    'text-red-600 bg-red-100'
                            }`}>
                            {summary.healthy}/{summary.total} Healthy ({summary.healthPercentage}%)
                        </span>
                    </div>

                    {healthData.lastUpdate && (
                        <div className="text-xs text-gray-500">
                            Last updated: {healthData.lastUpdate.toLocaleTimeString()}
                        </div>
                    )}
                </div>
            </div>

            {showDetails && (
                <div className="p-4">
                    <div className="space-y-3">
                        {Object.entries(healthData.providers).map(([providerName, status]) => (
                            <div key={providerName} className="flex items-center justify-between p-3 bg-gray-50 rounded-lg">
                                <div className="flex items-center space-x-3">
                                    <span className="text-lg">
                                        {getStatusIcon(status.status)}
                                    </span>
                                    <div>
                                        <div className="font-medium text-gray-900">
                                            {providerName}
                                        </div>
                                        <div className="text-sm text-gray-500">
                                            {status.status === 'healthy' ? 'Operational' : 'Issues detected'}
                                        </div>
                                    </div>
                                </div>

                                <div className="text-right">
                                    <div className={`px-2 py-1 rounded-full text-xs font-medium ${getStatusColor(status.status)}`}>
                                        {status.status}
                                    </div>
                                    <div className="text-xs text-gray-500 mt-1">
                                        {formatResponseTime(status.responseTime)}
                                    </div>
                                </div>
                            </div>
                        ))}
                    </div>

                    {showDetails && Object.keys(healthData.providers).length > 0 && (
                        <div className="mt-4 pt-4 border-t border-gray-200">
                            <h4 className="text-sm font-medium text-gray-900 mb-3">Provider Details</h4>
                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                {Object.entries(healthData.providers).map(([providerName, status]) => (
                                    <div key={providerName} className="bg-gray-50 rounded-lg p-3">
                                        <div className="font-medium text-sm text-gray-900 mb-2">
                                            {providerName}
                                        </div>
                                        <div className="space-y-1 text-xs text-gray-600">
                                            <div>Response Time: {formatResponseTime(status.responseTime)}</div>
                                            <div>Last Success: {formatTimestamp(status.lastSuccess)}</div>
                                            {status.lastFailure && (
                                                <div>Last Failure: {formatTimestamp(status.lastFailure)}</div>
                                            )}
                                            {status.consecutiveFailures > 0 && (
                                                <div className="text-red-600">
                                                    Consecutive Failures: {status.consecutiveFailures}
                                                </div>
                                            )}
                                            {status.lastError && (
                                                <div className="text-red-600 truncate" title={status.lastError}>
                                                    Error: {status.lastError}
                                                </div>
                                            )}
                                        </div>
                                    </div>
                                ))}
                            </div>
                        </div>
                    )}

                    <div className="mt-4 pt-4 border-t border-gray-200">
                        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-center">
                            <div>
                                <div className="text-2xl font-bold text-green-600">
                                    {summary.healthy}
                                </div>
                                <div className="text-xs text-gray-500">Healthy</div>
                            </div>
                            <div>
                                <div className="text-2xl font-bold text-red-600">
                                    {summary.unhealthy}
                                </div>
                                <div className="text-xs text-gray-500">Unhealthy</div>
                            </div>
                            <div>
                                <div className="text-2xl font-bold text-blue-600">
                                    {healthData.stats.averageResponseTime || 0}ms
                                </div>
                                <div className="text-xs text-gray-500">Avg Response</div>
                            </div>
                            <div>
                                <div className="text-2xl font-bold text-purple-600">
                                    {healthData.stats.currentProvider || 'N/A'}
                                </div>
                                <div className="text-xs text-gray-500">Current Provider</div>
                            </div>
                        </div>
                    </div>
                </div>
            )}
        </div>
    );
};

/**
 * Simple RPC Status Indicator for header/navbar
 */
export const RPCStatusIndicator = () => {
    const { getHealthySummary } = useRPCHealthMonitor();
    const summary = getHealthySummary();

    const getIndicatorColor = () => {
        if (summary.healthPercentage >= 80) return 'bg-green-500';
        if (summary.healthPercentage >= 50) return 'bg-yellow-500';
        return 'bg-red-500';
    };

    return (
        <div className="flex items-center space-x-2">
            <div className={`w-2 h-2 rounded-full ${getIndicatorColor()}`}></div>
            <span className="text-sm text-gray-600">
                RPC: {summary.healthy}/{summary.total}
            </span>
        </div>
    );
};

/**
 * RPC Health Alert Component
 * Shows warnings when providers are unhealthy
 */
export const RPCHealthAlert = () => {
    const { getHealthySummary } = useRPCHealthMonitor();
    const [isDismissed, setIsDismissed] = useState(false);
    const summary = getHealthySummary();

    if (isDismissed || summary.healthPercentage >= 80) {
        return null;
    }

    const getAlertStyle = () => {
        if (summary.healthPercentage === 0) {
            return 'bg-red-50 border-red-200 text-red-800';
        }
        if (summary.healthPercentage < 50) {
            return 'bg-red-50 border-red-200 text-red-800';
        }
        return 'bg-yellow-50 border-yellow-200 text-yellow-800';
    };

    const getAlertMessage = () => {
        if (summary.healthPercentage === 0) {
            return 'All RPC providers are currently unavailable. Please check your connection.';
        }
        if (summary.healthPercentage < 50) {
            return `Most RPC providers are experiencing issues (${summary.healthy}/${summary.total} healthy). Some features may be slow.`;
        }
        return `Some RPC providers are experiencing issues (${summary.healthy}/${summary.total} healthy). Automatic failover is active.`;
    };

    return (
        <div className={`border rounded-lg p-4 mb-4 ${getAlertStyle()}`}>
            <div className="flex items-start justify-between">
                <div className="flex items-start space-x-2">
                    <span className="text-lg">⚠️</span>
                    <div>
                        <div className="font-medium">RPC Provider Issues Detected</div>
                        <div className="text-sm mt-1">
                            {getAlertMessage()}
                        </div>
                    </div>
                </div>
                <button
                    onClick={() => setIsDismissed(true)}
                    className="text-gray-400 hover:text-gray-600"
                >
                    ✕
                </button>
            </div>
        </div>
    );
};

export default RPCHealthMonitor;
