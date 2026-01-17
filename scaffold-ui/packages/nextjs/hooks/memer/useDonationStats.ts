import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useDonationStats() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerDonationMatcherContract = (deployedContracts as any)[targetNetwork.id]?.memerDonationMatcher;

    const { data: donationData, isLoading: donationLoading, error: donationError } = useReadContract({
        address: memerDonationMatcherContract?.address as `0x${string}`,
        abi: memerDonationMatcherContract?.abi,
        functionName: "getUserDonations",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerDonationMatcherContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    if (!address) {
        return {
            data: null,
            isLoading: false,
            error: null,
        };
    }

    if (donationLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    if (donationError) {
        return {
            data: null,
            isLoading: false,
            error: donationError,
        };
    }

    // Parse donation data - assuming it returns [totalAmount, charitiesCount, lastDonationTime]
    const totalAmount = donationData && Array.isArray(donationData) && donationData[0]
        ? formatUnits(donationData[0] as unknown as bigint, 18)
        : "0.00";

    const charitiesCount = donationData && Array.isArray(donationData) && donationData[1]
        ? Number(donationData[1])
        : 0;

    const lastDonationTime = donationData && Array.isArray(donationData) && donationData[2]
        ? Number(donationData[2])
        : 0;

    return {
        data: {
            totalDonated: totalAmount,
            charitiesSupported: charitiesCount,
            lastDonation: lastDonationTime,
        },
        isLoading: false,
        error: null,
    };
}
