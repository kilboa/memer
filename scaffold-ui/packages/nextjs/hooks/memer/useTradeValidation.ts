import { useState } from "react";
import { useAccount, useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";
import { parseUnits, formatUnits } from "viem";

export function useTradeValidation() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const [tradeAmount, setTradeAmount] = useState("0");
    const [direction, setDirection] = useState<"buy" | "sell">("buy");
    const [currency, setCurrency] = useState<"USD" | "ETH">("USD");

    const memerUSDTierManagerContract = (deployedContracts as any).memerUSDTierManager;
    const memerCoreContract = (deployedContracts as any).memerCore;
    const memerFeaturesContract = (deployedContracts as any).memerFeatures;

    // Get user's MEMER balance
    const { data: userMemerBalance } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "balanceOf",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerCoreContract,
            refetchInterval: 10000,
        },
    } as any);

    // Get max wallet amount from MemerFeatures
    const { data: transferLimits } = useReadContract({
        address: memerFeaturesContract?.address as `0x${string}`,
        abi: memerFeaturesContract?.abi,
        functionName: "getTransferLimits",
        query: {
            enabled: !!memerFeaturesContract,
            refetchInterval: 30000,
        },
    } as any);

    // Get ETH price for conversion
    const { data: ethPrice } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Convert input to USD
    const ethPriceNum = ethPrice ? parseFloat(formatUnits(ethPrice as any, 18)) : 0;
    const tradeAmountNum = parseFloat(tradeAmount) || 0;
    const usdAmount = currency === "ETH" ? tradeAmountNum * ethPriceNum : tradeAmountNum;

    // Convert trade amount to wei (18 decimals for USD)
    const usdAmountWei = usdAmount ? parseUnits(usdAmount.toString(), 18) : BigInt(0);

    // For tier preview: positive for buy, negative for sell
    const signedAmount = direction === "buy" ? usdAmountWei : -usdAmountWei;

    // Validate daily limit
    const { data: dailyLimitValid } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "validateDailyLimit",
        args: address && usdAmountWei > BigInt(0) ? [address, usdAmountWei] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract && usdAmountWei > BigInt(0),
            refetchInterval: 10000, // 10 seconds
        },
    } as any);

    // Validate cooldown
    const { data: cooldownValid } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "validateCooldown",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 5000, // 5 seconds for real-time cooldown
        },
    } as any);

    // Get current tier limits and usage
    const { data: tierLimits } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCurrentTierLimits",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Get cooldown remaining
    const { data: cooldownRemaining } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCooldownRemaining",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 5000,
        },
    } as any);

    // Preview tier after transaction
    const { data: tierPreview } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "previewTierAfterTransaction",
        args: address && signedAmount !== BigInt(0) ? [address, signedAmount] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract && signedAmount !== BigInt(0),
            refetchInterval: 30000,
        },
    } as any);

    // Get current tier
    const { data: userTier } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getUserTier",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Parse tier limits
    const limits = tierLimits as any;
    const maxTradeUSD = limits ? formatUnits(limits[0], 18) : "0";
    const maxDailyUSD = limits ? formatUnits(limits[1], 18) : "0";
    const usedDailyUSD = limits ? formatUnits(limits[2], 18) : "0";
    const globalLimitUSD = limits ? formatUnits(limits[4], 18) : "0";
    const cooldownSeconds = cooldownRemaining ? Number(cooldownRemaining) : 0;

    // Parse tier preview
    const preview = tierPreview as any;
    const currentTier = userTier !== undefined ? Number(userTier) : 0;
    const newTier = preview !== undefined ? Number(preview[0]) : currentTier;
    const newScore = preview !== undefined ? Number(preview[1]) : 0;

    const getTierName = (tier: number) => {
        switch (tier) {
            case 0: return "🛒 Retail";
            case 1: return "💼 Verified";
            case 2: return "🏯 Institutional";
            default: return "Unknown";
        }
    };

    // Additional validations
    const maxTradeNum = parseFloat(maxTradeUSD);
    const maxDailyNum = parseFloat(maxDailyUSD);
    const usedDailyNum = parseFloat(usedDailyUSD);
    const globalLimitNum = parseFloat(globalLimitUSD);

    // Calculate remaining global capacity (maxWalletAmount - current balance)
    const userBalanceInTokens = userMemerBalance ? parseFloat(formatUnits(userMemerBalance as bigint, 18)) : 0;
    const maxWalletTokens = transferLimits ? parseFloat(formatUnits((transferLimits as any).maxWalletAmount as bigint, 18)) : 0;
    const remainingTokenCapacity = Math.max(0, maxWalletTokens - userBalanceInTokens);

    // Convert remaining capacity to USD using MEMER price
    const memerPriceUSD = globalLimitNum > 0 && maxWalletTokens > 0 ? globalLimitNum / maxWalletTokens : 0;
    const remainingGlobalLimitUSD = remainingTokenCapacity * memerPriceUSD;

    // 1. Check per-trade limit (using USD amount)
    const perTradeLimitValid = usdAmount <= maxTradeNum;

    // 2. Check daily limit (directional, using USD amount)
    let newDailyUsage = usedDailyNum;
    if (direction === "buy") {
        newDailyUsage = usedDailyNum + usdAmount;
    } else {
        newDailyUsage = usedDailyNum - usdAmount;
    }
    const dailyDirectionalValid = Math.abs(newDailyUsage) <= maxDailyNum;

    // 3. Check global limit (only for buys, using USD amount and remaining capacity)
    const globalLimitValid = direction === "sell" || usdAmount <= remainingGlobalLimitUSD;

    // Calculate remaining capacities for buy/sell
    const remainingBuyCapacity = direction === "buy"
        ? Math.max(0, maxDailyNum - newDailyUsage)
        : Math.max(0, maxDailyNum - usedDailyNum);

    const remainingSellCapacity = direction === "sell"
        ? Math.max(0, maxDailyNum - Math.abs(newDailyUsage))
        : Math.max(0, maxDailyNum + usedDailyNum);

    // Combined validation
    const allChecksValid = perTradeLimitValid && dailyDirectionalValid && globalLimitValid && !!dailyLimitValid && !!cooldownValid;

    return {
        // State
        tradeAmount,
        setTradeAmount,
        direction,
        setDirection,
        currency,
        setCurrency,

        // Conversion
        usdAmount: usdAmount.toFixed(2),
        ethPrice: ethPriceNum.toFixed(2),

        // Validation results
        dailyLimitValid: !!dailyLimitValid,
        cooldownValid: !!cooldownValid,
        perTradeLimitValid,
        dailyDirectionalValid,
        globalLimitValid,
        isValid: allChecksValid,

        // Limits
        maxTradeUSD,
        maxDailyUSD,
        usedDailyUSD,
        globalLimitUSD,
        remainingGlobalLimitUSD: remainingGlobalLimitUSD.toFixed(2),
        newDailyUsage: newDailyUsage.toFixed(2),
        remainingDailyUSD: (maxDailyNum - Math.abs(newDailyUsage)).toFixed(2),
        cooldownSeconds,

        // Tier impact
        currentTier,
        newTier,
        newScore,
        tierChanged: newTier !== currentTier,
        currentTierName: getTierName(currentTier),
        newTierName: getTierName(newTier),
    };
}
