import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useWalletTierInfo() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    // FIX: deployedContracts is already filtered by chain, access directly
    const memerUSDTierManagerContract = (deployedContracts as any)?.memerUSDTierManager;

    // Helper function for safe BigInt conversion
    const safeBigInt = (value: any): bigint => {
        if (typeof value === 'bigint') return value;
        if (typeof value === 'string') return BigInt(value);
        if (typeof value === 'number') return BigInt(value);
        return BigInt(0);
    };

    // FIX: getWalletTierInfo was removed to reduce contract size
    // Now using separate calls: getTierInfo, getProgressInfo, getCurrentTierLimits
    const { data: tierInfoRaw, isLoading: isLoadingTier, error: tierError } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getTierInfo",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes - reduced from 30s due to multiple calls
        },
    });

    const { data: progressInfoRaw, isLoading: isLoadingProgress, error: progressError } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getProgressInfo",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const { data: limitsInfoRaw, isLoading: isLoadingLimits, error: limitsError } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCurrentTierLimits",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get pricing information
    const { data: memerUsdPriceRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const { data: ethUsdPriceRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const { data: defaultPoolRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getDefaultPool",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // CRITICAL FIX: getDailyUsage returns the ACTUAL used amount
    const { data: dailyUsageRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getDailyUsage",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get real-time cooldown
    const { data: cooldownRemainingRaw } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getCooldownRemaining",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerUSDTierManagerContract,
            refetchInterval: 30000, // 30 seconds for cooldown countdown (keep more frequent)
        },
    });

    // Get ETH/USD Price Feed Address
    const { data: priceFeedAddress } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPriceFeedAddress",
        query: {
            enabled: !!memerUSDTierManagerContract,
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

    // Aggregate loading and error states
    const isLoading = isLoadingTier || isLoadingProgress || isLoadingLimits;
    const error = tierError || progressError || limitsError;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    if (error) {
        console.error("❌ HOOK ERROR:", error);
        return {
            data: null,
            isLoading: false,
            error,
        };
    }

    // Validate that we have the required data
    if (!tierInfoRaw || !progressInfoRaw || !limitsInfoRaw) {
        return {
            data: {
                tierInfo: {
                    currentTier: 0,
                    maxTierAchieved: 0,
                    timeInCurrentTier: 0,
                    tierName: "R",
                    contiguousHoldingStart: 0,
                },
                progressInfo: {
                    currentScore: 0,
                    nextTierThreshold: 250,
                    daysHeld: 0,
                    currentBalanceUSD: "0.00",
                    dailyScoreIncrease: 0, // Fixed: should be number, not string
                    estimatedDaysToNextTier: 0,
                },
                limitsInfo: {
                    maxTradeUSD: "50.00",
                    maxDailyUSD: "250.00",
                    usedDailyUSD: "0.00",
                    cooldownRemaining: 0,
                    globalLimitUSD: "0.00",
                },
                pricingInfo: {
                    memerUsdPrice: "0.00",
                    ethUsdPrice: "0.00",
                    lastPriceUpdate: 0,
                    poolAddress: "0x0000000000000000000000000000000000000000",
                },
            },
            isLoading: false,
            error: null,
        };
    }

    // Parse tierInfo struct - cast to any to handle struct or array format
    const tierInfoData = tierInfoRaw as any;
    const tierInfo = {
        currentTier: Number(tierInfoData?.currentTier ?? tierInfoData?.[0] ?? 0),
        maxTierAchieved: Number(tierInfoData?.maxTierAchieved ?? tierInfoData?.[1] ?? 0),
        timeInCurrentTier: Number(tierInfoData?.timeInCurrentTier ?? tierInfoData?.[2] ?? 0), // DURATION in seconds
        tierName: tierInfoData?.tierName ?? tierInfoData?.[3] ?? "R",
        contiguousHoldingStart: Number(tierInfoData?.contiguousHoldingStart ?? tierInfoData?.[4] ?? 0), // TIMESTAMP
    };

    // Format timestamps vs durations correctly
    const formatTimestamp = (timestamp: number) => {
        if (timestamp === 0) return "Never";
        return new Date(timestamp * 1000).toLocaleString();
    };

    const formatDuration = (seconds: number) => {
        if (seconds === 0) return "0 seconds";
        const days = Math.floor(seconds / (24 * 60 * 60));
        const hours = Math.floor((seconds % (24 * 60 * 60)) / (60 * 60));
        const mins = Math.floor((seconds % 3600) / 60);
        const secs = seconds % 60;

        if (days > 0) return `${days}d ${hours}h ${mins}m`;
        if (hours > 0) return `${hours}h ${mins}m ${secs}s`;
        if (mins > 0) return `${mins}m ${secs}s`;
        return `${secs}s`;
    };

    // Parse progressInfo struct - cast to any to handle struct or array format
    // CRITICAL FIX: Scores are integers (0-250 range), NOT 18-decimal values
    // For max tier users, show the threshold they ACHIEVED to reach current tier
    const progressInfoData = progressInfoRaw as any;
    const nextThresholdRaw = progressInfoData?.nextTierThreshold ?? progressInfoData?.[1] ?? 0;
    const rawNextThreshold = Number(nextThresholdRaw);

    // For max tier users (Institutional), show the threshold they achieved (1250)
    // instead of 0 (which means no next tier exists)
    const nextThreshold = rawNextThreshold === 0 && tierInfo.currentTier === 2
        ? 1250 // Threshold to reach Institutional
        : rawNextThreshold;

    const progressInfo = {
        currentScore: Number(progressInfoData?.currentScore ?? progressInfoData?.[0] ?? 0),
        nextTierThreshold: nextThreshold, // 0 for max tier users
        daysHeld: Number(progressInfoData?.daysHeld ?? progressInfoData?.[2] ?? 0),
        currentBalanceUSD: formatUnits(BigInt(progressInfoData?.currentBalanceUSD ?? progressInfoData?.[3] ?? 0), 18),
        dailyScoreIncrease: Number(progressInfoData?.dailyScoreIncrease ?? progressInfoData?.[4] ?? 0),
        estimatedDaysToNextTier: Number(progressInfoData?.estimatedDaysToNextTier ?? progressInfoData?.[5] ?? 0),
    };

    // Parse limitsInfo - getCurrentTierLimits returns 5 separate values (not a struct!)
    // Returns: (maxTradeUSD, maxDailyUSD, usedDailyUSD, cooldownRemaining, globalLimitUSD)
    const limitsArray = Array.isArray(limitsInfoRaw) ? limitsInfoRaw : [limitsInfoRaw];
    const limitsInfo = {
        maxTradeUSD: formatUnits(safeBigInt(limitsArray[0] || 0), 18),
        maxDailyUSD: formatUnits(safeBigInt(limitsArray[1] || 0), 18),
        usedDailyUSD: formatUnits(safeBigInt(limitsArray[2] || 0), 18),
        cooldownRemaining: Number(limitsArray[3] || 0),
        globalLimitUSD: formatUnits(safeBigInt(limitsArray[4] || 0), 18),
    };

    // Parse pricingInfo from separate calls
    const pricingInfo = {
        memerUsdPrice: formatUnits(safeBigInt(memerUsdPriceRaw || 0), 18),
        ethUsdPrice: formatUnits(safeBigInt(ethUsdPriceRaw || 0), 18),
        lastPriceUpdate: Math.floor(Date.now() / 1000), // Current timestamp
        poolAddress: (defaultPoolRaw as string) || "0x0000000000000000000000000000000000000000",
    };

    // FIX: Use getDailyUsage instead of limitsInfo.usedDailyUSD
    const actualUsedDailyUSD = dailyUsageRaw ? formatUnits(safeBigInt(dailyUsageRaw), 18) : limitsInfo.usedDailyUSD;

    // FIX: Use real-time cooldown from getCooldownRemaining() instead of stale limitsInfo.cooldownRemaining
    const actualCooldownSeconds = cooldownRemainingRaw
        ? (typeof cooldownRemainingRaw === 'bigint' ? Number(cooldownRemainingRaw) : Number(cooldownRemainingRaw))
        : limitsInfo.cooldownRemaining;

    // Calculate derived values using ACTUAL daily usage and REAL-TIME cooldown
    const dailyUsagePercentage = limitsInfo.maxDailyUSD !== "0.00"
        ? Math.min((Number(actualUsedDailyUSD) / Number(limitsInfo.maxDailyUSD)) * 100, 100)
        : 0;

    const canTrade = actualCooldownSeconds === 0;

    // Calculate MEMER/ETH price from USD prices
    const memerEthPrice = parseFloat(pricingInfo.ethUsdPrice) > 0
        ? parseFloat(pricingInfo.memerUsdPrice) / parseFloat(pricingInfo.ethUsdPrice)
        : 0;

    // Get tier display info
    const getTierName = (tier: number) => {
        switch (tier) {
            case 0: return "🛒 Retail";
            case 1: return "💼 Verified";
            case 2: return "🏯 Institutional";
            default: return "🛒 Retail";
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
            // Raw struct data
            tierInfo,
            progressInfo,
            limitsInfo: {
                ...limitsInfo,
                cooldownRemaining: actualCooldownSeconds,  // Override with real-time cooldown
            },
            pricingInfo,

            // Derived/computed values
            dailyUsagePercentage,
            canTrade,
            tierName: getTierName(tierInfo.currentTier),
            tierIcon: getTierIcon(tierInfo.currentTier),

            // Formatted display values
            formattedMaxTradeUSD: `$${parseFloat(limitsInfo.maxTradeUSD).toLocaleString()}`,
            formattedMaxDailyUSD: `$${parseFloat(limitsInfo.maxDailyUSD).toLocaleString()}`,
            formattedUsedDailyUSD: `$${parseFloat(actualUsedDailyUSD).toLocaleString()}`,  // FIX: Use actual daily usage
            formattedMemerPrice: `$${parseFloat(pricingInfo.memerUsdPrice).toFixed(8)}`,  // FIX: More significant digits
            formattedMemerEthPrice: `${memerEthPrice.toFixed(12)} ETH`,  // MEMER price in ETH
            formattedEthPrice: `$${parseFloat(pricingInfo.ethUsdPrice).toLocaleString()}`,
            actualUsedDailyUSD,  // Expose raw value for calculations
            actualCooldownSeconds,  // Expose real-time cooldown
            priceFeedAddress: priceFeedAddress as string || "0x0000000000000000000000000000000000000000",  // ETH/USD Price Feed Address
        },
        isLoading: false,
        error: null,
    };
}
