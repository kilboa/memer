// RPC Proxy with API Key Injection
// This replaces direct NEXT_PUBLIC_ALCHEMY_API_KEY exposure
// Handles secure RPC requests with backend API key injection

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

        // Select RPC provider based on chain ID
        let rpcUrl;
        let apiKey;

        switch (chainId) {
            case '8453': // Base mainnet
                apiKey = process.env.ALCHEMY_BASE_MAINNET_KEY;
                if (!apiKey) {
                    throw new Error('Alchemy Base mainnet API key not configured');
                }
                rpcUrl = `https://base-mainnet.g.alchemy.com/v2/${apiKey}`;
                break;

            case '31337': // Local Anvil
                rpcUrl = process.env.NEXT_PUBLIC_ANVIL_RPC_URL || 'http://localhost:8545';
                break;

            case '84532': // Base Sepolia testnet
                apiKey = process.env.ALCHEMY_BASE_SEPOLIA_KEY;
                if (!apiKey) {
                    throw new Error('Alchemy Base Sepolia API key not configured');
                }
                rpcUrl = `https://base-sepolia.g.alchemy.com/v2/${apiKey}`;
                break;

            default:
                return res.status(400).json({
                    error: `Unsupported chain ID: ${chainId}`,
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

        // Make the RPC call
        const response = await fetch(rpcUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'User-Agent': 'Memer-Scaffold-UI/1.0'
            },
            body: JSON.stringify(rpcRequest),
            timeout: 30000 // 30 second timeout
        });

        if (!response.ok) {
            throw new Error(`RPC provider returned ${response.status}: ${response.statusText}`);
        }

        const data = await response.json();

        // Return the RPC response
        return res.status(200).json(data);

    } catch (error) {
        console.error('RPC Proxy Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            error: {
                code: -32603,
                message: 'Internal error',
                data: process.env.NODE_ENV === 'development' ? error.message : undefined
            },
            id: req.body?.id || 1
        });
    }
}
