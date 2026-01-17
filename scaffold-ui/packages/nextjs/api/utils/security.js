// Security Utilities for Scaffold UI
// Provides rate limiting, request validation, and basic security measures

// Simple in-memory rate limiting (for production, use Redis or similar)
const rateLimitStore = new Map();

// Rate limiting configuration
const RATE_LIMITS = {
    default: { requests: 100, window: 60000 }, // 100 requests per minute
    rpc: { requests: 200, window: 60000 },     // 200 RPC calls per minute
    health: { requests: 10, window: 60000 }    // 10 health checks per minute
};

// Clean up old rate limit entries every 5 minutes
setInterval(() => {
    const now = Date.now();
    for (const [key, data] of rateLimitStore.entries()) {
        if (now - data.resetTime > data.window) {
            rateLimitStore.delete(key);
        }
    }
}, 5 * 60 * 1000);

/**
 * Rate limiting middleware
 * @param {string} identifier - Usually IP address or user ID
 * @param {string} type - Type of request (default, rpc, health)
 * @returns {object} - { allowed: boolean, remaining: number, resetTime: number }
 */
export function checkRateLimit(identifier, type = 'default') {
    const config = RATE_LIMITS[type] || RATE_LIMITS.default;
    const key = `${identifier}:${type}`;
    const now = Date.now();

    let rateLimitData = rateLimitStore.get(key);

    if (!rateLimitData || now - rateLimitData.resetTime > config.window) {
        // Reset or create new rate limit data
        rateLimitData = {
            requests: 0,
            resetTime: now,
            window: config.window
        };
    }

    rateLimitData.requests++;
    rateLimitStore.set(key, rateLimitData);

    const allowed = rateLimitData.requests <= config.requests;
    const remaining = Math.max(0, config.requests - rateLimitData.requests);

    return {
        allowed,
        remaining,
        resetTime: rateLimitData.resetTime + config.window,
        limit: config.requests
    };
}

/**
 * Get client IP address from request
 * @param {object} req - Next.js request object
 * @returns {string} - Client IP address
 */
export function getClientIP(req) {
    // Check various headers for the real IP
    const forwarded = req.headers['x-forwarded-for'];
    const realIP = req.headers['x-real-ip'];
    const cfConnectingIP = req.headers['cf-connecting-ip']; // Cloudflare
    const vercelForwardedFor = req.headers['x-vercel-forwarded-for']; // Vercel

    if (forwarded) {
        // x-forwarded-for can contain multiple IPs, take the first one
        return forwarded.split(',')[0].trim();
    }

    if (vercelForwardedFor) {
        return vercelForwardedFor.split(',')[0].trim();
    }

    if (cfConnectingIP) {
        return cfConnectingIP;
    }

    if (realIP) {
        return realIP;
    }

    // Fallback to connection remote address
    return req.connection?.remoteAddress ||
        req.socket?.remoteAddress ||
        req.connection?.socket?.remoteAddress ||
        'unknown';
}

/**
 * Validate RPC method to prevent abuse
 * @param {string} method - RPC method name
 * @returns {object} - { valid: boolean, reason?: string }
 */
export function validateRPCMethod(method) {
    // Allowed RPC methods for public use
    const allowedMethods = [
        // Standard Ethereum JSON-RPC methods
        'eth_blockNumber',
        'eth_getBalance',
        'eth_getTransactionCount',
        'eth_getCode',
        'eth_call',
        'eth_estimateGas',
        'eth_gasPrice',
        'eth_getBlockByNumber',
        'eth_getBlockByHash',
        'eth_getTransactionByHash',
        'eth_getTransactionReceipt',
        'eth_getLogs',
        'eth_getStorageAt',
        'eth_sendRawTransaction',
        'eth_chainId',
        'net_version',
        'web3_clientVersion',

        // EIP-1559 methods
        'eth_maxPriorityFeePerGas',
        'eth_feeHistory',

        // Common wallet methods
        'eth_accounts',
        'eth_requestAccounts',
        'wallet_switchEthereumChain',
        'wallet_addEthereumChain'
    ];

    if (!method || typeof method !== 'string') {
        return { valid: false, reason: 'Method must be a non-empty string' };
    }

    if (!allowedMethods.includes(method)) {
        return { valid: false, reason: `Method '${method}' is not allowed` };
    }

    return { valid: true };
}

/**
 * Validate request parameters
 * @param {any} params - RPC parameters
 * @returns {object} - { valid: boolean, reason?: string }
 */
export function validateRPCParams(params) {
    // Basic validation - params should be an array or undefined
    if (params !== undefined && !Array.isArray(params)) {
        return { valid: false, reason: 'Parameters must be an array or undefined' };
    }

    // Limit array size to prevent abuse
    if (Array.isArray(params) && params.length > 10) {
        return { valid: false, reason: 'Too many parameters (max 10)' };
    }

    return { valid: true };
}

/**
 * Security middleware for API routes
 * @param {object} req - Next.js request object
 * @param {object} res - Next.js response object
 * @param {string} type - Type of endpoint (rpc, health, etc.)
 * @returns {object} - { allowed: boolean, rateLimitInfo?: object }
 */
export function securityMiddleware(req, res, type = 'default') {
    const clientIP = getClientIP(req);

    // Check rate limiting
    const rateLimitResult = checkRateLimit(clientIP, type);

    // Add rate limit headers
    res.setHeader('X-RateLimit-Limit', rateLimitResult.limit);
    res.setHeader('X-RateLimit-Remaining', rateLimitResult.remaining);
    res.setHeader('X-RateLimit-Reset', Math.ceil(rateLimitResult.resetTime / 1000));

    if (!rateLimitResult.allowed) {
        return {
            allowed: false,
            rateLimitInfo: rateLimitResult,
            error: {
                code: 429,
                message: 'Rate limit exceeded',
                retryAfter: Math.ceil((rateLimitResult.resetTime - Date.now()) / 1000)
            }
        };
    }

    // Add security headers
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('X-XSS-Protection', '1; mode=block');

    // CORS headers for API endpoints
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    return {
        allowed: true,
        rateLimitInfo: rateLimitResult,
        clientIP: clientIP
    };
}

/**
 * Log security events
 * @param {string} event - Event type
 * @param {object} details - Event details
 */
export function logSecurityEvent(event, details) {
    const timestamp = new Date().toISOString();
    const logEntry = {
        timestamp,
        event,
        ...details
    };

    // In production, you might want to send this to a logging service
    console.log('Security Event:', JSON.stringify(logEntry));
}

/**
 * Sanitize error messages for production
 * @param {Error} error - Error object
 * @param {boolean} isDevelopment - Whether in development mode
 * @returns {string} - Sanitized error message
 */
export function sanitizeError(error, isDevelopment = false) {
    if (isDevelopment) {
        return error.message;
    }

    // In production, return generic messages for security
    const genericMessages = {
        'ECONNREFUSED': 'Service temporarily unavailable',
        'ETIMEDOUT': 'Request timeout',
        'ENOTFOUND': 'Service unavailable',
        'ECONNRESET': 'Connection error'
    };

    // Check if it's a known error type
    for (const [errorCode, message] of Object.entries(genericMessages)) {
        if (error.message.includes(errorCode)) {
            return message;
        }
    }

    // Default generic message
    return 'Internal server error';
}

export default {
    checkRateLimit,
    getClientIP,
    validateRPCMethod,
    validateRPCParams,
    securityMiddleware,
    logSecurityEvent,
    sanitizeError
};
