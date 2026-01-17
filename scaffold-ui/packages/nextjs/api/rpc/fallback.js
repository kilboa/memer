// RPC Fallback System
// Automatically tries multiple providers in priority order for reliability

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const { method, params, id = 1 } = req.body;

        // Validate required fields
        if (!method) {
            return res.status(400).json({
                error: 'Missing required field: method',
                id: id
            });
        }

        // Get chain ID from request or default to Base mainnet
        const chainId = req.body.chainId || process.env.NEXT_PUBLIC_CHAIN_ID || '8453';

        // Define providers in priority order based on chain ID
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
                    error: `Unsupported chain ID: ${chainId}`,
                    id: id
                });
        }

        // Filter out providers without URLs and sort by priority
        providers = providers
            .filter(p => p.url !== null)
            .sort((a, b) => a.priority - b.priority);

        if (providers.length === 0) {
            return res.status(500).json({
                jsonrpc: '2.0',
                error: {
                    code: -32603,
                    message: 'No RPC providers configured'
                },
                id: id
            });
        }

        // Prepare RPC request
        const rpcRequest = {
            jsonrpc: '2.0',
            method: method,
            params: params || [],
            id: id
        };

        let lastError = null;
        const attemptedProviders = [];

        // Try each provider in order
        for (const provider of providers) {
            try {
                const startTime = Date.now();

                const response = await fetch(provider.url, {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                        'User-Agent': 'Memer-Scaffold-UI/1.0'
                    },
                    body: JSON.stringify(rpcRequest),
                    timeout: 10000 // 10 second timeout per provider
                });

                const responseTime = Date.now() - startTime;

                if (!response.ok) {
                    throw new Error(`HTTP ${response.status}: ${response.statusText}`);
                }

                const data = await response.json();

                // Check for RPC errors
                if (data.error) {
                    throw new Error(`RPC Error: ${data.error.message} (Code: ${data.error.code})`);
                }

                // Success! Log the successful provider and return
                console.log(`RPC Fallback Success: ${provider.name} (${responseTime}ms)`);

                // Add success metadata to response
                const successResponse = {
                    ...data,
                    _meta: {
                        provider: provider.name,
                        responseTime: responseTime,
                        attemptedProviders: attemptedProviders.length + 1,
                        chainId: chainId
                    }
                };

                return res.status(200).json(successResponse);

            } catch (error) {
                lastError = error;
                attemptedProviders.push({
                    name: provider.name,
                    error: error.message,
                    priority: provider.priority
                });

                console.warn(`RPC Fallback Failed: ${provider.name} - ${error.message}`);

                // Continue to next provider
                continue;
            }
        }

        // All providers failed
        console.error('RPC Fallback: All providers failed', {
            chainId: chainId,
            method: method,
            attemptedProviders: attemptedProviders,
            lastError: lastError?.message
        });

        return res.status(503).json({
            jsonrpc: '2.0',
            error: {
                code: -32603,
                message: 'All RPC providers failed',
                data: {
                    chainId: chainId,
                    attemptedProviders: attemptedProviders,
                    lastError: lastError?.message,
                    totalProviders: providers.length
                }
            },
            id: id
        });

    } catch (error) {
        console.error('RPC Fallback System Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            error: {
                code: -32603,
                message: 'Fallback system error',
                data: process.env.NODE_ENV === 'development' ? error.message : undefined
            },
            id: req.body?.id || 1
        });
    }
}
