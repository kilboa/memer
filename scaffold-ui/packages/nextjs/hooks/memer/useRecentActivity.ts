import { useAccount, useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export interface RecentActivityData {
    // Last Transaction Info
    lastTransactionTime: number;
    lastTransactionFormatted: string;

    // Wallet Activity Summary (from getWalletActivity)
    netDailyPosition: string;
    dailyStartTime: number;
    currentTier: number;
    lastTierEvalTime: number;

    // Tier Info (for progression display)
    tierName: string;
    timeInTier: number;

    // Cooldown Info
    cooldownRemaining: number;
    canTrade: boolean;
}

export function useRecentActivity() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerUSDTierManagerContract = (deployedContracts as any).memerUSDTierManager;

    // Get last transaction time from MemerUSDTierManager
    const { data: lastTransactionTime } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getLastTransactionTime",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    } as any);

    // Get wallet activity summary from MemerUSDTierManager
    const { data: walletActivity } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getWalletActivity",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds
        },
    } as any);

    // Get cooldown remaining from MemerUSDTierManager
    const { data: cooldownRemaining } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCooldownRemaining",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 10000, // 10 seconds for real-time countdown
        },
    } as any);

    // Get tier info for tier progression display
    const { data: tierInfo } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getTierInfo",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    if (!address) {
        return {
            data: null,
            isLoading: false,
            error: null,
        };
    }

    // Format last transaction time
    const lastTxTime = lastTransactionTime ? Number(lastTransactionTime) : 0;
    const lastTransactionFormatted = lastTxTime > 0
        ? new Date(lastTxTime * 1000).toLocaleString()
        : "No transactions yet";

    // Parse wallet activity (returns: netBurstPosition, burstStartTime, netDailyPosition, dailyStartTime, currentTier, lastTierEvalTime)
    const activityData = walletActivity as any;
    const netDailyPosition = activityData ? Number(activityData[2]) : 0; // netDailyPosition
    const dailyStartTime = activityData ? Number(activityData[3]) : 0; // dailyStartTime
    const currentTier = activityData ? Number(activityData[4]) : 0; // currentTier
    const lastTierEvalTime = activityData ? Number(activityData[5]) : 0; // lastTierEvalTime

    // Parse tier info
    const tier = tierInfo as any;
    const tierName = tier ? (tier[3] || tier.tierName || "R") : "R";
    const timeInTier = tier ? Number(tier[2] || tier.timeInCurrentTier || 0) : 0;

    // Parse cooldown
    const cooldown = cooldownRemaining ? Number(cooldownRemaining) : 0;

    const activityResult: RecentActivityData = {
        lastTransactionTime: lastTxTime,
        lastTransactionFormatted,
        netDailyPosition: (netDailyPosition / 1e18).toFixed(2),
        dailyStartTime,
        currentTier,
        lastTierEvalTime,
        tierName,
        timeInTier,
        cooldownRemaining: cooldown,
        canTrade: cooldown === 0,
    };

    return {
        data: activityResult,
        isLoading: false,
        error: null,
    };
}
