/**
 * RPC Provider Configuration Factory for Scaffold UI (Next.js)
 * Single source of truth for RPC provider configurations
 * Reads from NEXT_ prefixed environment variables to eliminate hardcoded provider lists
 */

/**
 * Get provider type from environment variable name
 * Uses new naming convention: NODE, DEV, MEV
 */
function getProviderTypeFromName(envVarName) {
    if (envVarName.includes('_NODE_')) return 'node';
    if (envVarName.includes('_DEV_')) return 'dev';
    if (envVarName.includes('_MEV_')) return 'mev';
    return 'unknown';
}

/**
 * Get provider name from environment variable name using pure parsing
 * No hardcoded mappings - extracts from standardized naming structure
 */
function getProviderNameFromEnvVar(envVarName) {
    const parts = envVarName.split('_');

    if (envVarName.includes('_MEV_')) {
        // NEXT_BASE_MEV_[NAME]_RPC_URL -> NAME
        const mevIndex = parts.indexOf('MEV');
        return parts[mevIndex + 1] || 'Unknown-MEV';
    }

    if (envVarName.includes('_NODE_')) {
        // NEXT_[NAME]_BASE_NODE_MAINNET_URL -> NAME
        if (parts[0] === 'NEXT' && parts.length > 1) {
            return parts[1] || 'Unknown-Node';
        }
        return parts[0] || 'Unknown-Node';
    }

    if (envVarName.includes('_DEV_')) {
        // NEXT_PUBLIC_DEV_RPC_URL -> Dynamic name based on URL
        const isRunningInBrowser = isBrowserEnvironment();
        let devUrl;

        if (isRunningInBrowser) {
            devUrl = process.env.NEXT_PUBLIC_ANVIL_RPC_URL;
        } else {
            devUrl = process.env.NEXT_PUBLIC_ANVIL_RPC_URL;
        }

        if (devUrl && devUrl.includes('ngrok')) {
            return 'Anvil-Ngrok';
        }
        return 'Anvil-Local';
    }

    // Fallback: try to find provider name in parts
    const excludeWords = ['NEXT', 'BASE', 'NODE', 'DEV', 'MEV', 'RPC', 'URL', 'MAINNET'];
    const providerName = parts.find(part => !excludeWords.includes(part));
    return providerName || 'Unknown';
}

/**
 * Detect if we're running in browser or Node.js environment
 * More robust detection for Next.js/Vercel environments
 */
function isBrowserEnvironment() {
    // Check for browser-specific globals
    const hasBrowserGlobals = typeof window !== 'undefined' && typeof document !== 'undefined';

    // Check if we're NOT in Node.js (no require, no __dirname, etc.)
    const notNodeJs = typeof require === 'undefined' && typeof __dirname === 'undefined';

    const isBrowser = hasBrowserGlobals || notNodeJs;

    console.log('🔍 Scaffold Environment Detection:', {
        hasBrowserGlobals,
        notNodeJs,
        isBrowser,
        hasProcess: typeof process !== 'undefined',
        hasWindow: typeof window !== 'undefined'
    });

    return isBrowser;
}

/**
 * Get environment variable with browser/Node.js compatibility for Next.js
 */
function getEnvVar(name) {
    const isRunningInBrowser = isBrowserEnvironment();

    if (isRunningInBrowser) {
        // In browser, only NEXT_PUBLIC_ prefixed variables are available
        if (name.startsWith('NEXT_PUBLIC_')) {
            const value = process.env[name];
            console.log(`🔍 Browser env var ${name}:`, value);
            return value ? value.trim() : value;
        } else {
            // For NEXT_ variables (not NEXT_PUBLIC_), they're not available in browser
            console.log(`🔍 Browser env var ${name}: not available (not NEXT_PUBLIC_)`);
            return undefined;
        }
    } else {
        // In Node.js (API routes), all environment variables are available
        const value = process.env[name];
        console.log(`🔍 Node env var ${name}:`, value);
        return value ? value.trim() : value;
    }
}

/**
 * Create provider configuration from environment variables
 * Uses dynamic type detection from variable names (NODE/DEV/MEV)
 */
function createProviderConfig() {
    const isRunningInBrowser = isBrowserEnvironment();

    // Enhanced environment variable debugging
    const envDebug = {
        context: isRunningInBrowser ? 'browser' : 'node',
        CHAIN_ID: getEnvVar('NEXT_PUBLIC_CHAIN_ID'),
        FORK_ENABLED: getEnvVar('NEXT_PUBLIC_FORK_ENABLED'),
        ENVIRONMENT: getEnvVar('NEXT_PUBLIC_ENVIRONMENT'),
        ANVIL_RPC_URL: getEnvVar('NEXT_PUBLIC_ANVIL_RPC_URL'),
        NODE_ENV: process.env.NODE_ENV || 'unknown',
        VERCEL: process.env.VERCEL || 'undefined',
        VERCEL_ENV: process.env.VERCEL_ENV || 'undefined'
    };

    console.log('🏭 Scaffold RPCProviderFactory: Environment Debug', envDebug);

    // Use environment-aware variable access
    const chainId = String(getEnvVar('NEXT_PUBLIC_CHAIN_ID') || '8453');
    const forkEnabled = getEnvVar('NEXT_PUBLIC_FORK_ENABLED') === 'true';
    const isLocalChain = chainId === '31337' || forkEnabled;
    const environment = getEnvVar('NEXT_PUBLIC_ENVIRONMENT') || 'production';

    console.log('🏭 Scaffold RPCProviderFactory: Creating provider configuration', {
        chainId,
        isLocalChain,
        forkEnabled,
        environment,
        context: isRunningInBrowser ? 'browser' : 'node',
        isVercel: isRunningInBrowser ? false : !!process.env.VERCEL,
        vercelEnv: isRunningInBrowser ? 'browser' : process.env.VERCEL_ENV
    });

    if (isLocalChain) {
        // Local development: Use DEV provider with fallback logic
        const devUrl = getEnvVar('NEXT_PUBLIC_ANVIL_RPC_URL') || 'http://localhost:8545';
        const envType = forkEnabled ? 'fork' : 'local';

        return [{
            name: devUrl.includes('ngrok') ? 'Anvil-Ngrok' : 'Anvil-Local',
            url: devUrl,
            priority: 0,
            type: 'dev',
            requiresAuth: false,
            environment: envType,
            timeout: 10000
        }];
    }

    // Production: Dynamically build provider list from environment variables
    const providers = [];
    let priority = 1;

    // Get all environment variables (Node.js only - browser can't access NEXT_ vars)
    if (!isRunningInBrowser) {
        // Scan all environment variables for RPC URLs with NEXT_ prefix
        for (const [key, value] of Object.entries(process.env)) {
            if (key.startsWith('NEXT_') && key.includes('_RPC_URL') && value) {
                const providerType = getProviderTypeFromName(key);

                if (providerType === 'unknown') {
                    console.warn(`⚠️ Unknown provider type for ${key}, skipping`);
                    continue;
                }

                const providerName = getProviderNameFromEnvVar(key);
                const isNodeProvider = providerType === 'node';
                const isMevProvider = providerType === 'mev';

                // For Scaffold UI, use proxy endpoints (not direct URLs)
                const proxyUrl = getProxyUrlForProvider(providerName.toLowerCase(), providerType);

                providers.push({
                    name: providerName,
                    url: proxyUrl,
                    priority: priority++,
                    type: providerType,
                    requiresAuth: isNodeProvider,
                    environment: 'production',
                    timeout: isMevProvider ? 6000 : 5000,
                    mevProtection: isMevProvider
                });
            }
        }
    } else {
        // Browser mode: Use universal dynamic proxy (no hardcoded providers)
        console.log('🏭 Browser mode: Using universal dynamic proxy');
        providers.push({
            name: 'Universal-Proxy',
            url: '/api/rpc/proxy',
            priority: 1,
            type: 'node',
            requiresAuth: false, // Proxy handles auth internally
            environment: 'production',
            timeout: 10000
        });
    }

    // Sort by priority and return
    const sortedProviders = providers.sort((a, b) => a.priority - b.priority);

    console.log('🏭 Scaffold RPCProviderFactory: Created configuration', {
        totalProviders: sortedProviders.length,
        nodeProviders: sortedProviders.filter(p => p.type === 'node').length,
        devProviders: sortedProviders.filter(p => p.type === 'dev').length,
        mevProviders: sortedProviders.filter(p => p.type === 'mev').length
    });

    return sortedProviders;
}

/**
 * Get proxy URL for a provider based on name and type
 * Uses universal dynamic proxy instead of hardcoded provider endpoints
 */
function getProxyUrlForProvider(providerName, providerType) {
    if (providerType === 'mev') {
        // MEV providers still use dedicated endpoint for specialized transaction handling
        return '/api/rpc/mev';
    }

    // ALL NODE providers now use the universal dynamic proxy
    // The proxy will handle provider selection dynamically based on environment variables
    return '/api/rpc/proxy';
}

/**
 * Create provider configuration for health monitoring
 * Uses same dynamic parsing as main config but includes all providers for monitoring
 */
function createHealthMonitoringConfig() {
    // Use environment-aware variable access (same as main config)
    const chainId = String(getEnvVar('NEXT_PUBLIC_CHAIN_ID') || '8453');
    const forkEnabled = getEnvVar('NEXT_PUBLIC_FORK_ENABLED') === 'true';
    const isLocalChain = chainId === '31337' || forkEnabled;

    if (isLocalChain) {
        // In local/fork development, monitor ALL providers for code fidelity
        // This includes the Anvil provider (for transactions) + all production providers (for monitoring)
        const productionProviders = createProductionProvidersForMonitoring();

        const devUrl = getEnvVar('NEXT_PUBLIC_ANVIL_RPC_URL') || 'http://localhost:8545';
        const anvilProvider = {
            name: devUrl.includes('ngrok') ? 'Anvil-Ngrok' : 'Anvil-Local',
            url: devUrl,
            priority: 0,
            type: 'dev',
            requiresAuth: false,
            environment: forkEnabled ? 'fork' : 'local',
            timeout: 10000
        };

        console.log('🏭 Health Monitoring: Local/Fork mode - monitoring Anvil + all production providers');
        return [anvilProvider, ...productionProviders];
    }

    // Production: use regular provider configuration
    return createProviderConfig();
}

/**
 * Create production provider configuration for monitoring purposes using dynamic parsing
 * Used when in local development but need to monitor production providers
 */
function createProductionProvidersForMonitoring() {
    const providers = [];
    let priority = 1;
    const isRunningInBrowser = isBrowserEnvironment();

    if (!isRunningInBrowser) {
        // Scan all environment variables for RPC URLs (same as main config)
        for (const [key, value] of Object.entries(process.env)) {
            if (key.startsWith('NEXT_') && key.includes('_RPC_URL') && value) {
                const providerType = getProviderTypeFromName(key);

                if (providerType === 'unknown' || providerType === 'dev') {
                    continue; // Skip unknown and dev providers for production monitoring
                }

                const providerName = getProviderNameFromEnvVar(key);
                const isNodeProvider = providerType === 'node';
                const isMevProvider = providerType === 'mev';

                const proxyUrl = getProxyUrlForProvider(providerName.toLowerCase(), providerType);

                providers.push({
                    name: providerName,
                    url: proxyUrl,
                    priority: priority++,
                    type: providerType,
                    requiresAuth: isNodeProvider,
                    environment: 'production',
                    timeout: isMevProvider ? 6000 : 5000,
                    mevProtection: isMevProvider
                });
            }
        }
    } else {
        // Browser mode: Use hardcoded proxy endpoints for monitoring
        providers.push(
            {
                name: 'Alchemy',
                url: '/api/rpc/alchemy',
                priority: 1,
                type: 'node',
                requiresAuth: true,
                environment: 'production',
                timeout: 5000
            },
            {
                name: 'Infura',
                url: '/api/rpc/infura',
                priority: 2,
                type: 'node',
                requiresAuth: true,
                environment: 'production',
                timeout: 5000
            },
            {
                name: 'Ankr',
                url: '/api/rpc/ankr',
                priority: 3,
                type: 'node',
                requiresAuth: true,
                environment: 'production',
                timeout: 5000
            },
            {
                name: 'Base-Official',
                url: '/api/rpc/base',
                priority: 4,
                type: 'fallback',
                requiresAuth: false,
                environment: 'production',
                timeout: 10000,
                fallback: true
            }
        );
    }

    console.log('🏭 Production Monitoring: Created', {
        totalProviders: providers.length,
        nodeProviders: providers.filter(p => p.type === 'node').length,
        mevProviders: providers.filter(p => p.type === 'mev').length
    });

    return providers.sort((a, b) => a.priority - b.priority);
}

/**
 * Get providers by type
 */
function getProvidersByType(type) {
    return createProviderConfig().filter(provider => provider.type === type);
}

/**
 * Get MEV protection providers only
 */
function getMEVProviders() {
    return getProvidersByType('mev');
}

/**
 * Get node RPC providers only (formerly "standard")
 */
function getNodeProviders() {
    return getProvidersByType('node');
}

/**
 * Get development providers only
 */
function getDevProviders() {
    return getProvidersByType('dev');
}

/**
 * @deprecated Use getNodeProviders() instead
 * Get standard RPC providers only (legacy compatibility)
 */
function getStandardProviders() {
    return getNodeProviders();
}

/**
 * Validate provider configuration
 */
function validateProviderConfig(providers) {
    if (providers.length === 0) {
        console.error('🚨 Scaffold RPCProviderFactory: No providers configured');
        return false;
    }

    const hasValidUrls = providers.every(provider => provider.url && provider.url.length > 0);
    if (!hasValidUrls) {
        console.error('🚨 Scaffold RPCProviderFactory: Some providers have invalid URLs');
        return false;
    }

    const priorities = providers.map(p => p.priority);
    const uniquePriorities = new Set(priorities);
    if (priorities.length !== uniquePriorities.size) {
        console.warn('⚠️ Scaffold RPCProviderFactory: Duplicate priorities detected');
    }

    console.log('✅ Scaffold RPCProviderFactory: Provider configuration validated');
    return true;
}

module.exports = {
    createProviderConfig,
    createHealthMonitoringConfig,
    getProvidersByType,
    getMEVProviders,
    getNodeProviders,
    getStandardProviders,
    validateProviderConfig
};
