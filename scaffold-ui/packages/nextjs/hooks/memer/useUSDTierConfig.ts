import { useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export interface USDTierConfig {
    maxTradeUSD: string;
    maxDailyUSD: string;
    cooldownPeriod: number;
    graduationScore: string;
}

export function useUSDTierConfig(tier: 0 | 1 | 2) {
    const { targetNetwork } = useTargetNetwork();

    const memerUSDTierManagerContract = (deployedContracts[targetNetwork.id] as any)?.memerUSDTierManager;

    const { data: tierConfigData, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getUSDTierConfig",
        args: [tier],
        query: {
            enabled: !!memerUSDTierManagerContract,
            // Cache tier configs longer since they rarely change
            staleTime: 300000, // 5 minutes
        },
    });

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    if (error) {
        return {
            data: null,
            isLoading: false,
            error,
        };
    }

    if (!tierConfigData || !Array.isArray(tierConfigData)) {
        return {
            data: null,
            isLoading: false,
            error: new Error("Invalid tier config data"),
        };
    }

    const [maxTradeUSD, maxDailyUSD, cooldownPeriod, graduationScore] = tierConfigData;

    return {
        data: {
            maxTradeUSD: formatUnits(maxTradeUSD as bigint, 18),
            maxDailyUSD: formatUnits(maxDailyUSD as bigint, 18),
            cooldownPeriod: Number(cooldownPeriod),
            graduationScore: formatUnits(graduationScore as bigint, 18),
        } as USDTierConfig,
        isLoading: false,
        error: null,
    };
}

// Hook to get all tier configs at once
export function useAllTierConfigs() {
    const retailConfig = useUSDTierConfig(0);
    const verifiedConfig = useUSDTierConfig(1);
    const institutionalConfig = useUSDTierConfig(2);

    return {
        retail: retailConfig.data,
        verified: verifiedConfig.data,
        institutional: institutionalConfig.data,
        isLoading: retailConfig.isLoading || verifiedConfig.isLoading || institutionalConfig.isLoading,
        error: retailConfig.error || verifiedConfig.error || institutionalConfig.error,
    };
}
