/**
 * Alchemy RPC Proxy for Scaffold UI
 * Securely proxies requests to Alchemy using dynamic environment variable discovery
 */

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Use new NEXT_ prefixed environment variable for full URL
        const alchemyUrl = process.env.NEXT_ALCHEMY_BASE_NODE_MAINNET_URL;

        if (!alchemyUrl) {
            // Fallback to legacy key-based construction for backward compatibility
            const alchemyKey = process.env.ALCHEMY_BASE_MAINNET_KEY;

            if (!alchemyKey) {
                throw new Error('Alchemy configuration not found. Expected NEXT_ALCHEMY_BASE_NODE_MAINNET_URL or ALCHEMY_BASE_MAINNET_KEY');
            }

            console.warn('⚠️ Using legacy Alchemy key configuration. Consider migrating to NEXT_ALCHEMY_BASE_NODE_MAINNET_URL');
            const legacyUrl = `https://base-mainnet.g.alchemy.com/v2/${alchemyKey}`;

            const response = await fetch(legacyUrl, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(req.body),
                signal: AbortSignal.timeout(5000)
            });

            if (!response.ok) {
                throw new Error(`Alchemy API error: ${response.status} ${response.statusText}`);
            }

            const data = await response.json();
            return res.status(200).json(data);
        }

        console.log('✅ Using dynamic Alchemy configuration:', alchemyUrl.substring(0, 50) + '...');

        const response = await fetch(alchemyUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(req.body),
            signal: AbortSignal.timeout(5000)
        });

        if (!response.ok) {
            throw new Error(`Alchemy API error: ${response.status} ${response.statusText}`);
        }

        const data = await response.json();
        return res.status(200).json(data);

    } catch (error) {
        console.error('Alchemy RPC Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'Alchemy RPC error'
            }
        });
    }
}
