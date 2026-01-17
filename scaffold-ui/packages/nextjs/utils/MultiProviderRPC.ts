/**
 * Universal Multi-Provider RPC Client for MEMER Ecosystem (Next.js)
 * Provides automatic failover across multiple RPC providers with health monitoring
 * Environment-driven configuration supports local, Anvil+Vercel, and mainnet deployments
 * Uses dynamic provider discovery via RPCProviderFactory
 */

import { createProviderConfig, createHealthMonitoringConfig, validateProviderConfig } from './RPCProviderFactory';

interface ProviderConfig {
    name: string;
    url: string | null;
    priority: number;
    rateLimitReset: number | null;
    isLocal: boolean;
    type?: string; // Add type field to track provider types (dev, node, mev)
}

interface ProviderStatus {
    status: 'healthy' | 'unhealthy' | 'unknown';
    lastSuccess?: number;
    lastFailure?: number;
    responseTime?: number;
    consecutiveFailures: number;
    lastError?: string;
}

interface ProviderStats {
    totalProviders: number;
    currentProvider: string;
    healthyProviders: number;
    unhealthyProviders: number;
    averageResponseTime: number;
}

export class MultiProviderRPC {
    private providers: ProviderConfig[];
    private currentProvider: number;
    private healthStatus: Map<string, ProviderStatus>;
    private requestCounts: Map<string, number>;
    private isLocalDevelopment: boolean;
    private lastUsedProvider: string;

    constructor() {
        // Universal provider configuration - environment-driven
        this.providers = this.getUniversalProviderConfig();
        this.currentProvider = 0;
        this.healthStatus = new Map();
        this.requestCounts = new Map();
        this.isLocalDevelopment = process.env.NEXT_PUBLIC_CHAIN_ID === '31337';

        // Initialize lastUsedProvider based on environment
        if (this.isLocalDevelopment) {
            const anvilProvider = this.providers.find(p => p.isLocal);
            this.lastUsedProvider = anvilProvider ? anvilProvider.name : 'None';
        } else {
            this.lastUsedProvider = 'None';
        }

        // Initialize health monitoring
        this.startHealthMonitoring();

        console.log(`🔗 MultiProviderRPC initialized with ${this.providers.length} providers`);
        console.log(`🏠 Local development mode: ${this.isLocalDevelopment}`);
        console.log(`🎯 Initial provider: ${this.lastUsedProvider}`);
    }

    /**
     * Universal provider configuration based on environment
     * Uses RPCProviderFactory for dynamic provider discovery
     */
    private getUniversalProviderConfig(): ProviderConfig[] {
        // Use centralized provider factory instead of hardcoded lists
        const factoryProviders = createProviderConfig();

        // Validate configuration
        if (!validateProviderConfig(factoryProviders)) {
            throw new Error('Invalid provider configuration from factory');
        }

        // Convert factory config to internal format
        const providers = factoryProviders.map(provider => ({
            name: provider.name,
            url: provider.url,
            priority: provider.priority,
            rateLimitReset: null,
            isLocal: provider.type === 'dev',
            type: provider.type // Include type for dynamic MEV provider selection
        }));

        console.log(`🏭 MultiProviderRPC initialized with ${providers.length} providers from factory`);
        return providers;
    }


    async makeRequest(method: string, params: any[] = [], options: any = {}): Promise<any> {
        // LOCAL DEVELOPMENT MODE: Handle chain ID 31337
        if (this.isLocalDevelopment) {
            const anvilProvider = this.providers.find(p => p.isLocal);

            // If explicit local provider found, use it
            if (anvilProvider) {
                console.log(`🔗 Using local ${anvilProvider.name} provider: ${anvilProvider.url}`);
                try {
                    const startTime = Date.now();
                    const response = await this.callProvider(anvilProvider, method, params);
                    this.recordSuccess(anvilProvider, Date.now() - startTime);
                    return response;
                } catch (error) {
                    // fall back to catch-all loop if local fails
                }
            }

            // If no local provider or it failed, fall back to any available provider
            // This is critical for forked environments using ngrok where the 
            // "local" provider might not be correctly tagged but works.
        }

        // Use multi-provider failover loop
        const maxRetries = options.maxRetries || this.providers.filter(p => !p.isLocal).length;
        let lastError: Error;

        for (let attempt = 0; attempt < maxRetries; attempt++) {
            const provider = this.getCurrentProvider();

            try {
                const startTime = Date.now();
                const response = await this.callProvider(provider, method, params);

                // Track successful request
                this.recordSuccess(provider, Date.now() - startTime);
                return response;

            } catch (error) {
                lastError = error instanceof Error ? error : new Error('Unknown error');
                this.recordFailure(provider, lastError);

                // Handle rate limiting
                if (lastError.message.includes('429') || lastError.message.includes('rate limit')) {
                    this.handleRateLimit(provider, lastError);
                }

                // Move to next provider
                this.rotateProvider();
            }
        }

        throw new Error(`All providers failed. Last error: ${lastError!.message}`);
    }

    private async callProvider(provider: ProviderConfig, method: string, params: any[]): Promise<any> {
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
            }),
            signal: AbortSignal.timeout(10000) // 10 second timeout
        });

        if (!response.ok) {
            throw new Error(`HTTP ${response.status}: ${response.statusText}`);
        }

        const data = await response.json();

        if (data.error) {
            const error = new Error(data.error.message);
            (error as any).code = data.error.code;
            throw error;
        }

        return data.result;
    }

    private getCurrentProvider(): ProviderConfig {
        // In production mode, skip local providers
        if (!this.isLocalDevelopment) {
            const nonLocalProviders = this.providers.filter(p => !p.isLocal);
            return nonLocalProviders[this.currentProvider % nonLocalProviders.length];
        }
        return this.providers[this.currentProvider];
    }

    private rotateProvider(): void {
        if (!this.isLocalDevelopment) {
            const nonLocalProviders = this.providers.filter(p => !p.isLocal);
            this.currentProvider = (this.currentProvider + 1) % nonLocalProviders.length;
        } else {
            this.currentProvider = (this.currentProvider + 1) % this.providers.length;
        }
    }

    private recordSuccess(provider: ProviderConfig, responseTime: number): void {
        this.lastUsedProvider = provider.name; // Track which provider was actually used
        this.healthStatus.set(provider.name, {
            status: 'healthy',
            lastSuccess: Date.now(),
            responseTime,
            consecutiveFailures: 0
        });
    }

    private recordFailure(provider: ProviderConfig, error: Error): void {
        const current = this.healthStatus.get(provider.name) || { consecutiveFailures: 0 };
        this.healthStatus.set(provider.name, {
            ...current,
            status: 'unhealthy',
            lastFailure: Date.now(),
            lastError: error.message,
            consecutiveFailures: current.consecutiveFailures + 1
        });
    }

    private handleRateLimit(provider: ProviderConfig, error: Error): void {
        // Default to 1 minute from now if no specific reset time
        provider.rateLimitReset = Date.now() + 60000;
        console.warn(`⏰ Rate limit hit for ${provider.name}, reset at: ${new Date(provider.rateLimitReset)}`);
    }

    private startHealthMonitoring(): void {
        // Only start health monitoring on client side
        if (typeof window !== 'undefined') {
            // Periodic health checks every 30 seconds
            setInterval(() => {
                this.performHealthChecks();
            }, 30000);
        }
    }

    private async performHealthChecks(): Promise<void> {
        const healthPromises = this.providers.map(async (provider) => {
            try {
                const startTime = Date.now();
                await this.callProvider(provider, 'eth_blockNumber', []);
                // Record health success without updating lastUsedProvider
                this.recordHealthSuccess(provider, Date.now() - startTime);
            } catch (error) {
                this.recordFailure(provider, error instanceof Error ? error : new Error('Unknown error'));
            }
        });

        await Promise.allSettled(healthPromises);
    }

    private recordHealthSuccess(provider: ProviderConfig, responseTime: number): void {
        // Same as recordSuccess but doesn't update lastUsedProvider (for health checks only)
        this.healthStatus.set(provider.name, {
            status: 'healthy',
            lastSuccess: Date.now(),
            responseTime,
            consecutiveFailures: 0
        });
    }

    // Public methods for the hook to use
    getHealthStatus(): Record<string, ProviderStatus> {
        const result: Record<string, ProviderStatus> = {};
        this.healthStatus.forEach((status, name) => {
            result[name] = status;
        });
        return result;
    }

    getProviderStats(): ProviderStats {
        const totalProviders = this.providers.length;
        let healthyProviders = 0;
        let unhealthyProviders = 0;
        let totalResponseTime = 0;
        let responseTimeCount = 0;

        this.healthStatus.forEach((status) => {
            if (status.status === 'healthy') {
                healthyProviders++;
                if (status.responseTime) {
                    totalResponseTime += status.responseTime;
                    responseTimeCount++;
                }
            } else {
                unhealthyProviders++;
            }
        });

        const averageResponseTime = responseTimeCount > 0
            ? Math.round(totalResponseTime / responseTimeCount)
            : 0;

        return {
            totalProviders,
            currentProvider: this.lastUsedProvider || 'None',
            healthyProviders,
            unhealthyProviders,
            averageResponseTime
        };
    }

    // Convenience methods for common operations
    async getBalance(address: string): Promise<string> {
        return this.makeRequest('eth_getBalance', [address, 'latest']);
    }

    async getBlockNumber(): Promise<string> {
        return this.makeRequest('eth_blockNumber', []);
    }

    async call(transaction: any): Promise<string> {
        return this.makeRequest('eth_call', [transaction, 'latest']);
    }

    async getCode(address: string): Promise<string> {
        return this.makeRequest('eth_getCode', [address, 'latest']);
    }

    async sendTransaction(transaction: any): Promise<string> {
        // For token holder UI, we want to use MEV protection in production
        // Check if MEV blocker URLs are available via proxy
        if (!this.isLocalDevelopment) {
            try {
                console.log('🛡️ Using MEV protection for transaction');
                const mevResponse = await fetch('/api/rpc/mev', {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify({
                        jsonrpc: '2.0',
                        id: Date.now(),
                        method: 'eth_sendTransaction',
                        params: [transaction]
                    })
                });

                if (mevResponse.ok) {
                    const data = await mevResponse.json();
                    if (!data.error) {
                        return data.result;
                    }
                }
                console.warn('⚠️ MEV protection failed, falling back to regular providers');
            } catch (error) {
                console.warn('⚠️ MEV protection unavailable, using regular providers');
            }
        }

        return this.makeRequest('eth_sendTransaction', [transaction]);
    }

    async estimateGas(transaction: any): Promise<string> {
        return this.makeRequest('eth_estimateGas', [transaction]);
    }

    async getTransactionReceipt(hash: string): Promise<any> {
        return this.makeRequest('eth_getTransactionReceipt', [hash]);
    }

    async getTransactionCount(address: string): Promise<string> {
        return this.makeRequest('eth_getTransactionCount', [address, 'latest']);
    }
}

// Singleton instance
export const multiProviderRPC = new MultiProviderRPC();

// Named export for compatibility with existing imports
export { multiProviderRPC as rpcProvider };
