import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useNetPosition() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    const { data: netPositionData, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getNetPosition",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    });

    if (!address) {
        return {
            data: null,
            isLoading: false,
            error: null,
        };
    }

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

    // getNetPosition returns int256 (signed)
    const netPosition = netPositionData ? Number(formatUnits(netPositionData as bigint, 18)) : 0;

    return {
        data: {
            netPositionUSD: netPosition,
            direction: netPosition > 0 ? "buying" : netPosition < 0 ? "selling" : "balanced",
            formattedPosition: `$${Math.abs(netPosition).toFixed(2)}`,
        },
        isLoading: false,
        error: null,
    };
}
