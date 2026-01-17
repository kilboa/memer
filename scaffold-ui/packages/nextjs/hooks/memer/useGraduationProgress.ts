import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useGraduationProgress() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    // FIX: Use correct contract access pattern like other working hooks
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    const { data: progressData, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getProgressInfo", // Preferred function with estimated days
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 60000, // 1 minute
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

    if (!progressData) {
        return {
            data: {
                currentScore: 0,
                nextTierThreshold: 0,
                daysHeld: 0,
                currentBalanceUSD: "0.00",
                dailyScoreIncrease: "0.00",
                progressPercentage: 0,
                estimatedDaysToNextTier: 0,
            },
            isLoading: false,
            error: null,
        };
    }

    // Handle both array and struct formats
    let currentScore, nextTierThreshold, daysHeld, currentBalanceUSD, dailyScoreIncrease, estimatedDaysToNextTier;

    if (Array.isArray(progressData)) {
        // Array format
        [currentScore, nextTierThreshold, daysHeld, currentBalanceUSD, dailyScoreIncrease, estimatedDaysToNextTier] = progressData;
    } else if (typeof progressData === 'object') {
        // Struct format - use type assertion
        const data = progressData as any;
        currentScore = data.currentScore ?? data[0] ?? 0;
        nextTierThreshold = data.nextTierThreshold ?? data[1] ?? 0;
        daysHeld = data.daysHeld ?? data[2] ?? 0;
        currentBalanceUSD = data.currentBalanceUSD ?? data[3] ?? BigInt(0);
        dailyScoreIncrease = data.dailyScoreIncrease ?? data[4] ?? 0;
        estimatedDaysToNextTier = data.estimatedDaysToNextTier ?? data[5] ?? 0;
    } else {
        return {
            data: {
                currentScore: 0,
                nextTierThreshold: 0,
                daysHeld: 0,
                currentBalanceUSD: "0.00",
                dailyScoreIncrease: "0.00",
                progressPercentage: 0,
                estimatedDaysToNextTier: 0,
            },
            isLoading: false,
            error: new Error("Invalid progress data format"),
        };
    }

    // currentScore and nextTierThreshold are INTEGERS (not 18-decimal USD values)
    // Use Number() directly, not formatUnits()
    const currentScoreNum = Number(currentScore);
    const nextThresholdNum = Number(nextTierThreshold);

    // For max tier users, nextTierThreshold is 0 (no next tier)
    const progressPercentage = nextThresholdNum > 0 ? Math.min((currentScoreNum / nextThresholdNum) * 100, 100) : 100;

    // dailyScoreIncrease is INTEGER (score points per day)
    const dailyIncreaseNum = Number(dailyScoreIncrease);

    // Use contract's calculated estimatedDaysToNextTier instead of recalculating
    const contractEstimatedDays = Number(estimatedDaysToNextTier);

    return {
        data: {
            currentScore: currentScoreNum,
            nextTierThreshold: nextThresholdNum,
            daysHeld: Number(daysHeld),
            currentBalanceUSD: formatUnits(currentBalanceUSD as bigint, 18),
            dailyScoreIncrease: dailyIncreaseNum.toString(), // INTEGER as string for component
            progressPercentage,
            estimatedDaysToNextTier: contractEstimatedDays, // Use contract's calculation
        },
        isLoading: false,
        error: null,
    };
}
