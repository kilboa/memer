import { useAccount, useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useLastTransactionTime() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    const { data: lastTransactionTime, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getLastTransactionTime",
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

    // getLastTransactionTime returns uint256 (Unix timestamp in seconds)
    const timestamp = lastTransactionTime ? Number(lastTransactionTime) : 0;

    // Format as proper date (not fractional)
    const formatTimeAgo = (timestamp: number) => {
        if (timestamp === 0) return "Never";

        const now = Math.floor(Date.now() / 1000);
        const diff = now - timestamp;

        if (diff < 60) return "Just now";
        if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
        if (diff < 86400) return `${Math.floor(diff / 3600)}h ago`;
        if (diff < 604800) return `${Math.floor(diff / 86400)}d ago`;
        return `${Math.floor(diff / 604800)}w ago`;
    };

    const formatDate = (timestamp: number) => {
        if (timestamp === 0) return "No transactions yet";
        // Format as proper date, not fractional seconds
        return new Date(timestamp * 1000).toLocaleString();
    };

    return {
        data: {
            timestamp,
            timeAgo: formatTimeAgo(timestamp),
            fullDate: formatDate(timestamp),
            hasTraded: timestamp > 0,
        },
        isLoading: false,
        error: null,
    };
}
