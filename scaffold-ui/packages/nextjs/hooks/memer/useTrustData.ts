import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useTrustData() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const multiSigFactoryContract = (deployedContracts as any)[targetNetwork.id]?.multiSigFactory;
    const lpTokenLockerContract = (deployedContracts as any)[targetNetwork.id]?.lpTokenLocker;
    const timelockControllerContract = (deployedContracts as any)[targetNetwork.id]?.multiSigTimelockController;

    // Get total number of deployed multisig wallets
    const { data: totalMultiSigs, isLoading: multiSigCountLoading } = useReadContract({
        address: multiSigFactoryContract?.address as `0x${string}`,
        abi: multiSigFactoryContract?.abi,
        functionName: "getWalletCount",
        query: {
            enabled: !!multiSigFactoryContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get LP token lock information
    const { data: lpLockInfo, isLoading: lpLockLoading } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getLockInfo",
        query: {
            enabled: !!lpTokenLockerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get LP lock end time
    const { data: lpLockEndTime, isLoading: lpLockEndLoading } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getLockEndTime",
        query: {
            enabled: !!lpTokenLockerContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get remaining time until LP unlock
    const { data: lpTimeRemaining, isLoading: lpTimeLoading } = useReadContract({
        address: lpTokenLockerContract?.address as `0x${string}`,
        abi: lpTokenLockerContract?.abi,
        functionName: "getRemainingTimeUntilUnlock",
        query: {
            enabled: !!lpTokenLockerContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get timelock minimum delay
    const { data: timelockDelay, isLoading: timelockDelayLoading } = useReadContract({
        address: timelockControllerContract?.address as `0x${string}`,
        abi: timelockControllerContract?.abi,
        functionName: "getMinDelay",
        query: {
            enabled: !!timelockControllerContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get pending operations count
    const { data: pendingOpsCount, isLoading: pendingOpsLoading } = useReadContract({
        address: timelockControllerContract?.address as `0x${string}`,
        abi: timelockControllerContract?.abi,
        functionName: "getPendingOperationsCount",
        query: {
            enabled: !!timelockControllerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const isLoading = multiSigCountLoading || lpLockLoading || lpLockEndLoading ||
        lpTimeLoading || timelockDelayLoading || pendingOpsLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // Parse LP lock information
    const lockInfo = lpLockInfo as any;
    const lockedAmount = lockInfo ? Number(formatUnits(lockInfo.amount as bigint, 18)) : 0;
    const lockEndTime = lpLockEndTime ? Number(lpLockEndTime) : 0;
    const timeRemaining = lpTimeRemaining ? Number(lpTimeRemaining) : 0;

    // Calculate time metrics
    const now = Math.floor(Date.now() / 1000);
    const daysRemaining = Math.ceil(timeRemaining / (24 * 60 * 60));
    const hoursRemaining = Math.ceil(timeRemaining / (60 * 60));
    const isLocked = timeRemaining > 0;

    // Calculate timelock metrics
    const timelockDelaySeconds = timelockDelay ? Number(timelockDelay) : 0;
    const timelockDelayDays = Math.ceil(timelockDelaySeconds / (24 * 60 * 60));

    return {
        data: {
            // MultiSig information
            totalMultiSigWallets: Number(totalMultiSigs || 0),
            multiSigSecurityLevel: Number(totalMultiSigs || 0) > 0 ? "Active" : "Inactive",

            // LP Token Locking
            lpTokensLocked: lockedAmount > 0,
            lockedAmount: formatUnits((lockInfo?.amount as bigint) || BigInt(0), 18),
            lockedAmountFormatted: lockedAmount.toLocaleString(),
            lockEndTime: lockEndTime,
            lockEndDate: lockEndTime > 0 ? new Date(lockEndTime * 1000).toLocaleDateString() : "N/A",
            timeUntilUnlock: timeRemaining,
            daysUntilUnlock: daysRemaining,
            hoursUntilUnlock: hoursRemaining,
            isCurrentlyLocked: isLocked,
            lockStatus: isLocked ? "Locked" : "Unlocked",

            // Timelock Controller
            timelockMinDelay: timelockDelaySeconds,
            timelockDelayDays: timelockDelayDays,
            timelockDelayFormatted: `${timelockDelayDays} days`,
            pendingOperations: Number(pendingOpsCount || 0),
            hasPendingOperations: Number(pendingOpsCount || 0) > 0,

            // Security metrics
            securityScore: calculateSecurityScore(
                Number(totalMultiSigs || 0),
                isLocked,
                timelockDelayDays,
                Number(pendingOpsCount || 0)
            ),
            trustLevel: getTrustLevel(
                Number(totalMultiSigs || 0),
                isLocked,
                timelockDelayDays
            ),

            // Calculated insights
            liquiditySecured: isLocked,
            governanceProtected: timelockDelayDays > 0,
            multiSigProtected: Number(totalMultiSigs || 0) > 0,
            overallTrustRating: getOverallTrustRating(
                Number(totalMultiSigs || 0),
                isLocked,
                timelockDelayDays
            ),
        },
        isLoading: false,
        error: null,
    };
}

// Helper functions for trust calculations
function calculateSecurityScore(
    multiSigCount: number,
    lpLocked: boolean,
    timelockDays: number,
    pendingOps: number
): number {
    let score = 0;

    // MultiSig protection (0-30 points)
    if (multiSigCount > 0) score += Math.min(multiSigCount * 10, 30);

    // LP locking (0-40 points)
    if (lpLocked) score += 40;

    // Timelock protection (0-30 points)
    if (timelockDays > 0) score += Math.min(timelockDays * 5, 30);

    // Penalty for too many pending operations
    if (pendingOps > 5) score -= 10;

    return Math.max(0, Math.min(100, score));
}

function getTrustLevel(
    multiSigCount: number,
    lpLocked: boolean,
    timelockDays: number
): string {
    const score = calculateSecurityScore(multiSigCount, lpLocked, timelockDays, 0);

    if (score >= 80) return "Very High";
    if (score >= 60) return "High";
    if (score >= 40) return "Medium";
    if (score >= 20) return "Low";
    return "Very Low";
}

function getOverallTrustRating(
    multiSigCount: number,
    lpLocked: boolean,
    timelockDays: number
): string {
    const hasMultiSig = multiSigCount > 0;
    const hasTimelock = timelockDays > 0;

    if (hasMultiSig && lpLocked && hasTimelock) return "Excellent";
    if ((hasMultiSig && lpLocked) || (lpLocked && hasTimelock)) return "Good";
    if (hasMultiSig || lpLocked || hasTimelock) return "Fair";
    return "Poor";
}
