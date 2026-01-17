import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useDonationMatching() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const donationMatcherContract = (deployedContracts as any)[targetNetwork.id]?.memerDonationMatcher;

    // Get current matching configuration
    const { data: matchingConfig, isLoading: configLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getMatchingConfig",
        query: {
            enabled: !!donationMatcherContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get total matching pool available
    const { data: matchingPoolBalance, isLoading: poolLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getMatchingPoolBalance",
        query: {
            enabled: !!donationMatcherContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get total matched donations distributed
    const { data: totalMatched, isLoading: totalMatchedLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getTotalMatchedDistributed",
        query: {
            enabled: !!donationMatcherContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get user's pending donations (if connected)
    const { data: userPendingDonations, isLoading: pendingLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getUserPendingDonations",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!donationMatcherContract,
            refetchInterval: 60000, // 1 minute
        },
    });

    // Get user's total matched received (if connected)
    const { data: userMatchedReceived, isLoading: matchedReceivedLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getUserMatchedReceived",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!donationMatcherContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get current matching round info
    const { data: currentRound, isLoading: roundLoading } = useReadContract({
        address: donationMatcherContract?.address as `0x${string}`,
        abi: donationMatcherContract?.abi,
        functionName: "getCurrentRound",
        query: {
            enabled: !!donationMatcherContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    const isLoading = configLoading || poolLoading || totalMatchedLoading ||
        pendingLoading || matchedReceivedLoading || roundLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // Parse matching configuration
    const config = matchingConfig as any;
    const matchingRate = config ? Number(config.matchingPercentage) : 0;
    const maxMatchPerDonation = config ? Number(formatUnits(config.maxMatchPerDonation as bigint, 18)) : 0;
    const roundDuration = config ? Number(config.roundDurationDays) : 0;

    // Calculate metrics
    const poolBalance = matchingPoolBalance ? Number(formatUnits(matchingPoolBalance as unknown as bigint, 18)) : 0;
    const totalMatchedAmount = totalMatched ? Number(formatUnits(totalMatched as unknown as bigint, 18)) : 0;
    const userPending = userPendingDonations ? Number(formatUnits(userPendingDonations as unknown as bigint, 18)) : 0;
    const userMatched = userMatchedReceived ? Number(formatUnits(userMatchedReceived as unknown as bigint, 18)) : 0;

    // Calculate potential matching for user's pending donations
    const potentialMatch = Math.min(userPending * (matchingRate / 100), maxMatchPerDonation);

    // Parse current round info
    const round = currentRound as any;
    const roundNumber = round ? Number(round.roundNumber) : 0;
    const roundStartTime = round ? Number(round.startTime) : 0;
    const roundEndTime = round ? Number(round.endTime) : 0;
    const now = Math.floor(Date.now() / 1000);
    const roundTimeRemaining = Math.max(0, roundEndTime - now);

    return {
        data: {
            // Matching configuration
            matchingRate: matchingRate,
            maxMatchPerDonation: maxMatchPerDonation.toLocaleString(),
            roundDuration: roundDuration,

            // Pool statistics
            matchingPoolBalance: formatUnits((matchingPoolBalance as unknown as bigint) || BigInt(0), 18),
            poolBalanceFormatted: poolBalance.toLocaleString(),
            totalMatchedDistributed: formatUnits((totalMatched as unknown as bigint) || BigInt(0), 18),
            totalMatchedFormatted: totalMatchedAmount.toLocaleString(),
            poolUtilization: poolBalance > 0 ? ((totalMatchedAmount / poolBalance) * 100).toFixed(1) : "0",

            // User-specific data (if connected)
            userPendingDonations: formatUnits((userPendingDonations as unknown as bigint) || BigInt(0), 18),
            userPendingFormatted: userPending.toLocaleString(),
            userMatchedReceived: formatUnits((userMatchedReceived as unknown as bigint) || BigInt(0), 18),
            userMatchedFormatted: userMatched.toLocaleString(),
            potentialMatch: potentialMatch.toFixed(2),
            potentialMatchFormatted: potentialMatch.toLocaleString(),

            // Current round information
            currentRoundNumber: roundNumber,
            roundStartTime: roundStartTime,
            roundEndTime: roundEndTime,
            roundTimeRemaining: roundTimeRemaining,
            roundActive: now >= roundStartTime && now <= roundEndTime,
            daysRemaining: Math.ceil(roundTimeRemaining / (24 * 60 * 60)),
            hoursRemaining: Math.ceil(roundTimeRemaining / (60 * 60)),

            // Calculated insights
            averageMatchPercentage: poolBalance > 0 && totalMatchedAmount > 0 ?
                ((totalMatchedAmount / poolBalance) * 100).toFixed(1) : "0",
            estimatedRoundsRemaining: poolBalance > 0 && totalMatchedAmount > 0 ?
                Math.floor(poolBalance / (totalMatchedAmount / roundNumber || 1)) : 0,
        },
        isLoading: false,
        error: null,
    };
}

// Helper function to calculate donation matching preview
export function calculateDonationMatch(
    donationAmount: number,
    matchingRate: number,
    maxMatchPerDonation: number
): {
    matchAmount: number;
    effectiveRate: number;
    totalImpact: number;
} {
    const potentialMatch = donationAmount * (matchingRate / 100);
    const actualMatch = Math.min(potentialMatch, maxMatchPerDonation);
    const effectiveRate = donationAmount > 0 ? (actualMatch / donationAmount) * 100 : 0;
    const totalImpact = donationAmount + actualMatch;

    return {
        matchAmount: actualMatch,
        effectiveRate: effectiveRate,
        totalImpact: totalImpact,
    };
}
