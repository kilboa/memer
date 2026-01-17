/**
 * Ankr RPC Proxy for Scaffold UI
 * Securely proxies requests to Ankr with backend API key
 * Priority 4 provider in the multi-provider system
 */

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const ankrUrl = process.env.ANKR_BASE_MAINNET_URL;

        if (!ankrUrl) {
            throw new Error('Ankr URL not configured');
        }

        const response = await fetch(ankrUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(req.body),
        });

        if (!response.ok) {
            throw new Error(`Ankr API error: ${response.status} ${response.statusText}`);
        }

        const data = await response.json();
        return res.status(200).json(data);

    } catch (error) {
        console.error('Ankr RPC Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'Ankr RPC error'
            }
        });
    }
}
