/**
 * MEV Protection RPC Proxy for Scaffold UI
 * Routes transaction submissions through MEV protection services
 * Uses dynamic MEV provider discovery via RPCProviderFactory
 */

import { getMEVProviders } from '../../../utils/RPCProviderFactory';

export default async function handler(req, res) {
    // Only allow POST requests
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Check if this is a transaction submission method
        const { method } = req.body;
        const isTransactionMethod = method === 'eth_sendTransaction' || method === 'eth_sendRawTransaction';

        if (!isTransactionMethod) {
            return res.status(400).json({
                jsonrpc: '2.0',
                id: req.body.id || 1,
                error: {
                    code: -32601,
                    message: 'MEV protection only available for transaction submission methods'
                }
            });
        }

        // Get MEV providers dynamically from environment variables
        const mevProviders = getMEVProviders();

        if (mevProviders.length === 0) {
            console.warn('⚠️ No MEV providers configured, falling back to hardcoded MEVBlocker');
            // Fallback to hardcoded MEVBlocker if no dynamic providers found
            mevProviders.push({
                name: 'MEVBlocker-Fallback',
                url: 'https://rpc.mevblocker.io',
                priority: 1,
                type: 'mev'
            });
        }

        console.log(`🛡️ Attempting MEV protection with ${mevProviders.length} providers`);

        // Try each MEV provider in priority order
        for (const provider of mevProviders.sort((a, b) => a.priority - b.priority)) {
            try {
                console.log(`🛡️ Trying MEV provider: ${provider.name} (${provider.url})`);

                const response = await fetch(provider.url, {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify(req.body),
                    signal: AbortSignal.timeout(provider.timeout || 6000)
                });

                if (response.ok) {
                    const data = await response.json();

                    if (!data.error) {
                        console.log(`✅ MEV protection successful via ${provider.name}`);
                        return res.status(200).json(data);
                    } else {
                        console.warn(`⚠️ ${provider.name} returned RPC error:`, data.error);
                        // Continue to next provider
                    }
                } else {
                    throw new Error(`HTTP ${response.status}: ${response.statusText}`);
                }

            } catch (providerError) {
                console.warn(`❌ ${provider.name} failed:`, providerError.message);
                // Continue to next provider
            }
        }

        // If all MEV providers fail, return error
        throw new Error(`All ${mevProviders.length} MEV protection services unavailable`);

    } catch (error) {
        console.error('MEV Protection Error:', error);

        return res.status(500).json({
            jsonrpc: '2.0',
            id: req.body.id || 1,
            error: {
                code: -32603,
                message: error.message || 'MEV protection failed'
            }
        });
    }
}
