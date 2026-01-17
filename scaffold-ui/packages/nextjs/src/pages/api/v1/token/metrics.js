import { subgraphClient } from '../../../../utils/MultiSubgraphClient';
import { multiProviderRPC } from '../../../../utils/MultiProviderRPC';

/**
 * Token Metrics API Endpoint
 * Returns comprehensive token statistics and metrics
 */

// Cache for token metrics (in production, use Redis)
const metricsCache = new Map();
const CACHE_TTL = 300000; // 5 minutes

export default async function handler(req, res) {
    if (req.method !== 'GET') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Set CORS headers
        res.setHeader('Access-Control-Allow-Origin', '*');
        res.setHeader('Access-Control-Allow-Methods', 'GET');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

        // Get token address from query parameters
        const { address } = req.query;

        if (!address) {
            return res.status(400).json({
                error: 'Bad Request',
                message: 'Token address is required',
                example: '/api/v1/token/metrics?address=0x...'
            });
        }

        // Validate address format
        if (!isValidAddress(address)) {
            return res.status(400).json({
                error: 'Bad Request',
                message: 'Invalid token address format'
            });
        }

        // Check cache first
        const cacheKey = `token_metrics_${address.toLowerCase()}`;
        const cached = getFromCache(cacheKey);
        if (cached) {
            res.setHeader('X-Cache', 'HIT');
            return res.status(200).json(cached);
        }

        // Fetch token metrics
        const metrics = await getTokenMetrics(address);

        if (!metrics) {
            return res.status(404).json({
                error: 'Not Found',
                message: 'Token not found in subgraph data'
            });
        }

        // Cache the response
        setCache(cacheKey, metrics);

        // Set cache headers
        res.setHeader('Cache-Control', 'public, max-age=300'); // 5 minutes
        res.setHeader('X-Cache', 'MISS');

        return res.status(200).json(metrics);

    } catch (error) {
        console.error('Token metrics API error:', error);

        return res.status(500).json({
            error: 'Internal Server Error',
            message: 'Failed to fetch token metrics',
            details: error.message
        });
    }
}

/**
 * Fetch comprehensive token metrics
 */
async function getTokenMetrics(tokenAddress) {
    try {
        // Query subgraph for token data
        const tokenQuery = `
            query TokenMetrics($tokenAddress: String!) {
                token(id: $tokenAddress) {
                    id
                    name
                    symbol
                    decimals
                    totalSupply
                    holders: holdersCount
                    transfers: transfersCount
                    volume24h
                    priceUSD
                    marketCapUSD
                    createdAtTimestamp
                    createdAtBlockNumber
                }
            }
        `;

        const subgraphData = await subgraphClient.query(tokenQuery, {
            tokenAddress: tokenAddress.toLowerCase()
        });

        if (!subgraphData.token) {
            return null;
        }

        const token = subgraphData.token;

        // Get additional on-chain data
        const [currentBlock, contractInfo] = await Promise.allSettled([
            getCurrentBlockNumber(),
            getContractInfo(tokenAddress)
        ]);

        // Calculate additional metrics
        const additionalMetrics = calculateAdditionalMetrics(token);

        // Construct comprehensive response
        const metrics = {
            address: token.id,
            name: token.name,
            symbol: token.symbol,
            decimals: parseInt(token.decimals),
            totalSupply: token.totalSupply,
            totalSupplyFormatted: formatTokenAmount(token.totalSupply, token.decimals),

            // Holder and transfer metrics
            holders: parseInt(token.holders) || 0,
            transfers24h: parseInt(token.transfers) || 0,

            // Price and market data
            priceUSD: parseFloat(token.priceUSD) || 0,
            volume24h: token.volume24h || '0',
            volume24hUSD: formatUSDValue(token.volume24h),
            marketCapUSD: parseFloat(token.marketCapUSD) || 0,
            marketCapFormatted: formatUSDValue(token.marketCapUSD),

            // Creation info
            createdAt: token.createdAtTimestamp ? new Date(parseInt(token.createdAtTimestamp) * 1000).toISOString() : null,
            createdAtBlock: parseInt(token.createdAtBlockNumber) || null,

            // Additional calculated metrics
            ...additionalMetrics,

            // Current blockchain info
            currentBlock: currentBlock.status === 'fulfilled' ? currentBlock.value : null,
            contractVerified: contractInfo.status === 'fulfilled' ? contractInfo.value.verified : false,

            // Metadata
            lastUpdated: new Date().toISOString(),
            dataSource: 'subgraph',
            chainId: parseInt(process.env.NEXT_PUBLIC_CHAIN_ID) || 8453
        };

        return metrics;

    } catch (error) {
        console.error('Error fetching token metrics:', error);
        throw error;
    }
}

/**
 * Calculate additional metrics from base data
 */
function calculateAdditionalMetrics(token) {
    const totalSupply = parseFloat(token.totalSupply);
    const holders = parseInt(token.holders) || 0;
    const priceUSD = parseFloat(token.priceUSD) || 0;
    const volume24h = parseFloat(token.volume24h) || 0;
    const marketCap = parseFloat(token.marketCapUSD) || 0;

    return {
        // Concentration metrics
        averageHolding: holders > 0 ? totalSupply / holders : 0,
        averageHoldingFormatted: holders > 0 ? formatTokenAmount((totalSupply / holders).toString(), token.decimals) : '0',

        // Liquidity metrics
        volumeToMarketCapRatio: marketCap > 0 ? (volume24h / marketCap) * 100 : 0,

        // Activity metrics
        transfersPerHolder: holders > 0 ? (parseInt(token.transfers) || 0) / holders : 0,

        // Price metrics (would need historical data for real implementation)
        priceChange24h: 0, // Placeholder
        priceChange7d: 0,  // Placeholder

        // Supply metrics
        circulatingSupply: totalSupply, // Assuming all supply is circulating
        circulatingSupplyFormatted: formatTokenAmount(token.totalSupply, token.decimals)
    };
}

/**
 * Get current block number from RPC
 */
async function getCurrentBlockNumber() {
    try {
        const blockNumber = await multiProviderRPC.getBlockNumber();
        return parseInt(blockNumber, 16);
    } catch (error) {
        console.error('Error getting current block number:', error);
        throw error;
    }
}

/**
 * Get contract information
 */
async function getContractInfo(tokenAddress) {
    try {
        // In a real implementation, this would check if contract is verified
        // on block explorer APIs like BaseScan
        return {
            verified: false, // Placeholder
            compiler: null,
            version: null
        };
    } catch (error) {
        console.error('Error getting contract info:', error);
        throw error;
    }
}

/**
 * Cache management functions
 */
function getFromCache(key) {
    const cached = metricsCache.get(key);
    if (cached && Date.now() - cached.timestamp < CACHE_TTL) {
        return cached.data;
    }
    if (cached) {
        metricsCache.delete(key);
    }
    return null;
}

function setCache(key, data) {
    metricsCache.set(key, {
        data,
        timestamp: Date.now()
    });

    // Cleanup old cache entries
    if (metricsCache.size > 100) {
        const oldestKey = metricsCache.keys().next().value;
        metricsCache.delete(oldestKey);
    }
}

/**
 * Utility functions
 */
function isValidAddress(address) {
    return /^0x[a-fA-F0-9]{40}$/.test(address);
}

function formatTokenAmount(value, decimals = 18) {
    if (!value) return '0';

    const amount = parseFloat(value) / Math.pow(10, decimals);

    if (amount >= 1e9) {
        return `${(amount / 1e9).toFixed(2)}B`;
    } else if (amount >= 1e6) {
        return `${(amount / 1e6).toFixed(2)}M`;
    } else if (amount >= 1e3) {
        return `${(amount / 1e3).toFixed(2)}K`;
    } else {
        return amount.toLocaleString(undefined, { maximumFractionDigits: 2 });
    }
}

function formatUSDValue(value) {
    if (!value || value === '0') return '$0';

    const amount = parseFloat(value);

    if (amount >= 1e9) {
        return `$${(amount / 1e9).toFixed(2)}B`;
    } else if (amount >= 1e6) {
        return `$${(amount / 1e6).toFixed(2)}M`;
    } else if (amount >= 1e3) {
        return `$${(amount / 1e3).toFixed(2)}K`;
    } else {
        return `$${amount.toLocaleString(undefined, { maximumFractionDigits: 2 })}`;
    }
}
