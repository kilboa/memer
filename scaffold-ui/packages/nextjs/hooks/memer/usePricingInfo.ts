import { useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function usePricingInfo() {
    const { targetNetwork } = useTargetNetwork();

    // FIX: Use correct contract access pattern like other working hooks
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    // Remove the failing getPricingInfo call - use individual calls only
    const { data: memerPrice, isLoading: memerPriceLoading, dataUpdatedAt: memerPriceUpdatedAt } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    });

    const { data: ethPrice, isLoading: ethPriceLoading } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    });

    const allLoading = memerPriceLoading || ethPriceLoading;

    if (allLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    const memerPriceFormatted = memerPrice ? formatUnits(memerPrice as unknown as bigint, 18) : "0";
    const ethPriceFormatted = ethPrice ? formatUnits(ethPrice as unknown as bigint, 18) : "0"; // ETH price has 18 decimals from MemerUSDTierManager

    return {
        data: {
            memerUsdPrice: memerPriceFormatted,
            ethUsdPrice: ethPriceFormatted,
            lastPriceUpdate: memerPriceUpdatedAt || Date.now(),
            poolAddress: "", // No longer using getPricingInfo
            // Additional calculated fields - 10 significant digits for MEMER price
            memerPriceDisplay: `$${parseFloat(memerPriceFormatted).toFixed(10)}`,
            ethPriceDisplay: `$${parseFloat(ethPriceFormatted).toLocaleString()}`,
        },
        isLoading: false,
        error: null,
    };
}
