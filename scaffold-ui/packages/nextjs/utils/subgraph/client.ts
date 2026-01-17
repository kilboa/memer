import { ApolloClient, InMemoryCache, HttpLink, from } from '@apollo/client';
import { onError } from '@apollo/client/link/error';
import { getEnvironmentConfig, getFeatureFlags } from '../environment';

interface SubgraphEndpoints {
    environment: string;
    chainId: number;
    baseUrl: string;
    subgraphs: {
        [key: string]: {
            name: string;
            url: string;
            enabled: boolean;
        };
    };
}

// Load subgraph endpoints configuration
const loadSubgraphEndpoints = async (): Promise<SubgraphEndpoints> => {
    const config = getEnvironmentConfig();

    try {
        const response = await fetch(config.subgraphEndpointsPath);
        if (!response.ok) {
            throw new Error(`HTTP ${response.status}: ${response.statusText}`);
        }
        return await response.json();
    } catch (error) {
        console.warn('Failed to load subgraph endpoints, using defaults:', error);

        // Fallback configuration
        return {
            environment: config.environment,
            chainId: config.chainId,
            baseUrl: config.subgraphUrl,
            subgraphs: {
                memercore: {
                    name: `memer-memercore-${config.chainId}`,
                    url: `${config.subgraphUrl}/subgraphs/name/memer-memercore-${config.chainId}`,
                    enabled: !config.disableSubgraphs
                },
                memerfeatures: {
                    name: `memer-memerfeatures-${config.chainId}`,
                    url: `${config.subgraphUrl}/subgraphs/name/memer-memerfeatures-${config.chainId}`,
                    enabled: !config.disableSubgraphs
                },
                memercontroller: {
                    name: `memer-memercontroller-${config.chainId}`,
                    url: `${config.subgraphUrl}/subgraphs/name/memer-memercontroller-${config.chainId}`,
                    enabled: !config.disableSubgraphs
                },
                multisigtimelockcontroller: {
                    name: `memer-multisigtimelockcontroller-${config.chainId}`,
                    url: `${config.subgraphUrl}/subgraphs/name/memer-multisigtimelockcontroller-${config.chainId}`,
                    enabled: !config.disableSubgraphs
                }
            }
        };
    }
};

// Error handling link with environment-specific behavior
const createErrorLink = () => onError(({ graphQLErrors, networkError, operation, forward }) => {
    const config = getEnvironmentConfig();

    if (graphQLErrors) {
        graphQLErrors.forEach(({ message, locations, path }) => {
            console.error(
                `GraphQL error: Message: ${message}, Location: ${locations}, Path: ${path}`
            );
        });
    }

    if (networkError) {
        console.error(`Network error: ${networkError}`);

        // In local environment, gracefully degrade to contract calls
        if (config.environment === 'local') {
            console.warn('Subgraph unavailable in local environment, falling back to direct contract calls');
        }

        // In staging/production, log for monitoring
        if (config.environment !== 'local') {
            console.error(`Subgraph network error in ${config.environment}:`, networkError);
        }
    }
});

// Create environment-aware subgraph client
export const createEnvironmentAwareSubgraphClient = async (subgraphName: string) => {
    const config = getEnvironmentConfig();
    const featureFlags = getFeatureFlags();

    // Return null if subgraphs are disabled
    if (!featureFlags.enableSubgraphs) {
        console.warn(`Subgraphs are disabled. Skipping client creation for ${subgraphName}`);
        return null;
    }

    try {
        const endpoints = await loadSubgraphEndpoints();
        const subgraphConfig = endpoints.subgraphs[subgraphName];

        if (!subgraphConfig || !subgraphConfig.enabled) {
            console.warn(`Subgraph ${subgraphName} is not enabled in ${config.environment} environment`);
            return null;
        }

        const httpLink = new HttpLink({
            uri: subgraphConfig.url,
            fetch: async (uri, options) => {
                try {
                    const response = await fetch(uri, options);

                    // Log response status in debug mode
                    if (config.enableDebugMode) {
                        console.debug(`Subgraph ${subgraphName} response:`, response.status);
                    }

                    return response;
                } catch (error) {
                    console.error(`Fetch error for subgraph ${subgraphName}:`, error);
                    throw error;
                }
            }
        });

        return new ApolloClient({
            link: from([createErrorLink(), httpLink]),
            cache: new InMemoryCache({
                typePolicies: {
                    // Add type policies for better caching
                    WalletTierTracking: {
                        keyFields: ['id'],
                    },
                    USDTierConfig: {
                        keyFields: ['tier'],
                    },
                    PriceFeedUpdate: {
                        keyFields: ['id'],
                    },
                    Proposal: {
                        keyFields: ['id'],
                    },
                    CharityRegistration: {
                        keyFields: ['id'],
                    },
                    VestingSchedule: {
                        keyFields: ['id'],
                    },
                    MultiSigWallet: {
                        keyFields: ['id'],
                    },
                },
            }),
            defaultOptions: {
                watchQuery: {
                    errorPolicy: 'all',
                    fetchPolicy: config.environment === 'local' ? 'cache-first' : 'cache-and-network',
                },
                query: {
                    errorPolicy: 'all',
                    fetchPolicy: 'cache-first',
                },
            },
        });
    } catch (error) {
        console.error(`Failed to create subgraph client for ${subgraphName}:`, error);
        return null;
    }
};

// Export specific clients with environment awareness
export const getTimelockClient = () =>
    createEnvironmentAwareSubgraphClient('multisigtimelockcontroller');

export const getCoreClient = () =>
    createEnvironmentAwareSubgraphClient('memercore');

export const getFeaturesClient = () =>
    createEnvironmentAwareSubgraphClient('memerfeatures');

export const getControllerClient = () =>
    createEnvironmentAwareSubgraphClient('memercontroller');

// Helper function to check if subgraphs are available
export const areSubgraphsAvailable = (): boolean => {
    const featureFlags = getFeatureFlags();
    return featureFlags.enableSubgraphs;
};

// Environment status helper
export const getSubgraphStatus = async () => {
    const config = getEnvironmentConfig();
    const featureFlags = getFeatureFlags();

    if (!featureFlags.enableSubgraphs) {
        return {
            available: false,
            reason: 'Subgraphs disabled by configuration',
            environment: config.environment,
        };
    }

    try {
        const endpoints = await loadSubgraphEndpoints();
        const enabledSubgraphs = Object.entries(endpoints.subgraphs)
            .filter(([_, config]) => config.enabled)
            .map(([name, _]) => name);

        return {
            available: true,
            environment: config.environment,
            chainId: config.chainId,
            baseUrl: endpoints.baseUrl,
            enabledSubgraphs,
        };
    } catch (error) {
        return {
            available: false,
            reason: 'Failed to load subgraph configuration',
            error: error instanceof Error ? error.message : String(error),
            environment: config.environment,
        };
    }
};

// Health check function for subgraph endpoints
export const checkSubgraphHealth = async (subgraphName: string): Promise<{
    healthy: boolean;
    latency?: number;
    error?: string;
}> => {
    const config = getEnvironmentConfig();
    const featureFlags = getFeatureFlags();

    if (!featureFlags.enableSubgraphs) {
        return {
            healthy: false,
            error: 'Subgraphs disabled'
        };
    }

    try {
        const endpoints = await loadSubgraphEndpoints();
        const subgraphConfig = endpoints.subgraphs[subgraphName];

        if (!subgraphConfig || !subgraphConfig.enabled) {
            return {
                healthy: false,
                error: 'Subgraph not enabled'
            };
        }

        const startTime = Date.now();
        const response = await fetch(subgraphConfig.url, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                query: '{ _meta { block { number } } }'
            })
        });

        const latency = Date.now() - startTime;

        if (!response.ok) {
            return {
                healthy: false,
                error: `HTTP ${response.status}: ${response.statusText}`,
                latency
            };
        }

        const data = await response.json();

        if (data.errors) {
            return {
                healthy: false,
                error: data.errors[0]?.message || 'GraphQL error',
                latency
            };
        }

        return {
            healthy: true,
            latency
        };
    } catch (error) {
        return {
            healthy: false,
            error: error instanceof Error ? error.message : String(error)
        };
    }
};

// Batch health check for all subgraphs
export const checkAllSubgraphsHealth = async () => {
    const config = getEnvironmentConfig();
    const featureFlags = getFeatureFlags();

    if (!featureFlags.enableSubgraphs) {
        return {
            overall: false,
            reason: 'Subgraphs disabled',
            environment: config.environment,
            subgraphs: {}
        };
    }

    try {
        const endpoints = await loadSubgraphEndpoints();
        const subgraphNames = Object.keys(endpoints.subgraphs);

        const healthChecks = await Promise.all(
            subgraphNames.map(async (name) => ({
                name,
                health: await checkSubgraphHealth(name)
            }))
        );

        const subgraphResults: Record<string, { healthy: boolean; latency?: number; error?: string }> = {};
        let healthyCount = 0;

        healthChecks.forEach(({ name, health }) => {
            subgraphResults[name] = health;
            if (health.healthy) healthyCount++;
        });

        return {
            overall: healthyCount > 0,
            environment: config.environment,
            chainId: config.chainId,
            healthyCount,
            totalCount: subgraphNames.length,
            subgraphs: subgraphResults
        };
    } catch (error) {
        return {
            overall: false,
            reason: 'Failed to check subgraph health',
            error: error instanceof Error ? error.message : String(error),
            environment: config.environment,
            subgraphs: {}
        };
    }
};

// Utility to get client with fallback handling
export const getClientWithFallback = async (subgraphName: string) => {
    const client = await createEnvironmentAwareSubgraphClient(subgraphName);

    if (!client) {
        console.warn(`Subgraph client for ${subgraphName} not available, using fallback mechanisms`);
        return null;
    }

    return client;
};
