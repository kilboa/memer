const webpack = require('webpack');

/** @type {import('next').NextConfig} */
const nextConfig = {
    reactStrictMode: true,
    // Headers configuration for Universal Links (iOS deep linking)
    async headers() {
        return [
            {
                source: '/.well-known/apple-app-site-association',
                headers: [
                    {
                        key: 'Content-Type',
                        value: 'application/json',
                    },
                ],
            },
        ];
    },
    typescript: {
        // Enhanced TypeScript handling for Vercel deployment
        ignoreBuildErrors: process.env.NEXT_PUBLIC_IGNORE_BUILD_ERROR === 'true',
        // Ensure TypeScript types are properly resolved
        tsconfigPath: './tsconfig.json',
    },
    eslint: {
        // Enhanced ESLint handling for Vercel deployment
        ignoreDuringBuilds: process.env.NEXT_PUBLIC_IGNORE_BUILD_ERROR === 'true',
        dirs: ['pages', 'components', 'lib', 'utils', 'hooks'],
    },
    // Ensure we can deploy to Vercel
    output: 'standalone',
    // Exclude the blockexplorer directory from the build
    pageExtensions: ['tsx', 'ts', 'jsx', 'js'].filter(extension => {
        return !extension.includes('blockexplorer');
    }),
    // Disable image optimization to avoid issues with blockie images
    images: {
        unoptimized: true,
    },
    // Enhanced webpack configuration for Vercel
    webpack: (config, { dev, isServer }) => {
        config.resolve.fallback = {
            fs: false,
            net: false,
            tls: false,
            crypto: false,
            stream: false,
            http: false,
            https: false,
            os: false,
            url: false,
        };

        // Enhanced Node.js polyfills for browser compatibility
        if (!isServer) {
            config.resolve.fallback = {
                ...config.resolve.fallback,
                fs: false,
                module: false,
                path: false,
            };
        }

        // Fix: Ignore optional connectors and mobile peer deps (wagmi v3 + Reown AppKit)
        const optionalConnectors = [
            /porto\/internal$/,
            /@wagmi\/connectors\/dist\/esm\/porto\.js$/,
            /@gemini-wallet\/core$/,
            /@wagmi\/connectors\/dist\/esm\/gemini\.js$/,
            /@react-native-async-storage\/async-storage$/,
        ];

        optionalConnectors.forEach(pattern => {
            config.plugins.push(
                new webpack.NormalModuleReplacementPlugin(
                    pattern,
                    require.resolve('./utils/empty-module.js')
                )
            );
        });

        // Suppress specific warnings in development
        if (dev) {
            config.infrastructureLogging = {
                level: 'error',
            };

            // Suppress critical dependency warnings for known dynamic imports
            config.module.exprContextCritical = false;
            config.module.unknownContextCritical = false;
        }

        // Optimize for Vercel deployment
        if (!dev && !isServer) {
            config.optimization = {
                ...config.optimization,
                splitChunks: {
                    chunks: 'all',
                    cacheGroups: {
                        vendor: {
                            test: /[\\/]node_modules[\\/]/,
                            name: 'vendors',
                            chunks: 'all',
                        },
                    },
                },
            };
        }

        return config;
    },
    // Enhanced experimental features for better Vercel compatibility
    experimental: {
        // Optimize for serverless functions
        outputFileTracingRoot: process.cwd(),
        // Better tree shaking
        optimizePackageImports: ['@heroicons/react', 'daisyui'],
    },
    // Environment variable handling
    env: {
        CUSTOM_KEY: process.env.CUSTOM_KEY,
    },
};

module.exports = nextConfig;
