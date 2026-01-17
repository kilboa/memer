/**
 * RPC Health Check API for Scaffold UI
 * Returns health status of all configured RPC providers
 */

import { multiProviderRPC } from '../../../utils/MultiProviderRPC';

export default async function handler(req, res) {
    // Only allow GET requests
    if (req.method !== 'GET') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Get health status from MultiProviderRPC
        const healthStatus = multiProviderRPC.getHealthStatus();
        const providerStats = multiProviderRPC.getProviderStats();

        return res.status(200).json({
            status: 'ok',
            timestamp: new Date().toISOString(),
            providers: healthStatus,
            stats: providerStats,
            environment: {
                chainId: process.env.NEXT_PUBLIC_CHAIN_ID,
                isLocal: process.env.NEXT_PUBLIC_CHAIN_ID === '31337',
                anvilUrl: process.env.NEXT_PUBLIC_ANVIL_RPC_URL
            }
        });

    } catch (error) {
        console.error('Health Check Error:', error);

        return res.status(500).json({
            status: 'error',
            timestamp: new Date().toISOString(),
            error: error.message || 'Health check failed'
        });
    }
}
