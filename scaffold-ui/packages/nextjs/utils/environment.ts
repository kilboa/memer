export type Environment = 'local' | 'staging' | 'production';

export interface EnvironmentConfig {
    environment: Environment;
    chainId: number;
    rpcUrl: string;
    subgraphUrl: string;
    deploymentArtifactsPath: string;
    subgraphEndpointsPath: string;
    disableSubgraphs: boolean;
    enableAdvancedFeatures: boolean;
    enableDebugMode: boolean;
    enableMockData: boolean;
}

export const getEnvironmentConfig = (): EnvironmentConfig => {
    const env = (process.env.NEXT_PUBLIC_ENVIRONMENT as Environment) || 'local';

    const baseConfig = {
        environment: env,
        chainId: Number(process.env.NEXT_PUBLIC_CHAIN_ID) || 31337,
        rpcUrl: process.env.NEXT_PUBLIC_RPC_URL || 'http://localhost:8545',
        subgraphUrl: process.env.NEXT_PUBLIC_GRAPH_NODE_URL || 'http://localhost:8000',
        deploymentArtifactsPath: process.env.NEXT_PUBLIC_DEPLOYMENT_ARTIFACTS_PATH || '/deployments/local/deployment-details-31337.json',
        subgraphEndpointsPath: process.env.NEXT_PUBLIC_SUBGRAPH_ENDPOINTS_PATH || '/deployments/local/subgraph-endpoints.json',
        disableSubgraphs: process.env.NEXT_PUBLIC_DISABLE_SUBGRAPHS === 'true',
        enableAdvancedFeatures: process.env.NEXT_PUBLIC_ENABLE_ADVANCED_FEATURES === 'true',
        enableDebugMode: process.env.NEXT_PUBLIC_ENABLE_DEBUG_MODE === 'true',
        enableMockData: process.env.NEXT_PUBLIC_ENABLE_MOCK_DATA === 'true',
    };

    // Environment-specific validations
    if (env === 'production' && baseConfig.chainId !== 8453) {
        console.warn('Production environment should use Base mainnet (8453)');
    }

    if (env === 'production' && baseConfig.enableDebugMode) {
        console.warn('Debug mode should be disabled in production');
    }

    return baseConfig;
};

export const isLocalEnvironment = () => getEnvironmentConfig().environment === 'local';
export const isStagingEnvironment = () => getEnvironmentConfig().environment === 'staging';
export const isProductionEnvironment = () => getEnvironmentConfig().environment === 'production';

// Environment-specific feature flags
export const getFeatureFlags = () => {
    const config = getEnvironmentConfig();

    return {
        showAdvancedFeatures: config.enableAdvancedFeatures,
        showDebugInfo: config.enableDebugMode,
        useMockData: config.enableMockData,
        enableSubgraphs: !config.disableSubgraphs,
        showTestnetWarning: config.environment !== 'production',
    };
};
