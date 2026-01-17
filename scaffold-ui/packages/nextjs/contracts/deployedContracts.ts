// Universal contract aggregator - imports chain-specific contract files
// This file is static and should not be overwritten by scripts

export type ContractName = string;
export interface DeployedContract {
    address: string;
    abi: any[];
    chainId?: number;
}

// Helper function to safely import chain contracts
const safeImportChainContracts = (chainId: number): Record<string, DeployedContract> => {
    try {
        const module = require(`./deployedContracts${chainId}`);
        return module.default || {};
    } catch (e) {
        // Only warn for the active chain, not all chains
        const activeChainId = parseInt(process.env.NEXT_PUBLIC_CHAIN_ID || "31337");
        if (chainId === activeChainId) {
            console.warn(`No contracts found for active chain ${chainId}`);
        }
        // Silently return empty object for non-active chains
        return {};
    }
};

// Import chain-specific contract files
const contracts31337 = safeImportChainContracts(31337);
const contracts8453 = safeImportChainContracts(8453);
const contracts84532 = safeImportChainContracts(84532);
const contracts1 = safeImportChainContracts(1);

// Aggregate all contracts by chain
const allContracts: Record<number, Record<string, DeployedContract>> = {
    31337: contracts31337,   // Anvil
    8453: contracts8453,     // Base mainnet
    84532: contracts84532,   // Base Sepolia
    1: contracts1,           // Ethereum mainnet
};

// Get the active chain ID from environment
const activeChainId = parseInt(process.env.NEXT_PUBLIC_CHAIN_ID || "31337");
console.log(`🎯 Loading contracts for active chain: ${activeChainId}`);

// Export contracts for the active chain
const deployedContracts = allContracts[activeChainId] || {};

export default deployedContracts;
