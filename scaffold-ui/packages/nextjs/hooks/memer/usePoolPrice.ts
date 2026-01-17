import { useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";

/**
 * Get MEMER/USD price from a specific pool
 * @param poolAddress Address of the pool to get price from
 * @returns USD price of MEMER token from this specific pool (18 decimals)
 */
export function usePoolPrice(poolAddress?: string) {
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    return useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: poolAddress ? [poolAddress as `0x${string}`] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && !!poolAddress,
            refetchInterval: 30000, // 30 seconds
            staleTime: 20000,
        },
    });
}
