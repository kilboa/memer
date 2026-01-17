import { useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";

/**
 * Get configuration for a specific pool
 * @param poolAddress Address of the pool to get configuration for
 * @returns Pool configuration including DEX router and display name
 */
export function usePoolConfig(poolAddress?: string) {
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    const { data, ...rest } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getPoolConfig",
        args: poolAddress ? [poolAddress as `0x${string}`] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && !!poolAddress,
            staleTime: 60000, // 1 minute - config doesn't change often
        },
    });

    return {
        data: data
            ? {
                dexRouter: (data as any).dexRouter,
                dexName: (data as any).dexName,
            }
            : null,
        ...rest,
    };
}
