/**
 * Universal Dynamic RPC Proxy for Scaffold UI
 * Routes RPC calls to appropriate providers based on environment
 * Supports local Anvil, ngrok tunnel, and mainnet providers
 * Uses dynamic provider discovery - NO hardcoded provider lists
 */

import { createProviderConfig, getNodeProviders, getMEVProviders } from '../../../utils/RPCProviderFactory';

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        const { method, params, provider } = req.body;

        if (!method) {
            return res.status(400).json({ error: 'Missing RPC method' });
        }

        // Check if a specific provider is requested via query parameter or body
        const requestedProvider = req.query.provider || provider;

        if (requestedProvider) {
            // Route to specific provider dynamically
            return await routeToSpecificProvider(req, res, requestedProvider, method, params);
        }

        // Use intelligent routing based on method type
        const isTransactionMethod = method === 'eth_sendTransaction' || method === 'eth_sendRawTransaction';

        if (isTransactionMethod) {
            // For transactions, try MEV protection first, then fallback to regular providers
            return await routeTransactionWithMEVProtection(req, res, method, params);
        } else {
            // For read operations, use regular provider failover
            return await routeReadOperation(req, res, method, params);
        }

    } catch (error) {
        console.error('Dynamic RPC Proxy Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'Internal error'
            }
        });
    }
}

/**
 * Route to a specific provider dynamically
 */
async function routeToSpecificProvider(req, res, providerName, method, params) {
    const allProviders = createProviderConfig();
    const targetProvider = allProviders.find(p =>
        p.name.toLowerCase() === providerName.toLowerCase() ||
        p.name.toLowerCase().includes(providerName.toLowerCase())
    );

    if (!targetProvider) {
        return res.status(400).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32601,
                message: `Provider '${providerName}' not found. Available providers: ${allProviders.map(p => p.name).join(', ')}`
            }
        });
    }

    try {
        const result = await makeDirectRPCCall(targetProvider.url, method, params, req.body.id);
        return res.status(200).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            result
        });
    } catch (error) {
        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: `${targetProvider.name} error: ${error.message}`
            }
        });
    }
}

/**
 * Route transaction with MEV protection
 */
async function routeTransactionWithMEVProtection(req, res, method, params) {
    // Try MEV providers first
    const mevProviders = getMEVProviders();

    for (const provider of mevProviders.sort((a, b) => a.priority - b.priority)) {
        try {
            console.log(`🛡️ Trying MEV provider: ${provider.name}`);
            const result = await makeDirectRPCCall(provider.url, method, params, req.body.id);

            console.log(`✅ Transaction successful via MEV provider: ${provider.name}`);
            return res.status(200).json({
                jsonrpc: '2.0',
                id: req.body.id || 1,
                result
            });
        } catch (error) {
            console.warn(`❌ MEV provider ${provider.name} failed:`, error.message);
            // Continue to next MEV provider
        }
    }

    console.warn('⚠️ All MEV providers failed, falling back to regular providers');

    // Fallback to regular providers
    return await routeReadOperation(req, res, method, params);
}

/**
 * Route read operation with provider failover
 */
async function routeReadOperation(req, res, method, params) {
    const nodeProviders = getNodeProviders();

    if (nodeProviders.length === 0) {
        throw new Error('No NODE providers configured');
    }

    let lastError;

    for (const provider of nodeProviders.sort((a, b) => a.priority - b.priority)) {
        try {
            const result = await makeDirectRPCCall(provider.url, method, params, req.body.id);

            return res.status(200).json({
                jsonrpc: '2.0',
                id: req.body.id || 1,
                result
            });
        } catch (error) {
            lastError = error;
            console.warn(`❌ Provider ${provider.name} failed:`, error.message);
            // Continue to next provider
        }
    }

    // All providers failed
    throw new Error(`All ${nodeProviders.length} providers failed. Last error: ${lastError?.message}`);
}

/**
 * Make direct RPC call to a provider URL
 */
async function makeDirectRPCCall(url, method, params, id) {
    const response = await fetch(url, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json',
        },
        body: JSON.stringify({
            jsonrpc: '2.0',
            id: id || Date.now(),
            method,
            params: params || []
        }),
        signal: AbortSignal.timeout(10000)
    });

    if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`);
    }

    const data = await response.json();

    if (data.error) {
        const error = new Error(data.error.message);
        error.code = data.error.code;
        throw error;
    }

    return data.result;
}
