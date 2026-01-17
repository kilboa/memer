import { useReadContract } from "wagmi";
import { formatEther } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export interface LockedAsset {
    tokenType: number; // 0 = ERC20, 1 = ERC721
    tokenAddress: string;
    tokenIdOrAmount: bigint;
    lockEndTime: bigint;
    isWithdrawn: boolean;
    dexSource: string;
    originalAmount: bigint;
    assetIndex: number;
}

export interface UnlockSchedule {
    configured: boolean;
    firstUnlockTime: bigint;
    secondUnlockTime: bigint;
    firstUnlockPercentage: bigint;
}

export const useLPTokenLocker = () => {
    const { targetNetwork } = useTargetNetwork();
    const lpTokenLockerContract = (deployedContracts as any)?.lpTokenLocker;

    // Get total number of locked assets
    const { data: assetCount } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getLockedAssetsCount",
        query: {
            enabled: !!lpTokenLockerContract,
        },
    });

    // Get unlock schedule configuration
    const { data: unlockScheduleData } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getUnlockSchedule",
        query: {
            enabled: !!lpTokenLockerContract,
        },
    });

    // Get remaining time until first unlock (25%)
    const { data: firstUnlockTime } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getRemainingTimeUntilFirstUnlock",
        query: {
            enabled: !!lpTokenLockerContract,
            refetchInterval: 60000, // Refetch every minute
        },
    });

    // Get remaining time until second unlock (75%)
    const { data: secondUnlockTime } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getRemainingTimeUntilSecondUnlock",
        query: {
            enabled: !!lpTokenLockerContract,
            refetchInterval: 60000, // Refetch every minute
        },
    });

    // Get lock end time
    const { data: lockEndTime } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getLockEndTime",
        query: {
            enabled: !!lpTokenLockerContract,
        },
    });

    // Parse unlock schedule
    const unlockSchedule: UnlockSchedule | null = unlockScheduleData
        ? {
            configured: (unlockScheduleData as any)[0] as boolean,
            firstUnlockTime: (unlockScheduleData as any)[1] as bigint,
            secondUnlockTime: (unlockScheduleData as any)[2] as bigint,
            firstUnlockPercentage: (unlockScheduleData as any)[3] as bigint,
        }
        : null;

    // Helper functions
    const formatTimeRemaining = (seconds: bigint | undefined): string => {
        if (!seconds || seconds <= BigInt(0)) return "Unlocked";

        const totalSeconds = Number(seconds);
        const days = Math.floor(totalSeconds / 86400);
        const hours = Math.floor((totalSeconds % 86400) / 3600);
        const minutes = Math.floor((totalSeconds % 3600) / 60);

        if (days > 0) {
            return `${days}d ${hours}h ${minutes}m`;
        } else if (hours > 0) {
            return `${hours}h ${minutes}m`;
        } else {
            return `${minutes}m`;
        }
    };

    const isFirstUnlockAvailable = firstUnlockTime !== undefined && (firstUnlockTime as bigint) <= BigInt(0);
    const isSecondUnlockAvailable = secondUnlockTime !== undefined && (secondUnlockTime as bigint) <= BigInt(0);

    return {
        assetCount: assetCount ? Number(assetCount) : 0,
        unlockSchedule,
        firstUnlockTime: firstUnlockTime as bigint | undefined,
        secondUnlockTime: secondUnlockTime as bigint | undefined,
        lockEndTime: lockEndTime as bigint | undefined,
        firstUnlockTimeFormatted: formatTimeRemaining(firstUnlockTime as bigint | undefined),
        secondUnlockTimeFormatted: formatTimeRemaining(secondUnlockTime as bigint | undefined),
        isFirstUnlockAvailable,
        isSecondUnlockAvailable,
        // Helper to format token amounts
        formatTokenAmount: (amount: bigint) => formatEther(amount),
    };
};

// Hook to get a specific locked asset
export const useLockedAsset = (assetIndex: number) => {
    const lpTokenLockerContract = (deployedContracts as any)?.lpTokenLocker;

    const { data: assetData } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getLockedAsset",
        args: [BigInt(assetIndex)],
        query: {
            enabled: !!lpTokenLockerContract && assetIndex >= 0,
        },
    });

    const { data: originalAmount } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getOriginalAmount",
        args: [BigInt(assetIndex)],
        query: {
            enabled: !!lpTokenLockerContract && assetIndex >= 0,
        },
    });

    const { data: isPartiallyWithdrawn } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "isPartiallyWithdrawn",
        args: [BigInt(assetIndex)],
        query: {
            enabled: !!lpTokenLockerContract && assetIndex >= 0,
        },
    });

    if (!assetData) return null;

    const asset: LockedAsset = {
        tokenType: (assetData as any)[0] as number,
        tokenAddress: (assetData as any)[1] as string,
        tokenIdOrAmount: (assetData as any)[2] as bigint,
        lockEndTime: (assetData as any)[3] as bigint,
        isWithdrawn: (assetData as any)[4] as boolean,
        dexSource: (assetData as any)[5] as string,
        originalAmount: originalAmount as bigint,
        assetIndex,
    };

    return {
        asset,
        isPartiallyWithdrawn: isPartiallyWithdrawn as boolean,
    };
};
