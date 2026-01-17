import { useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";

export function useSecurityGetters() {
    // Get contract references
    const memerCoreContract = (deployedContracts as any)?.memerCore;
    const memerFeaturesContract = (deployedContracts as any)?.memerFeatures;

    // MemerCore: name()
    const { data: nameData, isLoading: nameLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "name",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerCore: symbol()
    const { data: symbolData, isLoading: symbolLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "symbol",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerCore: totalSupply()
    const { data: totalSupplyData, isLoading: totalSupplyLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "totalSupply",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerCore: owner()
    const { data: ownerData, isLoading: ownerLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "owner",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerCore: controller()
    const { data: controllerData, isLoading: controllerLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "controller",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerCore: paused()
    const { data: pausedData, isLoading: pausedLoading } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "paused",
        query: {
            enabled: !!memerCoreContract,
            refetchInterval: 30000,
        },
    });

    // MemerFeatures: isCharityEnabled()
    const { data: charityEnabledData, isLoading: charityEnabledLoading } = useReadContract({
        address: memerFeaturesContract?.address as `0x${string}`,
        abi: memerFeaturesContract?.abi,
        functionName: "isCharityEnabled",
        query: {
            enabled: !!memerFeaturesContract,
            refetchInterval: 30000,
        },
    });

    // MemerFeatures: isTradingEnabled()
    const { data: tradingEnabledData, isLoading: tradingEnabledLoading } = useReadContract({
        address: memerFeaturesContract?.address as `0x${string}`,
        abi: memerFeaturesContract?.abi,
        functionName: "isTradingEnabled",
        query: {
            enabled: !!memerFeaturesContract,
            refetchInterval: 30000,
        },
    });

    // MemerFeatures: isCharitySystemActive()
    const { data: charitySystemActiveData, isLoading: charitySystemActiveLoading } = useReadContract({
        address: memerFeaturesContract?.address as `0x${string}`,
        abi: memerFeaturesContract?.abi,
        functionName: "isCharitySystemActive",
        query: {
            enabled: !!memerFeaturesContract,
            refetchInterval: 30000,
        },
    });

    const isLoading =
        nameLoading ||
        symbolLoading ||
        totalSupplyLoading ||
        ownerLoading ||
        controllerLoading ||
        pausedLoading ||
        charityEnabledLoading ||
        tradingEnabledLoading ||
        charitySystemActiveLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // Format total supply (convert from wei to tokens)
    const formattedTotalSupply = totalSupplyData
        ? formatUnits(totalSupplyData as bigint, 18)
        : "0";

    return {
        data: {
            name: (nameData as string) || "MEMER",
            symbol: (symbolData as string) || "MEMER",
            totalSupply: formattedTotalSupply,
            owner: (ownerData as string) || "",
            controller: (controllerData as string) || "",
            paused: (pausedData as boolean) || false,
            isCharityEnabled: (charityEnabledData as boolean) || false,
            isTradingEnabled: (tradingEnabledData as boolean) || false,
            isCharitySystemActive: (charitySystemActiveData as boolean) || false,
        },
        isLoading: false,
        error: null,
    };
}
