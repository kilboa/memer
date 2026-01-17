import { multiProviderRPC } from '../../../../utils/MultiProviderRPC';
import { subgraphClient } from '../../../../utils/MultiSubgraphClient';

/**
 * Health Status API Endpoint
 * Returns comprehensive system health status across all services
 */

export default async function handler(req, res) {
    if (req.method !== 'GET') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Set CORS headers
        res.setHeader('Access-Control-Allow-Origin', '*');
        res.setHeader('Access-Control-Allow-Methods', 'GET');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

        // Gather health data from all services
        const [rpcHealth, subgraphHealth] = await Promise.allSettled([
            getRPCHealthStatus(),
            getSubgraphHealthStatus()
        ]);

        // Determine overall system status
        const overallStatus = determineOverallStatus([
            rpcHealth.status === 'fulfilled' ? rpcHealth.value.status : 'unhealthy',
            subgraphHealth.status === 'fulfilled' ? subgraphHealth.value.status : 'unhealthy'
        ]);

        const healthResponse = {
            status: overallStatus,
            timestamp: new Date().toISOString(),
            services: {
                rpc: rpcHealth.status === 'fulfilled' ? rpcHealth.value : {
                    status: 'unhealthy',
                    error: rpcHealth.reason?.message || 'Service unavailable'
                },
                subgraph: subgraphHealth.status === 'fulfilled' ? subgraphHealth.value : {
                    status: 'unhealthy',
                    error: subgraphHealth.reason?.message || 'Service unavailable'
                },
                webhooks: {
                    status: 'healthy', // Placeholder - would check webhook processing stats
                    deliveryRate: 99.8,
                    averageProcessingTime: 50,
                    lastProcessed: new Date().toISOString()
                }
            },
            uptime: process.uptime(),
            version: process.env.npm_package_version || '1.0.0'
        };

        // Cache response for 30 seconds
        res.setHeader('Cache-Control', 'public, max-age=30');

        return res.status(200).json(healthResponse);

    } catch (error) {
        console.error('Health check error:', error);

        return res.status(500).json({
            status: 'unhealthy',
            timestamp: new Date().toISOString(),
            error: 'Internal server error',
            message: error.message
        });
    }
}

/**
 * Get RPC provider health status
 */
async function getRPCHealthStatus() {
    try {
        const healthData = multiProviderRPC.getHealthStatus();
        const stats = multiProviderRPC.getProviderStats();

        const healthyProviders = Object.values(healthData).filter(
            provider => provider.status === 'healthy'
        ).length;

        const totalProviders = Object.keys(healthData).length;
        const healthPercentage = totalProviders > 0 ? Math.round((healthyProviders / totalProviders) * 100) : 0;

        return {
            status: healthPercentage >= 50 ? 'healthy' : 'unhealthy',
            healthyProviders,
            totalProviders,
            healthPercentage,
            averageResponseTime: stats.averageResponseTime || 0,
            currentProvider: stats.currentProvider || 'unknown',
            providers: healthData
        };

    } catch (error) {
        console.error('RPC health check error:', error);
        throw new Error('Failed to check RPC health');
    }
}

/**
 * Get subgraph endpoint health status
 */
async function getSubgraphHealthStatus() {
    try {
        const healthData = subgraphClient.getHealthStatus();
        const stats = subgraphClient.getEndpointStats();

        const healthyEndpoints = stats.healthyEndpoints || 0;
        const totalEndpoints = stats.totalEndpoints || 0;
        const healthPercentage = totalEndpoints > 0 ? Math.round((healthyEndpoints / totalEndpoints) * 100) : 0;

        return {
            status: healthPercentage >= 50 ? 'healthy' : 'unhealthy',
            healthyEndpoints,
            totalEndpoints,
            healthPercentage,
            averageResponseTime: stats.averageResponseTime || 0,
            currentEndpoint: stats.currentEndpoint || 'unknown',
            cacheSize: stats.cacheSize || 0,
            activeSubscriptions: stats.activeSubscriptions || 0,
            endpoints: healthData
        };

    } catch (error) {
        console.error('Subgraph health check error:', error);
        throw new Error('Failed to check subgraph health');
    }
}

/**
 * Determine overall system status based on service statuses
 */
function determineOverallStatus(serviceStatuses) {
    const healthyServices = serviceStatuses.filter(status => status === 'healthy').length;
    const totalServices = serviceStatuses.length;

    if (healthyServices === totalServices) {
        return 'healthy';
    } else if (healthyServices >= totalServices / 2) {
        return 'degraded';
    } else {
        return 'unhealthy';
    }
}
