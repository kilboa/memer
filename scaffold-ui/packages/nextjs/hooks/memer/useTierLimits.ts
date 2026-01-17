import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useTierLimits() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    // FIX: Use correct contract access pattern like other working hooks
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    const { data: limitsData, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCurrentTierLimits",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    });

    // Get real-time cooldown - getCurrentTierLimits may have stale cooldown data!
    const { data: cooldownRemainingRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCooldownRemaining",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 5000, // 5 seconds for real-time countdown
        },
    });

    // Get last transaction time
    const { data: lastTransactionTime } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getLastTransactionTime",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    });

    // Get wallet activity (includes daily start time)
    const { data: walletActivity } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getWalletActivity",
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

    if (!limitsData || !Array.isArray(limitsData)) {
        return {
            data: {
                maxTradeUSD: "0.00",
                maxDailyUSD: "0.00",
                usedDailyUSD: "0.00",
                cooldownRemaining: 0,
                globalLimitUSD: "0.00",
                dailyUsagePercentage: 0,
                canTrade: true,
                lastTransactionTime: 0,
                dailyStartTime: 0,
            },
            isLoading: false,
            error: null,
        };
    }

    const [maxTradeUSD, maxDailyUSD, usedDailyUSD, cooldownRemaining, globalLimitUSD] = limitsData;

    // Handle different data types that wagmi might return
    const safeBigInt = (value: any) => {
        if (typeof value === 'bigint') return value;
        if (typeof value === 'string') return BigInt(value);
        if (typeof value === 'number') return BigInt(value);
        return BigInt(0);
    };

    // cooldownRemaining is in SECONDS (not wei), so convert bigint to number directly
    const cooldownSeconds = typeof cooldownRemaining === 'bigint'
        ? Number(cooldownRemaining)
        : typeof cooldownRemaining === 'number'
            ? cooldownRemaining
            : 0;

    // FIX: Use real-time cooldown from getCooldownRemaining() instead of stale cooldownRemaining from getCurrentTierLimits
    const actualCooldownSeconds = cooldownRemainingRaw
        ? (typeof cooldownRemainingRaw === 'bigint' ? Number(cooldownRemainingRaw) : Number(cooldownRemainingRaw))
        : cooldownSeconds;

    const maxDailyNum = Number(formatUnits(safeBigInt(maxDailyUSD), 18));
    const usedDailyNum = Number(formatUnits(safeBigInt(usedDailyUSD), 18));
    const dailyUsagePercentage = maxDailyNum > 0 ? Math.min((usedDailyNum / maxDailyNum) * 100, 100) : 0;

    // User can trade only if REAL-TIME cooldown is 0
    const canTrade = actualCooldownSeconds === 0;

    // Extract wallet activity data
    let dailyStartTime = 0;
    if (walletActivity && Array.isArray(walletActivity)) {
        // walletActivity returns: [netBurstPosition, burstStartTime, netDailyPosition, dailyStartTime, currentTier, lastTierEvalTime]
        dailyStartTime = Number(walletActivity[3] || 0); // dailyStartTime is at index 3
    }

    return {
        data: {
            maxTradeUSD: formatUnits(maxTradeUSD as bigint, 18),
            maxDailyUSD: formatUnits(maxDailyUSD as bigint, 18),
            usedDailyUSD: formatUnits(usedDailyUSD as bigint, 18),
            cooldownRemaining: actualCooldownSeconds,  // Use real-time cooldown
            globalLimitUSD: formatUnits(globalLimitUSD as bigint, 18),
            dailyUsagePercentage,
            canTrade,
            lastTransactionTime: Number(lastTransactionTime || 0),
            dailyStartTime,
        },
        isLoading: false,
        error: null,
    };
}
