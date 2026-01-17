// RPC Provider Health Check
// Returns status of available RPC providers for frontend health monitoring

export default async function handler(req, res) {
    // Only allow GET requests
    if (req.method !== 'GET') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const chainId = req.query.chainId || process.env.NEXT_PUBLIC_CHAIN_ID || '8453';

        // Define providers based on chain ID
        let providers = [];

        switch (chainId) {
            case '8453': // Base mainnet
                providers = [
                    {
                        name: 'Alchemy',
                        url: process.env.NEXT_ALCHEMY_BASE_NODE_MAINNET_URL || null,
                        priority: 1
                    },
                    {
                        name: 'Infura',
                        url: process.env.NEXT_INFURA_BASE_NODE_MAINNET_URL || null,
                        priority: 2
                    },
                    {
                        name: 'DRPC',
                        url: process.env.NEXT_DRPC_BASE_NODE_MAINNET_URL || null,
                        priority: 3
                    }
                ];
                break;

            case '31337': // Local Anvil
                providers = [
                    {
                        name: 'Local Anvil',
                        url: process.env.NEXT_PUBLIC_ANVIL_RPC_URL || 'http://localhost:8545',
                        priority: 1
                    }
                ];
                break;

            case '84532': // Base Sepolia
                providers = [
                    {
                        name: 'Alchemy Sepolia',
                        url: process.env.ALCHEMY_BASE_SEPOLIA_KEY ?
                            `https://base-sepolia.g.alchemy.com/v2/${process.env.ALCHEMY_BASE_SEPOLIA_KEY}` : null,
                        priority: 1
                    }
                ];
                break;

            default:
                return res.status(400).json({
                    error: `Unsupported chain ID: ${chainId}`
                });
        }

        // Filter out providers without URLs
        providers = providers.filter(p => p.url !== null);

        if (providers.length === 0) {
            return res.status(500).json({
                error: 'No RPC providers configured',
                chainId: chainId
            });
        }

        // Test each provider
        const healthChecks = await Promise.allSettled(
            providers.map(async (provider) => {
                const startTime = Date.now();

                try {
                    const response = await fetch(provider.url, {
                        method: 'POST',
                        headers: {
                            'Content-Type': 'application/json'
                        },
                        body: JSON.stringify({
                            jsonrpc: '2.0',
                            method: 'eth_blockNumber',
                            params: [],
                            id: 1
                        }),
                        timeout: 5000 // 5 second timeout for health checks
                    });

                    const responseTime = Date.now() - startTime;

                    if (!response.ok) {
                        throw new Error(`HTTP ${response.status}: ${response.statusText}`);
                    }

                    const data = await response.json();

                    if (data.error) {
                        throw new Error(`RPC Error: ${data.error.message}`);
                    }

                    if (!data.result) {
                        throw new Error('No block number returned');
                    }

                    // Convert hex block number to decimal for readability
                    const blockNumber = parseInt(data.result, 16);

                    return {
                        name: provider.name,
                        status: 'healthy',
                        responseTime: responseTime,
                        blockNumber: blockNumber,
                        priority: provider.priority
                    };

                } catch (error) {
                    return {
                        name: provider.name,
                        status: 'unhealthy',
                        error: error.message,
                        responseTime: Date.now() - startTime,
                        priority: provider.priority
                    };
                }
            })
        );

        // Process results
        const results = healthChecks.map((result, index) => {
            if (result.status === 'fulfilled') {
                return result.value;
            } else {
                return {
                    name: providers[index].name,
                    status: 'error',
                    error: result.reason?.message || 'Unknown error',
                    priority: providers[index].priority
                };
            }
        });

        // Calculate overall health
        const healthyCount = results.filter(r => r.status === 'healthy').length;
        const totalCount = results.length;
        const healthPercentage = Math.round((healthyCount / totalCount) * 100);

        // Determine overall status
        let overallStatus;
        if (healthyCount === 0) {
            overallStatus = 'critical';
        } else if (healthyCount === totalCount) {
            overallStatus = 'healthy';
        } else {
            overallStatus = 'degraded';
        }

        // Sort results by priority
        results.sort((a, b) => a.priority - b.priority);

        return res.status(200).json({
            chainId: chainId,
            timestamp: new Date().toISOString(),
            overall: {
                status: overallStatus,
                healthyProviders: healthyCount,
                totalProviders: totalCount,
                healthPercentage: healthPercentage
            },
            providers: results
        });

    } catch (error) {
        console.error('Health Check Error:', error);

        return res.status(500).json({
            error: 'Health check failed',
            message: process.env.NODE_ENV === 'development' ? error.message : 'Internal server error',
            timestamp: new Date().toISOString()
        });
    }
}
