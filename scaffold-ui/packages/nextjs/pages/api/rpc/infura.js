/**
 * Infura RPC Proxy for Scaffold UI
 * Securely proxies requests to Infura with backend API key
 * Priority 2 provider in the multi-provider system
 */

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const infuraKey = process.env.INFURA_BASE_MAINNET_KEY;

        if (!infuraKey) {
            throw new Error('Infura API key not configured');
        }

        const infuraUrl = `https://base-mainnet.infura.io/v3/${infuraKey}`;

        const response = await fetch(infuraUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(req.body),
        });

        if (!response.ok) {
            throw new Error(`Infura API error: ${response.status} ${response.statusText}`);
        }

        const data = await response.json();
        return res.status(200).json(data);

    } catch (error) {
        console.error('Infura RPC Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'Infura RPC error'
            }
        });
    }
}
