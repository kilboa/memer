import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useVestingData() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerVestingContract = (deployedContracts as any)?.memerVesting;

    // Get all beneficiaries
    const { data: allBeneficiaries } = useReadContract({
        address: memerVestingContract?.address as `0x${string}`,
        abi: memerVestingContract?.abi,
        functionName: "getAllBeneficiaries",
        query: {
            enabled: !!memerVestingContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get total number of vesting schedules across all beneficiaries
    const { data: totalSchedules, isLoading: schedulesLoading } = useReadContract({
        address: memerVestingContract?.address as `0x${string}`,
        abi: memerVestingContract?.abi,
        functionName: "getTotalSchedulesCount",
        query: {
            enabled: !!memerVestingContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get total vesting amounts (totalVesting, totalReleased, totalRemaining)
    const { data: vestingAmounts, isLoading: amountsLoading } = useReadContract({
        address: memerVestingContract?.address as `0x${string}`,
        abi: memerVestingContract?.abi,
        functionName: "getTotalVestingAmounts",
        query: {
            enabled: !!memerVestingContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get user's schedule count (if connected)
    const { data: userScheduleCount } = useReadContract({
        address: memerVestingContract?.address as `0x${string}`,
        abi: memerVestingContract?.abi,
        functionName: "getVestingSchedulesCount",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerVestingContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const isLoading = schedulesLoading || amountsLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // If contract functions don't exist yet (not redeployed), return empty state
    if (!allBeneficiaries && !totalSchedules && !vestingAmounts) {
        return {
            data: {
                totalSchedules: 0,
                totalBeneficiaries: 0,
                beneficiaries: [],
                totalVesting: "0",
                totalVestedFormatted: "0",
                totalReleased: "0",
                totalReleasedFormatted: "0",
                totalRemaining: "0",
                totalRemainingFormatted: "0",
                totalLocked: "0",
                totalReleasable: "0",
                totalReleasableFormatted: "0",
                releasePercentage: "0.0",
                vestingProgress: 0,
                nextReleaseTime: 0,
                timeUntilNextRelease: 0,
                daysUntilNextRelease: 0,
                hoursUntilNextRelease: 0,
                hasUpcomingRelease: false,
                userHasVesting: false,
                userScheduleCount: 0,
                userTotalVested: "0",
                userReleased: "0",
                userReleasable: "0",
                userLocked: "0",
                userReleasePercentage: "0",
                isFullyVested: false,
                averageVestingPerSchedule: 0,
                averageVestingPerBeneficiary: 0,
                pendingReleaseValue: 0,
            },
            isLoading: false,
            error: "Contract not yet redeployed with new getter functions",
        };
    }

    // Parse vesting amounts tuple (totalVesting, totalReleased, totalRemaining)
    const amounts = vestingAmounts as any;
    const totalVesting = amounts ? (amounts[0] as bigint) : BigInt(0);
    const totalReleased = amounts ? (amounts[1] as bigint) : BigInt(0);
    const totalRemaining = amounts ? (amounts[2] as bigint) : BigInt(0);

    // Calculate vesting metrics
    const totalVestingAmount = Number(formatUnits(totalVesting, 18));
    const totalReleasedAmount = Number(formatUnits(totalReleased, 18));
    const totalRemainingAmount = Number(formatUnits(totalRemaining, 18));
    const releasePercentage = totalVestingAmount > 0 ? (totalReleasedAmount / totalVestingAmount) * 100 : 0;

    // Beneficiary data
    const beneficiaries = (allBeneficiaries as string[]) || [];
    const beneficiaryCount = beneficiaries.length;

    // User has vesting if they have schedules
    const userHasVesting = userScheduleCount ? Number(userScheduleCount) > 0 : false;

    return {
        data: {
            // Global vesting statistics
            totalSchedules: Number(totalSchedules || 0),
            totalBeneficiaries: beneficiaryCount,
            beneficiaries: beneficiaries,

            // Token amounts
            totalVesting: formatUnits(totalVesting, 18),
            totalVestedFormatted: totalVestingAmount.toLocaleString(undefined, {
                maximumFractionDigits: 0,
            }),
            totalReleased: formatUnits(totalReleased, 18),
            totalReleasedFormatted: totalReleasedAmount.toLocaleString(undefined, {
                maximumFractionDigits: 0,
            }),
            totalRemaining: formatUnits(totalRemaining, 18),
            totalRemainingFormatted: totalRemainingAmount.toLocaleString(undefined, {
                maximumFractionDigits: 0,
            }),
            totalLocked: totalRemainingAmount.toLocaleString(undefined, {
                maximumFractionDigits: 0,
            }),

            // Releasable is calculated as what has vested but not yet claimed
            // For now, we'll assume totalRemaining includes both locked and releasable
            totalReleasable: "0", // This would need additional on-chain calculation
            totalReleasableFormatted: "0",

            // Release percentage
            releasePercentage: releasePercentage.toFixed(1),
            vestingProgress: releasePercentage,

            // Next release information (not available from current getters - would need additional logic)
            nextReleaseTime: 0,
            timeUntilNextRelease: 0,
            daysUntilNextRelease: 0,
            hoursUntilNextRelease: 0,
            hasUpcomingRelease: false,

            // User-specific vesting data
            userHasVesting: userHasVesting,
            userScheduleCount: userScheduleCount ? Number(userScheduleCount) : 0,
            userTotalVested: "0",
            userReleased: "0",
            userReleasable: "0",
            userLocked: "0",
            userReleasePercentage: "0",

            // Calculated insights
            isFullyVested: releasePercentage >= 100,
            averageVestingPerSchedule: Number(totalSchedules || 0) > 0 ?
                totalVestingAmount / Number(totalSchedules) : 0,
            averageVestingPerBeneficiary: beneficiaryCount > 0 ?
                totalVestingAmount / beneficiaryCount : 0,
            pendingReleaseValue: totalRemainingAmount,
        },
        isLoading: false,
        error: null,
    };
}

// Hook to get detailed info for a specific beneficiary
export function useBeneficiaryVesting(beneficiaryAddress?: string) {
    const memerVestingContract = (deployedContracts as any)?.memerVesting;

    const { data: scheduleCount } = useReadContract({
        address: memerVestingContract?.address as `0x${string}`,
        abi: memerVestingContract?.abi,
        functionName: "getVestingSchedulesCount",
        args: beneficiaryAddress ? [beneficiaryAddress] : undefined,
        query: {
            enabled: !!beneficiaryAddress && !!memerVestingContract,
        },
    });

    return {
        scheduleCount: scheduleCount ? Number(scheduleCount) : 0,
        hasVesting: scheduleCount ? Number(scheduleCount) > 0 : false,
    };
}
