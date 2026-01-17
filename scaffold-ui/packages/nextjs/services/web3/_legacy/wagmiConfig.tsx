/**
 * NOTE:
 * This wagmi config is kept for legacy RainbowKit-based flows.
 * The active Web3Modal integration uses `services/web3/web3modal.ts`.
 *
 * If you are debugging mobile WalletConnect issues, ensure your runtime path
 * does NOT import this file.
 */

import { wagmiConnectors } from "./wagmiConnectors";
import { Chain, createClient, http } from "viem";
import { base, baseSepolia, hardhat, mainnet } from "viem/chains";
import { createConfig } from "wagmi";
import scaffoldConfig from "~~/scaffold.config";
import { getAlchemyHttpUrl } from "~~/utils/scaffold-eth";

const { targetNetworks } = scaffoldConfig;

// **ENVIRONMENT-DRIVEN CHAIN SELECTION**
// Determine the primary chain based on environment configuration
const getPrimaryChain = (): Chain => {
    const chainId = Number(process.env.NEXT_PUBLIC_CHAIN_ID);

    // Find the exact chain from our target networks
    const primaryChain = targetNetworks.find((network: Chain) => network.id === chainId);

    if (primaryChain) {
        return primaryChain;
    }

    // Fallback to first target network if env var doesn't match
    return targetNetworks[0] || mainnet;
};

// **CHAIN-SPECIFIC CONFIGURATION**
// Primary chain is determined by environment, others are available for switching
const primaryChain = getPrimaryChain();
const configuredChains: [Chain, ...Chain[]] = [
    primaryChain,
    // Add other target networks (excluding the primary to avoid duplicates)
    ...targetNetworks.filter((network: Chain) => network.id !== primaryChain.id)
];

// These are the chains enabled for this app
export const enabledChains = configuredChains;

// Create wagmi config dynamically to avoid SSR issues with WalletConnect
export const createWagmiConfig = () => createConfig({
    chains: enabledChains,
    connectors: wagmiConnectors,
    ssr: true,
    client({ chain }) {
        return createClient({
            chain,
            transport: http(getAlchemyHttpUrl(chain.id)),
            ...(chain.id !== (hardhat as Chain).id
                ? {
                    pollingInterval: scaffoldConfig.pollingInterval,
                }
                : {}),
        });
    },
});

// Export a getter function that creates config on demand
export const getWagmiConfig = () => createWagmiConfig();

// For backward compatibility, export a config instance
// This will be created on first access (client-side only)
let _wagmiConfig: ReturnType<typeof createConfig> | null = null;
export const wagmiConfig = (() => {
    if (typeof window === 'undefined') {
        // During SSR, return a minimal config without WalletConnect
        return createConfig({
            chains: enabledChains,
            connectors: [], // No connectors during SSR
            ssr: true,
            client({ chain }) {
                return createClient({
                    chain,
                    transport: http(getAlchemyHttpUrl(chain.id)),
                });
            },
        });
    }

    if (!_wagmiConfig) {
        _wagmiConfig = createWagmiConfig();
    }
    return _wagmiConfig;
})();
