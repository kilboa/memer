import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useCharityData() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const charityRegistryContract = (deployedContracts as any)[targetNetwork.id]?.charityRegistry;
    const charityVaultContract = (deployedContracts as any)[targetNetwork.id]?.memerCharityVault;

    // Get total number of approved charities
    const { data: charityCount, isLoading: countLoading } = useReadContract({
        address: charityRegistryContract?.address as `0x${string}`,
        abi: charityRegistryContract?.abi,
        functionName: "getCharityCount",
        query: {
            enabled: !!charityRegistryContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get charity categories
    const { data: categories, isLoading: categoriesLoading } = useReadContract({
        address: charityRegistryContract?.address as `0x${string}`,
        abi: charityRegistryContract?.abi,
        functionName: "getCategories",
        query: {
            enabled: !!charityRegistryContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get total donations received by all charities
    const { data: totalDonationsReceived, isLoading: totalDonationsLoading } = useReadContract({
        address: charityVaultContract?.address as `0x${string}`,
        abi: charityVaultContract?.abi,
        functionName: "getTotalDonationsReceived",
        query: {
            enabled: !!charityVaultContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get total donations distributed
    const { data: totalDonationsDistributed, isLoading: totalDistributedLoading } = useReadContract({
        address: charityVaultContract?.address as `0x${string}`,
        abi: charityVaultContract?.abi,
        functionName: "getTotalDonationsDistributed",
        query: {
            enabled: !!charityVaultContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get user's total donations (if connected)
    const { data: userDonations, isLoading: userDonationsLoading } = useReadContract({
        address: charityVaultContract?.address as `0x${string}`,
        abi: charityVaultContract?.abi,
        functionName: "getUserTotalDonations",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!charityVaultContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get user's charity count (if connected)
    const { data: userCharityCount, isLoading: userCharityCountLoading } = useReadContract({
        address: charityVaultContract?.address as `0x${string}`,
        abi: charityVaultContract?.abi,
        functionName: "getUserCharityCount",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!charityVaultContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const isLoading = countLoading || categoriesLoading || totalDonationsLoading ||
        totalDistributedLoading || userDonationsLoading || userCharityCountLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // Calculate impact metrics
    const totalReceived = totalDonationsReceived ? Number(formatUnits(totalDonationsReceived as unknown as bigint, 18)) : 0;
    const totalDistributed = totalDonationsDistributed ? Number(formatUnits(totalDonationsDistributed as unknown as bigint, 18)) : 0;
    const userTotal = userDonations ? Number(formatUnits(userDonations as unknown as bigint, 18)) : 0;
    const distributionRate = totalReceived > 0 ? (totalDistributed / totalReceived) * 100 : 0;

    return {
        data: {
            // Global charity statistics
            totalCharities: Number(charityCount || 0),
            categories: categories as string[] || [],
            totalDonationsReceived: formatUnits((totalDonationsReceived as unknown as bigint) || BigInt(0), 18),
            totalDonationsDistributed: formatUnits((totalDonationsDistributed as unknown as bigint) || BigInt(0), 18),
            totalReceivedFormatted: totalReceived.toLocaleString(),
            totalDistributedFormatted: totalDistributed.toLocaleString(),
            distributionRate: distributionRate.toFixed(1),

            // User-specific data (if connected)
            userTotalDonations: formatUnits((userDonations as unknown as bigint) || BigInt(0), 18),
            userTotalFormatted: userTotal.toLocaleString(),
            userCharityCount: Number(userCharityCount || 0),
            userImpactPercentage: totalReceived > 0 ? ((userTotal / totalReceived) * 100).toFixed(3) : "0",

            // Calculated metrics
            averageDonationPerCharity: Number(charityCount || 0) > 0 ? totalReceived / Number(charityCount) : 0,
            pendingDistribution: totalReceived - totalDistributed,
            pendingDistributionFormatted: (totalReceived - totalDistributed).toLocaleString(),
        },
        isLoading: false,
        error: null,
    };
}
