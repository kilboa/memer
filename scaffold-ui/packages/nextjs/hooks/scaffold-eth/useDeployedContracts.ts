import { useState, useEffect, useCallback } from "react";
import { useTargetNetwork } from "./useTargetNetwork";

export type DeployedContract = {
    address: string;
    abi: any[];
    chainId?: number;
};

export type DeployedContracts = Record<string, DeployedContract>;

/**
 * Hook to dynamically load deployed contracts based on chain ID
 * Mirrors the safe-ui-project pattern for chain-agnostic contract loading
 */
export const useDeployedContracts = (chainId?: number) => {
    const { targetNetwork } = useTargetNetwork();
    const activeChainId = chainId || targetNetwork.id;

    const [contracts, setContracts] = useState<DeployedContracts | null>(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState<string | null>(null);

    const loadContracts = useCallback(async (targetChainId: number) => {
        try {
            setLoading(true);
            setError(null);

            // Try to dynamically import the chain-specific contracts
            let deployedContracts: DeployedContracts;

            // Use dynamic import with string interpolation to avoid TypeScript compilation errors
            const contractFileName = `deployedContracts${targetChainId}`;

            try {
                // Try to import the chain-specific contract file
                const module = await import(`~~/contracts/${contractFileName}`);
                deployedContracts = module.default || {};
            } catch (importError) {
                console.warn(`Contracts file not found for chain ${targetChainId}, using empty contracts`);
                deployedContracts = {};

                // For development, provide helpful message
                if (targetChainId === 31337) {
                    console.error(`Critical: deployedContracts31337.ts not found! This should exist for Anvil.`);
                    setError(`Contracts not found for chain ${targetChainId}`);
                }
            }

            setContracts(deployedContracts);

        } catch (error) {
            console.error("Error loading deployed contracts:", error);
            setError(error instanceof Error ? error.message : "Failed to load contracts");
            setContracts({});
        } finally {
            setLoading(false);
        }
    }, []);

    useEffect(() => {
        if (activeChainId) {
            loadContracts(activeChainId);
        }
    }, [activeChainId, loadContracts]);

    return {
        contracts,
        loading,
        error,
        reload: () => loadContracts(activeChainId)
    };
};

/**
 * Hook to get a specific contract by name
 */
export const useDeployedContract = (contractName: string, chainId?: number) => {
    const { contracts, loading, error } = useDeployedContracts(chainId);

    return {
        contract: contracts?.[contractName] || null,
        loading,
        error
    };
};
