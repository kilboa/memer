import { useAccount, useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useTierInfo() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    // FIX: deployedContracts is already filtered by chain, access directly
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;
    const gitcoinVerifierContract = (deployedContracts as any)?.gitcoinPassportVerifier;

    const { data: tierInfo, isLoading: tierLoading, error: tierError } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getTierInfo",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 60000, // 1 minute
        },
    });

    const { data: humanVerified, isLoading: verificationLoading } = useReadContract({
        address: gitcoinVerifierContract?.address as `0x${string}`,
        abi: gitcoinVerifierContract?.abi,
        functionName: "isHumanVerified",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!gitcoinVerifierContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    const isLoading = tierLoading || verificationLoading;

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

    if (tierError) {
        return {
            data: null,
            isLoading: false,
            error: tierError,
        };
    }

    const getTierName = (tier: number) => {
        switch (tier) {
            case 0: return "🛒 Retail";
            case 1: return "💼 Verified";
            case 2: return "🏯 Institutional";
            default: return "🛒 Retail";
        }
    };

    // Parse tierInfo - it's a struct with named or indexed properties
    const tierInfoData = tierInfo as any;
    const currentTier = tierInfoData ? Number(tierInfoData.currentTier ?? tierInfoData[0] ?? 0) : 0;
    const maxTierAchieved = tierInfoData ? Number(tierInfoData.maxTierAchieved ?? tierInfoData[1] ?? 0) : 0;
    const timeInCurrentTier = tierInfoData ? Number(tierInfoData.timeInCurrentTier ?? tierInfoData[2] ?? 0) : 0;
    const contiguousHoldingStart = tierInfoData ? Number(tierInfoData.contiguousHoldingStart ?? tierInfoData[4] ?? 0) : 0;

    // Format timestamps vs durations correctly
    const formatTimestamp = (timestamp: number) => {
        if (timestamp === 0) return "Never";
        return new Date(timestamp * 1000).toLocaleString();
    };

    const formatDuration = (seconds: number) => {
        if (seconds === 0) return "0 seconds";
        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));
        const mins = Math.floor((seconds % 3600) / 60);
        const secs = seconds % 60;

        if (days > 0) return `${days}d ${hours}h ${mins}m`;
        if (hours > 0) return `${hours}h ${mins}m ${secs}s`;
        if (mins > 0) return `${mins}m ${secs}s`;
        return `${secs}s`;
    };

    return {
        data: {
            currentTier,
            tierName: getTierName(currentTier),
            humanVerified: Boolean(humanVerified),
            maxTierAchieved,
            timeInCurrentTier, // Raw seconds for calculations
            timeInCurrentTierFormatted: formatDuration(timeInCurrentTier), // Formatted duration
            contiguousHoldingStart, // Raw timestamp
            contiguousHoldingStartFormatted: formatTimestamp(contiguousHoldingStart), // Formatted date
        },
        isLoading: false,
        error: null,
    };
}
