import { useAccount, useReadContract } from "wagmi";
import { parseUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function usePreviewTierAfterTransaction(amountUSD?: string, direction: "buy" | "sell" = "buy") {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    // Convert signed amount: positive for buying, negative for selling
    const signedAmount = amountUSD && parseFloat(amountUSD) > 0
        ? (direction === "buy"
            ? parseUnits(amountUSD, 18)
            : parseUnits(amountUSD, 18) * BigInt(-1))
        : BigInt(0);

    const { data: previewData, isLoading, error } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "previewTierAfterTransaction",
        args: address && signedAmount !== BigInt(0) ? [address, signedAmount] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract && signedAmount !== BigInt(0),
            refetchInterval: 10000, // 10 seconds for simulation
        },
    });

    if (!address || !amountUSD || parseFloat(amountUSD) <= 0) {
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

    // previewTierAfterTransaction returns (uint8 newTier, uint256 graduationScore, uint256 daysUntilNextTier)
    if (!previewData || !Array.isArray(previewData) || previewData.length < 3) {
        return {
            data: null,
            isLoading: false,
            error: new Error("Invalid preview data"),
        };
    }

    const [newTier, graduationScore, daysUntilNextTier] = previewData;

    const getTierName = (tier: number) => {
        switch (tier) {
            case 0: return "Retail";
            case 1: return "Verified";
            case 2: return "Institutional";
            default: return `Tier ${tier}`;
        }
    };

    const getTierIcon = (tier: number) => {
        switch (tier) {
            case 0: return "🛒";
            case 1: return "💼";
            case 2: return "🏯";
            default: return "🛒";
        }
    };

    return {
        data: {
            newTier: Number(newTier),
            newTierName: getTierName(Number(newTier)),
            newTierIcon: getTierIcon(Number(newTier)),
            graduationScore: Number(graduationScore),
            daysUntilNextTier: Number(daysUntilNextTier),
            amountUSD: parseFloat(amountUSD),
            direction,
            signedAmount: signedAmount.toString(),
        },
        isLoading: false,
        error: null,
    };
}
