/**
 * Multi-Provider RPC Client for MEMER Ecosystem
 * Provides automatic failover across multiple RPC providers with health monitoring
 */

export class MultiProviderRPC {
    constructor() {
        this.providers = [
            {
                name: 'Alchemy',
                url: process.env.NEXT_PUBLIC_ALCHEMY_BASE_MAINNET_URL || process.env.NEXT_PUBLIC_ANVIL_RPC_URL,
                priority: 1,
                rateLimitReset: null,
                isLocal: false
            },
            {
                name: 'Infura',
                url: process.env.NEXT_PUBLIC_INFURA_BASE_MAINNET_URL,
                priority: 2,
                rateLimitReset: null,
                isLocal: false
            },
            {
                name: 'Ankr',
                url: process.env.NEXT_PUBLIC_ANKR_BASE_MAINNET_URL,
                priority: 4,
                rateLimitReset: null,
                isLocal: false
            },
            {
                name: 'Anvil-Local',
                url: process.env.NEXT_PUBLIC_ANVIL_RPC_URL || 'http://localhost:8545',
                priority: 0, // Highest priority for local development
                rateLimitReset: null,
                isLocal: true
            }
        ].filter(provider => provider.url); // Only include providers with URLs

        this.currentProvider = 0;
        this.healthStatus = new Map();
        this.requestCounts = new Map();
        this.isLocalDevelopment = process.env.NEXT_PUBLIC_CHAIN_ID === '31337';

        // Initialize health monitoring
        this.startHealthMonitoring();

        console.log(`🔗 MultiProviderRPC initialized with ${this.providers.length} providers`);
        console.log(`🏠 Local development mode: ${this.isLocalDevelopment}`);
    }

    async makeRequest(method, params, options = {}) {
        const maxRetries = options.maxRetries || this.providers.length;
        let lastError;

        // In local development, prioritize Anvil
        if (this.isLocalDevelopment) {
            const anvilProvider = this.providers.find(p => p.isLocal);
            if (anvilProvider) {
                try {
                    const response = await this.callProvider(anvilProvider, method, params);
                    this.recordSuccess(anvilProvider, 0);
                    return response;
                } catch (error) {
                    console.warn(`⚠️ Anvil provider failed: ${error.message}`);
                    this.recordFailure(anvilProvider, error);
                }
            }
        }

        for (let attempt = 0; attempt < maxRetries; attempt++) {
            const provider = this.getCurrentProvider();

            try {
                const startTime = Date.now();
                const response = await this.callProvider(provider, method, params);

                // Track successful request
                this.recordSuccess(provider, Date.now() - startTime);
                return response;

            } catch (error) {
                lastError = error;
                this.recordFailure(provider, error);

                // Handle rate limiting
                if (error.code === 429) {
                    this.handleRateLimit(provider, error);
                }

                // Move to next provider
                this.rotateProvider();
            }
        }

        throw new Error(`All providers failed. Last error: ${lastError.message}`);
    }

    async callProvider(provider, method, params) {
        if (!provider.url) {
            throw new Error(`Provider ${provider.name} has no URL configured`);
        }

        const response = await fetch(provider.url, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                jsonrpc: '2.0',
                id: Date.now(),
                method,
                params
            })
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

    getCurrentProvider() {
        return this.providers[this.currentProvider];
    }

    rotateProvider() {
        this.currentProvider = (this.currentProvider + 1) % this.providers.length;
    }

    recordSuccess(provider, responseTime) {
        this.healthStatus.set(provider.name, {
            status: 'healthy',
            lastSuccess: Date.now(),
            responseTime,
            consecutiveFailures: 0
        });
    }

    recordFailure(provider, error) {
        const current = this.healthStatus.get(provider.name) || { consecutiveFailures: 0 };
        this.healthStatus.set(provider.name, {
            ...current,
            status: 'unhealthy',
            lastFailure: Date.now(),
            lastError: error.message,
            consecutiveFailures: current.consecutiveFailures + 1
        });
    }

    handleRateLimit(provider, error) {
        // Extract rate limit reset time from error or headers
        const resetTime = this.extractRateLimitReset(error);
        provider.rateLimitReset = resetTime;
        console.warn(`⏰ Rate limit hit for ${provider.name}, reset at: ${resetTime}`);
    }

    extractRateLimitReset(error) {
        // Default to 1 minute from now if no specific reset time
        return Date.now() + 60000;
    }

    startHealthMonitoring() {
        // Periodic health checks every 30 seconds
        setInterval(() => {
            this.performHealthChecks();
        }, 30000);
    }

    async performHealthChecks() {
        const healthPromises = this.providers.map(async (provider) => {
            try {
                const startTime = Date.now();
                await this.callProvider(provider, 'eth_blockNumber', []);
                this.recordSuccess(provider, Date.now() - startTime);
            } catch (error) {
                this.recordFailure(provider, error);
            }
        });

        await Promise.allSettled(healthPromises);
    }

    getHealthStatus() {
        return Object.fromEntries(this.healthStatus);
    }

    // Convenience methods for common operations
    async getBalance(address) {
        return this.makeRequest('eth_getBalance', [address, 'latest']);
    }

    async getBlockNumber() {
        return this.makeRequest('eth_blockNumber', []);
    }

    async call(transaction) {
        return this.makeRequest('eth_call', [transaction, 'latest']);
    }

    async sendTransaction(transaction) {
        // Use MEV-protected RPC for transactions if available
        const mevProvider = {
            name: 'MEVBlocker',
            url: process.env.NEXT_PUBLIC_BASE_MEVBLOCKER_RPC_URL
        };

        if (mevProvider.url && !this.isLocalDevelopment) {
            try {
                console.log('🛡️ Using MEV protection for transaction');
                return await this.callProvider(mevProvider, 'eth_sendTransaction', [transaction]);
            } catch (error) {
                console.warn('⚠️ MEV protection failed, falling back to regular providers');
            }
        }

        return this.makeRequest('eth_sendTransaction', [transaction]);
    }

    async estimateGas(transaction) {
        return this.makeRequest('eth_estimateGas', [transaction]);
    }

    async getTransactionReceipt(hash) {
        return this.makeRequest('eth_getTransactionReceipt', [hash]);
    }

    async getTransactionCount(address) {
        return this.makeRequest('eth_getTransactionCount', [address, 'latest']);
    }

    // Get provider statistics
    getProviderStats() {
        const stats = {
            totalProviders: this.providers.length,
            currentProvider: this.providers[this.currentProvider].name,
            healthyProviders: 0,
            unhealthyProviders: 0,
            averageResponseTime: 0
        };

        let totalResponseTime = 0;
        let responseTimeCount = 0;

        this.healthStatus.forEach((status) => {
            if (status.status === 'healthy') {
                stats.healthyProviders++;
                if (status.responseTime) {
                    totalResponseTime += status.responseTime;
                    responseTimeCount++;
                }
            } else {
                stats.unhealthyProviders++;
            }
        });

        if (responseTimeCount > 0) {
            stats.averageResponseTime = Math.round(totalResponseTime / responseTimeCount);
        }

        return stats;
    }
}

// Singleton instance
export const rpcProvider = new MultiProviderRPC();
