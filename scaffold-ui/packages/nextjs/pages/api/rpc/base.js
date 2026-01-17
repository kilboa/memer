/**
 * Base Official RPC Proxy for Scaffold UI
 * Proxies requests to Base's official public RPC endpoint
 * Priority 5 provider in the multi-provider system (public endpoint, no API key needed)
 */

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const baseUrl = 'https://mainnet.base.org';

        const response = await fetch(baseUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(req.body),
        });

        if (!response.ok) {
            throw new Error(`Base Official API error: ${response.status} ${response.statusText}`);
        }

        const data = await response.json();
        return res.status(200).json(data);

    } catch (error) {
        console.error('Base Official RPC Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'Base Official RPC error'
            }
        });
    }
}
