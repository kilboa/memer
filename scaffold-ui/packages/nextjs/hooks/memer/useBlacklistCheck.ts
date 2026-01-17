import { useReadContract } from "wagmi";
import { isAddress } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";

export function useBlacklistCheck(addressToCheck?: string) {
    const memerCoreContract = (deployedContracts as any)?.memerCore;

    const isValidAddress = addressToCheck && isAddress(addressToCheck);

    const { data: isBlacklistedData, isLoading, error } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "isBlacklisted",
        args: isValidAddress ? [addressToCheck] : undefined,
        query: {
            enabled: !!memerCoreContract && !!isValidAddress,
            refetchInterval: 15000, // 15 seconds
        },
    });

    return {
        isBlacklisted: isBlacklistedData as boolean | undefined,
        isLoading,
        error,
        isValidAddress,
    };
}
