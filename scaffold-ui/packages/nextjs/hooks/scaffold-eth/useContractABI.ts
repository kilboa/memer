import { useState, useEffect, useCallback } from "react";
import { useTargetNetwork } from "./useTargetNetwork";

/**
 * Hook to dynamically load contract ABI based on chain ID and contract name
 * Mirrors the safe-ui-project pattern for chain-agnostic ABI loading
 */
export const useContractABI = (contractName: string, chainId?: number) => {
    const { targetNetwork } = useTargetNetwork();
    const activeChainId = chainId || targetNetwork.id;

    const [abi, setAbi] = useState<any[] | null>(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState<string | null>(null);

    const loadABI = useCallback(async (targetChainId: number, abiName: string) => {
        try {
            setLoading(true);
            setError(null);

            // Try to load ABI from the chain-specific directory using fetch (like safe-ui-project)
            const abiFileName = `${abiName}ABI.json`;
            const abiPath = `/contracts/abi/${targetChainId}/${abiFileName}`;

            try {
                const response = await fetch(abiPath, {
                    headers: {
                        'Accept': 'application/json',
                        'Content-Type': 'application/json',
                        'Cache-Control': 'no-cache, no-store, must-revalidate',
                        'Pragma': 'no-cache',
                        'Expires': '0'
                    }
                });

                if (response.ok) {
                    const data = await response.json();

                    // Check if this is a direct ABI array or if it has an abi property
                    let loadedAbi: any[] = [];
                    if (Array.isArray(data)) {
                        loadedAbi = data;
                    } else if (data.abi && Array.isArray(data.abi)) {
                        loadedAbi = data.abi;
                    } else {
                        console.warn(`❌ ABI for ${abiName} has unexpected format:`, data);
                        setAbi([]);
                        return;
                    }

                    if (Array.isArray(loadedAbi) && loadedAbi.length > 0) {
                        setAbi(loadedAbi);
                    } else {
                        setAbi([]);
                    }
                } else {
                    console.warn(`❌ Failed to load ABI from ${abiPath}. Status: ${response.status}`);
                    setAbi([]);

                    // For development, provide helpful message
                    if (targetChainId === 31337) {
                        console.error(`Critical: ${abiName}ABI.json not found for Anvil chain!`);
                        setError(`ABI not found for ${abiName} on chain ${targetChainId}`);
                    }
                }
            } catch (fetchError) {
                console.warn(`ABI file not found: ${abiPath}`, fetchError);
                setAbi([]);

                // For development, provide helpful message
                if (targetChainId === 31337) {
                    console.error(`Critical: ${abiName}ABI.json not found for Anvil chain!`);
                    setError(`ABI not found for ${abiName} on chain ${targetChainId}`);
                }
            }

        } catch (error) {
            console.error(`Error loading ABI for ${contractName}:`, error);
            setError(error instanceof Error ? error.message : "Failed to load ABI");
            setAbi([]);
        } finally {
            setLoading(false);
        }
    }, [contractName]);

    useEffect(() => {
        if (activeChainId && contractName) {
            loadABI(activeChainId, contractName);
        }
    }, [activeChainId, contractName, loadABI]);

    return {
        abi,
        loading,
        error,
        reload: () => loadABI(activeChainId, contractName)
    };
};
