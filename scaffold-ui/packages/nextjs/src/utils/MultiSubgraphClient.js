/**
 * Multi-Subgraph Client for MEMER Ecosystem (Next.js)
 * Provides automatic failover across multiple subgraph endpoints with health monitoring
 */

class MultiSubgraphClient {
    constructor() {
        this.endpoints = [
            {
                name: 'Local-Graph-Node',
                url: process.env.NEXT_PUBLIC_LOCAL_GRAPH_URL || 'http://localhost:8000/subgraphs/name/memer-ecosystem',
                priority: 0, // Highest priority for local development
                isLocal: true,
                rateLimitReset: null
            },
            {
                name: 'Alchemy-Subgraphs',
                url: process.env.NEXT_PUBLIC_ALCHEMY_SUBGRAPH_URL,
                priority: 1,
                isLocal: false,
                rateLimitReset: null
            },
            {
                name: 'TheGraph-Network',
                url: process.env.NEXT_PUBLIC_THEGRAPH_SUBGRAPH_URL,
                priority: 2,
                isLocal: false,
                rateLimitReset: null
            },
            {
                name: 'Goldsky',
                url: process.env.NEXT_PUBLIC_GOLDSKY_SUBGRAPH_URL,
                priority: 3,
                isLocal: false,
                rateLimitReset: null
            }
        ].filter(endpoint => endpoint.url); // Only include endpoints with URLs

        this.currentEndpoint = 0;
        this.healthStatus = new Map();
        this.queryCache = new Map();
        this.subscriptions = new Map();
        this.isLocalDevelopment = process.env.NEXT_PUBLIC_CHAIN_ID === '31337';

        // Configuration
        this.config = {
            cacheTimeout: parseInt(process.env.SUBGRAPH_CACHE_TTL) || 300000, // 5 minutes
            maxRetries: parseInt(process.env.SUBGRAPH_MAX_RETRIES) || 3,
            requestTimeout: parseInt(process.env.SUBGRAPH_TIMEOUT) || 10000, // 10 seconds
            batchSize: parseInt(process.env.SUBGRAPH_BATCH_SIZE) || 10,
            healthCheckInterval: 30000 // 30 seconds
        };

        // Initialize health monitoring
        this.startHealthMonitoring();

        console.log(`🔗 MultiSubgraphClient initialized with ${this.endpoints.length} endpoints`);
        console.log(`🏠 Local development mode: ${this.isLocalDevelopment}`);
    }

    /**
     * Execute a GraphQL query with automatic failover
     */
    async query(query, variables = {}, options = {}) {
        const cacheKey = this.generateCacheKey(query, variables);

        // Check cache first
        if (!options.skipCache) {
            const cached = this.getFromCache(cacheKey);
            if (cached) {
                return cached;
            }
        }

        const maxRetries = options.maxRetries || this.config.maxRetries;
        let lastError;

        // In local development, prioritize local graph node
        if (this.isLocalDevelopment) {
            const localEndpoint = this.endpoints.find(e => e.isLocal);
            if (localEndpoint) {
                try {
                    const result = await this.executeQuery(localEndpoint, query, variables);
                    this.recordSuccess(localEndpoint, Date.now());
                    this.setCache(cacheKey, result);
                    return result;
                } catch (error) {
                    console.warn(`⚠️ Local graph node failed: ${error.message}`);
                    this.recordFailure(localEndpoint, error);
                }
            }
        }

        // Try all endpoints with failover
        for (let attempt = 0; attempt < maxRetries; attempt++) {
            const endpoint = this.getCurrentEndpoint();

            try {
                const startTime = Date.now();
                const result = await this.executeQuery(endpoint, query, variables);

                // Track successful request
                this.recordSuccess(endpoint, Date.now() - startTime);
                this.setCache(cacheKey, result);
                return result;

            } catch (error) {
                lastError = error;
                this.recordFailure(endpoint, error);

                // Handle rate limiting
                if (error.extensions?.code === 'RATE_LIMITED') {
                    this.handleRateLimit(endpoint, error);
                }

                // Move to next endpoint
                this.rotateEndpoint();
            }
        }

        throw new Error(`All subgraph endpoints failed. Last error: ${lastError.message}`);
    }

    /**
     * Execute a GraphQL subscription with automatic failover
     */
    async subscribe(query, variables = {}, callback, options = {}) {
        const subscriptionId = this.generateSubscriptionId(query, variables);

        // Store subscription info
        this.subscriptions.set(subscriptionId, {
            query,
            variables,
            callback,
            options,
            isActive: true,
            reconnectAttempts: 0
        });

        return this.establishSubscription(subscriptionId);
    }

    /**
     * Execute query against specific endpoint
     */
    async executeQuery(endpoint, query, variables) {
        if (!endpoint.url) {
            throw new Error(`Endpoint ${endpoint.name} has no URL configured`);
        }

        const controller = new AbortController();
        const timeoutId = setTimeout(() => controller.abort(), this.config.requestTimeout);

        try {
            const response = await fetch(endpoint.url, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                },
                body: JSON.stringify({
                    query,
                    variables
                }),
                signal: controller.signal
            });

            clearTimeout(timeoutId);

            if (!response.ok) {
                throw new Error(`HTTP ${response.status}: ${response.statusText}`);
            }

            const data = await response.json();

            if (data.errors && data.errors.length > 0) {
                const error = new Error(data.errors[0].message);
                error.extensions = data.errors[0].extensions;
                throw error;
            }

            return data.data;

        } catch (error) {
            clearTimeout(timeoutId);
            throw error;
        }
    }

    /**
     * Establish WebSocket subscription
     */
    async establishSubscription(subscriptionId) {
        const subscription = this.subscriptions.get(subscriptionId);
        if (!subscription) return;

        const endpoint = this.getCurrentEndpoint();
        const wsUrl = endpoint.url.replace('http', 'ws').replace('https', 'wss');

        try {
            // For now, simulate subscription with polling
            // In production, implement proper WebSocket connection
            const pollInterval = setInterval(async () => {
                if (!subscription.isActive) {
                    clearInterval(pollInterval);
                    return;
                }

                try {
                    const result = await this.query(subscription.query, subscription.variables, { skipCache: true });
                    subscription.callback(result);
                } catch (error) {
                    console.error(`Subscription polling error: ${error.message}`);
                    // Attempt reconnection logic here
                }
            }, 5000); // Poll every 5 seconds

            return {
                unsubscribe: () => {
                    subscription.isActive = false;
                    clearInterval(pollInterval);
                    this.subscriptions.delete(subscriptionId);
                }
            };

        } catch (error) {
            console.error(`Failed to establish subscription: ${error.message}`);
            throw error;
        }
    }

    /**
     * Cache management
     */
    generateCacheKey(query, variables) {
        return `${query.replace(/\s+/g, ' ').trim()}_${JSON.stringify(variables)}`;
    }

    getFromCache(key) {
        const cached = this.queryCache.get(key);
        if (cached && Date.now() - cached.timestamp < this.config.cacheTimeout) {
            return cached.data;
        }
        if (cached) {
            this.queryCache.delete(key);
        }
        return null;
    }

    setCache(key, data) {
        this.queryCache.set(key, {
            data,
            timestamp: Date.now()
        });

        // Cleanup old cache entries
        if (this.queryCache.size > 1000) {
            const oldestKey = this.queryCache.keys().next().value;
            this.queryCache.delete(oldestKey);
        }
    }

    clearCache() {
        this.queryCache.clear();
    }

    /**
     * Endpoint management
     */
    getCurrentEndpoint() {
        return this.endpoints[this.currentEndpoint];
    }

    rotateEndpoint() {
        this.currentEndpoint = (this.currentEndpoint + 1) % this.endpoints.length;
    }

    /**
     * Health monitoring
     */
    recordSuccess(endpoint, responseTime) {
        this.healthStatus.set(endpoint.name, {
            status: 'healthy',
            lastSuccess: Date.now(),
            responseTime,
            consecutiveFailures: 0,
            syncStatus: 'synced' // TODO: Implement actual sync status check
        });
    }

    recordFailure(endpoint, error) {
        const current = this.healthStatus.get(endpoint.name) || { consecutiveFailures: 0 };
        this.healthStatus.set(endpoint.name, {
            ...current,
            status: 'unhealthy',
            lastFailure: Date.now(),
            lastError: error.message,
            consecutiveFailures: current.consecutiveFailures + 1
        });
    }

    handleRateLimit(endpoint, error) {
        // Extract rate limit reset time from error or headers
        const resetTime = this.extractRateLimitReset(error);
        endpoint.rateLimitReset = resetTime;
        console.warn(`⏰ Rate limit hit for ${endpoint.name}, reset at: ${new Date(resetTime)}`);
    }

    extractRateLimitReset(error) {
        // Default to 5 minutes from now if no specific reset time
        return Date.now() + 300000;
    }

    startHealthMonitoring() {
        // Periodic health checks
        setInterval(() => {
            this.performHealthChecks();
        }, this.config.healthCheckInterval);
    }

    async performHealthChecks() {
        const healthQuery = `
            query HealthCheck {
                _meta {
                    block {
                        number
                        timestamp
                    }
                    deployment
                    hasIndexingErrors
                }
            }
        `;

        const healthPromises = this.endpoints.map(async (endpoint) => {
            try {
                const startTime = Date.now();
                const result = await this.executeQuery(endpoint, healthQuery, {});

                const responseTime = Date.now() - startTime;
                const blockNumber = result._meta?.block?.number;
                const hasErrors = result._meta?.hasIndexingErrors;

                this.healthStatus.set(endpoint.name, {
                    status: hasErrors ? 'degraded' : 'healthy',
                    lastSuccess: Date.now(),
                    responseTime,
                    consecutiveFailures: 0,
                    syncStatus: blockNumber ? 'synced' : 'syncing',
                    blockNumber: blockNumber ? parseInt(blockNumber) : null,
                    hasIndexingErrors: hasErrors
                });

            } catch (error) {
                this.recordFailure(endpoint, error);
            }
        });

        await Promise.allSettled(healthPromises);
    }

    /**
     * Subscription management
     */
    generateSubscriptionId(query, variables) {
        return `sub_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
    }

    unsubscribeAll() {
        this.subscriptions.forEach((subscription, id) => {
            subscription.isActive = false;
        });
        this.subscriptions.clear();
    }

    /**
     * Get health status and statistics
     */
    getHealthStatus() {
        return Object.fromEntries(this.healthStatus);
    }

    getEndpointStats() {
        const stats = {
            totalEndpoints: this.endpoints.length,
            currentEndpoint: this.endpoints[this.currentEndpoint].name,
            healthyEndpoints: 0,
            unhealthyEndpoints: 0,
            averageResponseTime: 0,
            cacheSize: this.queryCache.size,
            activeSubscriptions: this.subscriptions.size
        };

        let totalResponseTime = 0;
        let responseTimeCount = 0;

        this.healthStatus.forEach((status) => {
            if (status.status === 'healthy' || status.status === 'degraded') {
                stats.healthyEndpoints++;
                if (status.responseTime) {
                    totalResponseTime += status.responseTime;
                    responseTimeCount++;
                }
            } else {
                stats.unhealthyEndpoints++;
            }
        });

        if (responseTimeCount > 0) {
            stats.averageResponseTime = Math.round(totalResponseTime / responseTimeCount);
        }

        return stats;
    }

    /**
     * Batch query execution
     */
    async batchQuery(queries, options = {}) {
        const batchSize = options.batchSize || this.config.batchSize;
        const results = [];

        for (let i = 0; i < queries.length; i += batchSize) {
            const batch = queries.slice(i, i + batchSize);
            const batchPromises = batch.map(({ query, variables }) =>
                this.query(query, variables, options)
            );

            const batchResults = await Promise.allSettled(batchPromises);
            results.push(...batchResults);
        }

        return results;
    }
}

// Singleton instance
export const subgraphClient = new MultiSubgraphClient();
