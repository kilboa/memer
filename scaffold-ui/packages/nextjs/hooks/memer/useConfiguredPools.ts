import { useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";

/**
 * Get all configured pool addresses for dynamic pricing
 * @returns Array of pool addresses configured in the MemerUSDTierManager
 */
export function useConfiguredPools() {
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    return useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getConfiguredPools",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
            staleTime: 20000,
        },
    });
}
