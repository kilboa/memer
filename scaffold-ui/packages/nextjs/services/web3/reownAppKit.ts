"use client";

import { createAppKit } from "@reown/appkit/react";
import { WagmiAdapter } from "@reown/appkit-adapter-wagmi";
import { Chain } from "viem";
import scaffoldConfig from "~~/scaffold.config";

const { targetNetworks } = scaffoldConfig;
const projectId = scaffoldConfig.walletConnectProjectId;

// Configure chains for Reown AppKit
const chains = targetNetworks as [Chain, ...Chain[]];

// Lazy initialization
let appKitInstance: any | null = null;
let wagmiAdapterInstance: WagmiAdapter | null = null;

const getMetadata = () => {
    // Reown/WalletConnect NEEDS the URL to match the actual origin for verification.
    const appUrl = typeof window !== "undefined"
        ? window.location.origin
        : (process.env.NEXT_PUBLIC_APP_URL || "https://memer-client-dev.vercel.app");

    return {
        name: "MEMER Token Dashboard",
        description: "Manage your MEMER tokens and participate in global mutual aid networks",
        url: appUrl,
        icons: [`${appUrl}/favicon.ico`],
        // Required for mobile deep linking in Reown
        redirect: {
            native: "memer://",
            universal: appUrl,
        },
    };
};

/**
 * Get or create WagmiAdapter (managed by Reown AppKit)
 */
export const getReownWagmiConfig = () => {
    // Ensure AppKit and Adapter are initialized
    if (typeof window !== "undefined" && !wagmiAdapterInstance) {
        initReownAppKit();
    }

    // Return the adapter's wagmiConfig
    return wagmiAdapterInstance?.wagmiConfig;
};

/**
 * Initialize Reown AppKit
 */
export const initReownAppKit = () => {
    if (typeof window === "undefined") {
        return null;
    }

    if (appKitInstance) {
        return appKitInstance;
    }

    const metadata = getMetadata();
    const targetChainId = Number(process.env.NEXT_PUBLIC_CHAIN_ID || 8453);

    // Prefer Base for default metadata to prevent rendering crashes on custom chains
    const defaultNetwork = chains.find(c => c.id === 8453) || chains.find(c => c.id === targetChainId) || chains[0];

    try {
        // Create WagmiAdapter - it manages connectors internally
        if (!wagmiAdapterInstance) {
            wagmiAdapterInstance = new WagmiAdapter({
                networks: chains as any,
                projectId,
                ssr: true,
            });
        }

        // Create Reown AppKit
        appKitInstance = createAppKit({
            adapters: [wagmiAdapterInstance],
            projectId,
            networks: chains as any,
            defaultNetwork: defaultNetwork as any,
            allowUnsupportedChain: true,
            metadata,
            features: {
                analytics: false,
                onramp: false,
                email: false,
                socials: [],
                swaps: false,
            },
            themeMode: "light",
            themeVariables: {
                "--w3m-font-family": "Inter, Roboto, sans-serif",
                "--w3m-accent": "#D4AF37",
                "--w3m-color-mix": "#D4AF37",
                "--w3m-color-mix-strength": 40,
                "--w3m-border-radius-master": "12px",
            },
            featuredWalletIds: [
                "c57ca95b47569778a828d19178114f4db188b89b763c899ba0be274e97267d96", // MetaMask
                "fd20dc426fb37566d803205b19bbc1d4096b248ac04548e3cfb6b3a38bd033aa", // Coinbase Wallet
                "a3a417865c3fd5278b9ec685955b253b2f5ea125a07c918c0c80b62e49c71638", // Phantom
            ],
            // Explicit images for known chains to prevent ph-globe crashes
            chainImages: {
                31337: "https://raw.githubusercontent.com/scaffold-eth/scaffold-eth-2/main/packages/nextjs/public/favicon.png",
                8453: "https://raw.githubusercontent.com/base-org/brand-kit/main/logo/symbol/flat/base-symbol-flat.png",
            },
            allWallets: "SHOW",
        });

    } catch (error) {
        console.error("[Reown] ❌ Failed to initialize AppKit:", error);
        throw error;
    }

    return appKitInstance;
};

// Export a getter function for backward compatibility
export const wagmiConfig = () => getReownWagmiConfig();
