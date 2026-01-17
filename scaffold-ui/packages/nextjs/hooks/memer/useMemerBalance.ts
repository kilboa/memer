import { useAccount, useReadContract, useBalance } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useMemerBalance() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    // Use unified contract resolution
    const memerCoreContract = (deployedContracts as any).memerCore;
    const memerUSDTierManagerContract = (deployedContracts as any).memerUSDTierManager;

    // Get ETH balance
    const { data: ethBalanceData } = useBalance({
        address: address,
        query: {
            enabled: !!address,
            refetchInterval: 300000,
        },
    });

    const { data: tokenBalance, isLoading: balanceLoading, error: balanceError } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "balanceOf",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerCoreContract,
            refetchInterval: 300000, // 300 seconds (5 minutes)
        },
    } as any);

    const { data: usdValue, isLoading: usdLoading } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "convertMEMERToUSD",
        args: tokenBalance ? [tokenBalance] : undefined,
        query: {
            enabled: !!tokenBalance && !!memerUSDTierManagerContract,
            refetchInterval: 300000, // 300 seconds (5 minutes)
        },
    } as any);

    // Get ETH/USD price for ETH balance conversion
    const { data: ethPriceData } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract && !!ethBalanceData,
            refetchInterval: 300000,
        },
    } as any);

    const isLoading = balanceLoading || usdLoading;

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

    if (balanceError) {
        return {
            data: null,
            isLoading: false,
            error: balanceError,
        };
    }

    // Calculate ETH USD value
    const ethBalance = ethBalanceData?.value ? formatUnits(ethBalanceData.value, 18) : "0";
    const ethPrice = ethPriceData ? formatUnits(ethPriceData as unknown as bigint, 18) : "0";
    const ethUsdValue = (parseFloat(ethBalance) * parseFloat(ethPrice)).toFixed(2);

    return {
        data: {
            tokens: tokenBalance ? formatUnits(tokenBalance as unknown as bigint, 18) : "0",
            usdValue: usdValue ? formatUnits(usdValue as unknown as bigint, 18) : "0.00",
            ethBalance,
            ethUsdValue,
            trend: "neutral" as const, // TODO: Calculate trend from historical data
        },
        isLoading: false,
        error: null,
    };
}
