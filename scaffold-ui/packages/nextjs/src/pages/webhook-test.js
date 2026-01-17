import React, { useState, useEffect } from 'react';

/**
 * Webhook & API Test Page - Demonstrates Phase 3 functionality
 * This page shows webhook processing and external API capabilities
 */
export default function WebhookTestPage() {
    const [apiResults, setApiResults] = useState({});
    const [isLoading, setIsLoading] = useState(false);
    const [webhookLogs, setWebhookLogs] = useState([]);
    const [testTokenAddress, setTestTokenAddress] = useState('0x1234567890123456789012345678901234567890');

    // Test API endpoints
    const testHealthAPI = async () => {
        setIsLoading(true);
        try {
            const response = await fetch('/api/v1/health/status');
            const data = await response.json();
            setApiResults(prev => ({ ...prev, health: data }));
            alert(`Health API Success! Status: ${data.status}`);
        } catch (error) {
            alert(`Health API Error: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    const testTokenAPI = async () => {
        if (!testTokenAddress) {
            alert('Please enter a token address');
            return;
        }

        setIsLoading(true);
        try {
            const response = await fetch(`/api/v1/token/metrics?address=${testTokenAddress}`);
            const data = await response.json();

            if (response.ok) {
                setApiResults(prev => ({ ...prev, token: data }));
                alert(`Token API Success! Found: ${data.name || 'Unknown Token'}`);
            } else {
                alert(`Token API Error: ${data.message}`);
            }
        } catch (error) {
            alert(`Token API Error: ${error.message}`);
        } finally {
            setIsLoading(false);
        }
    };

    // Simulate webhook event for testing
    const simulateWebhook = async () => {
        const mockWebhookData = {
            webhookId: "wh_test_123",
            id: `whevt_${Date.now()}`,
            createdAt: new Date().toISOString(),
            type: "ADDRESS_ACTIVITY",
            event: {
                network: "BASE_MAINNET",
                activity: [
                    {
                        fromAddress: "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266",
                        toAddress: "0x70997970C51812dc3A010C7d01b50e0d17dc79C8",
                        blockNum: "0x123456",
                        hash: `0x${Math.random().toString(16).substr(2, 64)}`,
                        value: "1000000000000000000000", // 1000 tokens
                        asset: "MEMER",
                        category: "token",
                        rawContract: {
                            address: testTokenAddress,
                            decimals: 18
                        }
                    }
                ]
            }
        };

        try {
            // Note: In a real scenario, this would be called by Alchemy
            // For testing, we're simulating the webhook call
            const response = await fetch('/api/webhooks/alchemy', {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                    // Note: In real usage, Alchemy would provide the signature
                    'x-alchemy-signature': '0x' + 'test_signature_for_demo'
                },
                body: JSON.stringify(mockWebhookData)
            });

            const result = await response.json();

            // Add to webhook logs
            const logEntry = {
                timestamp: new Date().toISOString(),
                type: mockWebhookData.type,
                status: result.status,
                message: result.message,
                data: mockWebhookData
            };

            setWebhookLogs(prev => [logEntry, ...prev.slice(0, 9)]); // Keep last 10 logs

            if (response.ok) {
                alert(`Webhook simulation ${result.status}! Check logs below.`);
            } else {
                alert(`Webhook simulation failed: ${result.message}`);
            }

        } catch (error) {
            alert(`Webhook simulation error: ${error.message}`);
        }
    };

    // Clear logs
    const clearLogs = () => {
        setWebhookLogs([]);
    };

    return (
        <div className="min-h-screen bg-gray-50 py-8">
            <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
                <div className="mb-8">
                    <h1 className="text-3xl font-bold text-gray-900">
                        Phase 3: Webhook & API Test Dashboard
                    </h1>
                    <p className="mt-2 text-gray-600">
                        Test webhook processing and external API endpoints for the MEMER ecosystem
                    </p>
                </div>

                {/* Configuration Section */}
                <div className="bg-white rounded-lg shadow-sm border p-6 mb-6">
                    <h3 className="text-lg font-medium text-gray-900 mb-4">Test Configuration</h3>
                    <div className="flex items-center space-x-4">
                        <label className="text-sm font-medium text-gray-700">Test Token Address:</label>
                        <input
                            type="text"
                            value={testTokenAddress}
                            onChange={(e) => setTestTokenAddress(e.target.value)}
                            placeholder="0x..."
                            className="flex-1 px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
                        />
                    </div>
                </div>

                {/* API Testing Section */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            API Endpoint Testing
                        </h2>

                        <div className="space-y-4">
                            <button
                                onClick={testHealthAPI}
                                disabled={isLoading}
                                className="w-full p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50"
                            >
                                {isLoading ? 'Testing...' : 'Test Health API'}
                            </button>

                            <button
                                onClick={testTokenAPI}
                                disabled={isLoading}
                                className="w-full p-3 bg-green-600 text-white rounded-lg hover:bg-green-700 disabled:opacity-50"
                            >
                                {isLoading ? 'Testing...' : 'Test Token Metrics API'}
                            </button>
                        </div>

                        <div className="mt-6">
                            <h3 className="text-lg font-medium text-gray-900 mb-2">API Endpoints Available:</h3>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• <code>GET /api/v1/health/status</code> - System health status</li>
                                <li>• <code>GET /api/v1/token/metrics?address=0x...</code> - Token metrics</li>
                                <li>• <code>POST /api/webhooks/alchemy</code> - Alchemy webhook handler</li>
                            </ul>
                        </div>
                    </div>

                    <div className="bg-white rounded-lg shadow-sm border p-6">
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">
                            Webhook Testing
                        </h2>

                        <div className="space-y-4">
                            <button
                                onClick={simulateWebhook}
                                className="w-full p-3 bg-purple-600 text-white rounded-lg hover:bg-purple-700"
                            >
                                Simulate Webhook Event
                            </button>

                            <button
                                onClick={clearLogs}
                                className="w-full p-3 bg-gray-600 text-white rounded-lg hover:bg-gray-700"
                            >
                                Clear Webhook Logs
                            </button>
                        </div>

                        <div className="mt-6">
                            <h3 className="text-lg font-medium text-gray-900 mb-2">Webhook Features:</h3>
                            <ul className="text-sm text-gray-600 space-y-1">
                                <li>• Signature verification (HMAC-SHA256)</li>
                                <li>• Event deduplication</li>
                                <li>• Discord notifications</li>
                                <li>• Real-time processing</li>
                                <li>• Error handling & retry logic</li>
                            </ul>
                        </div>
                    </div>
                </div>

                {/* API Results Section */}
                {Object.keys(apiResults).length > 0 && (
                    <div className="bg-white rounded-lg shadow-sm border p-6 mb-8">
                        <h2 className="text-xl font-semibold text-gray-900 mb-4">API Results</h2>
                        <div className="space-y-4">
                            {Object.entries(apiResults).map(([apiType, result]) => (
                                <div key={apiType} className="border border-gray-200 rounded-lg p-4">
                                    <h3 className="font-medium text-gray-900 mb-2 capitalize">
                                        {apiType} API Response
                                    </h3>
                                    <pre className="text-xs text-gray-600 bg-gray-50 p-3 rounded overflow-x-auto">
                                        {JSON.stringify(result, null, 2)}
                                    </pre>
                                </div>
                            ))}
                        </div>
                    </div>
                )}

                {/* Webhook Logs Section */}
                <div className="bg-white rounded-lg shadow-sm border p-6">
                    <div className="flex items-center justify-between mb-4">
                        <h2 className="text-xl font-semibold text-gray-900">
                            Webhook Processing Logs
                        </h2>
                        <span className="text-sm text-gray-500">
                            {webhookLogs.length} events logged
                        </span>
                    </div>

                    {webhookLogs.length === 0 ? (
                        <div className="text-center py-8 text-gray-500">
                            No webhook events logged yet. Click "Simulate Webhook Event" to test.
                        </div>
                    ) : (
                        <div className="space-y-4">
                            {webhookLogs.map((log, index) => (
                                <div key={index} className="border border-gray-200 rounded-lg p-4">
                                    <div className="flex items-center justify-between mb-2">
                                        <div className="flex items-center space-x-3">
                                            <span className={`px-2 py-1 rounded-full text-xs font-medium ${log.status === 'success' ? 'bg-green-100 text-green-800' :
                                                    log.status === 'error' ? 'bg-red-100 text-red-800' :
                                                        'bg-yellow-100 text-yellow-800'
                                                }`}>
                                                {log.status}
                                            </span>
                                            <span className="text-sm font-medium text-gray-900">
                                                {log.type}
                                            </span>
                                        </div>
                                        <span className="text-xs text-gray-500">
                                            {new Date(log.timestamp).toLocaleTimeString()}
                                        </span>
                                    </div>

                                    <p className="text-sm text-gray-600 mb-2">{log.message}</p>

                                    <details className="text-xs">
                                        <summary className="cursor-pointer text-gray-500 hover:text-gray-700">
                                            View webhook data
                                        </summary>
                                        <pre className="mt-2 text-gray-600 bg-gray-50 p-2 rounded overflow-x-auto">
                                            {JSON.stringify(log.data, null, 2)}
                                        </pre>
                                    </details>
                                </div>
                            ))}
                        </div>
                    )}
                </div>

                {/* Phase 3 Progress Section */}
                <div className="mt-12 bg-purple-50 rounded-lg p-6">
                    <h2 className="text-xl font-semibold text-purple-900 mb-4">
                        🚀 Phase 3 Implementation Progress
                    </h2>
                    <div className="text-purple-800 space-y-2">
                        <p><strong>✅ Webhook Integration:</strong> Alchemy webhook processing with signature verification</p>
                        <p><strong>✅ API Gateway:</strong> REST endpoints for health status and token metrics</p>
                        <p><strong>✅ Event Processing:</strong> Smart filtering and notification routing</p>
                        <p><strong>✅ Discord Integration:</strong> Rich embed notifications for community alerts</p>
                        <p><strong>🔄 Email Notifications:</strong> Framework ready (SendGrid integration pending)</p>
                        <p><strong>✅ Caching System:</strong> Response caching for optimal performance</p>
                        <p><strong>✅ Error Handling:</strong> Comprehensive error recovery and logging</p>
                    </div>
                    <div className="mt-4 text-sm text-purple-700">
                        <p><strong>Next Steps:</strong> Configure actual webhook secrets, Discord URLs, and deploy to production environment.</p>
                    </div>
                </div>
            </div>
        </div>
    );
}
