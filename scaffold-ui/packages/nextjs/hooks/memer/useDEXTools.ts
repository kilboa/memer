"use client";

import { useMemo } from "react";
import { useReadContract, useBalance } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

// DEX Router addresses
const DEX_ROUTERS = {
    UNISWAP: "0x2626664c2603336E57B271c5C0b26F421741e481",
    AERODROME: "0x6Cb442acF35158D5eDa88fe602221b67B400Be3E",
} as const;

export interface PoolData {
    poolAddress: string;
    dexAddress: string;
    poolName: string;
    dexName: string;
    feeRate: string;
    memerBalance: number;
    ethBalance: number;
    memerPriceUSD: number;
    memerPriceETH: number;
    ethPriceUSD: number;
    totalLiquidityUSD: number;
    explorerLink: string;
    tradingLink: string;
    hasLiquidity: boolean;
}

export function useDEXTools() {
    const { targetNetwork } = useTargetNetwork();

    // Get contract references
    const tierManagerContract = (deployedContracts as any).memerUSDTierManager;
    const memerCoreContract = (deployedContracts as any).memerCore;

    // Get pool addresses
    const MEMER_TOKEN = memerCoreContract?.address || "";
    const UNISWAP_LOW = (deployedContracts as any).uniswapLowFeePool?.address || "";
    const UNISWAP_HIGH = (deployedContracts as any).uniswapHighFeePool?.address || "";
    const AERODROME_POOL = (deployedContracts as any).aerodromePool?.address || "";

    // Get ETH/USD price
    const { data: ethPriceData } = useReadContract({
        address: tierManagerContract?.address as `0x${string}`,
        abi: tierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!tierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Get MEMER prices per pool (using new pool-based API)
    const { data: uniswapLowPriceData } = useReadContract({
        address: tierManagerContract?.address as `0x${string}`,
        abi: tierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: [UNISWAP_LOW],
        query: {
            enabled: !!tierManagerContract && !!UNISWAP_LOW,
            refetchInterval: 30000,
        },
    } as any);

    const { data: uniswapHighPriceData } = useReadContract({
        address: tierManagerContract?.address as `0x${string}`,
        abi: tierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: [UNISWAP_HIGH],
        query: {
            enabled: !!tierManagerContract && !!UNISWAP_HIGH,
            refetchInterval: 30000,
        },
    } as any);

    const { data: aerodromePriceData } = useReadContract({
        address: tierManagerContract?.address as `0x${string}`,
        abi: tierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: [AERODROME_POOL],
        query: {
            enabled: !!tierManagerContract && !!AERODROME_POOL,
            refetchInterval: 30000,
        },
    } as any);

    // Get MEMER balances for each pool
    const { data: memerBalanceLow } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "balanceOf",
        args: [UNISWAP_LOW],
        query: {
            enabled: !!memerCoreContract && !!UNISWAP_LOW,
            refetchInterval: 30000,
        },
    } as any);

    const { data: memerBalanceHigh } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "balanceOf",
        args: [UNISWAP_HIGH],
        query: {
            enabled: !!memerCoreContract && !!UNISWAP_HIGH,
            refetchInterval: 30000,
        },
    } as any);

    const { data: memerBalanceAero } = useReadContract({
        address: memerCoreContract?.address as `0x${string}`,
        abi: memerCoreContract?.abi,
        functionName: "balanceOf",
        args: [AERODROME_POOL],
        query: {
            enabled: !!memerCoreContract && !!AERODROME_POOL,
            refetchInterval: 30000,
        },
    } as any);

    // Get WETH contract reference
    const wethContract = (deployedContracts as any).wethAddress;

    // Get WETH balances for each pool
    const { data: wethBalanceLow } = useReadContract({
        address: wethContract?.address as `0x${string}`,
        abi: wethContract?.abi,
        functionName: "balanceOf",
        args: [UNISWAP_LOW],
        query: {
            enabled: !!wethContract && !!UNISWAP_LOW,
            refetchInterval: 30000,
        },
    } as any);

    const { data: wethBalanceHigh } = useReadContract({
        address: wethContract?.address as `0x${string}`,
        abi: wethContract?.abi,
        functionName: "balanceOf",
        args: [UNISWAP_HIGH],
        query: {
            enabled: !!wethContract && !!UNISWAP_HIGH,
            refetchInterval: 30000,
        },
    } as any);

    const { data: wethBalanceAero } = useReadContract({
        address: wethContract?.address as `0x${string}`,
        abi: wethContract?.abi,
        functionName: "balanceOf",
        args: [AERODROME_POOL],
        query: {
            enabled: !!wethContract && !!AERODROME_POOL,
            refetchInterval: 30000,
        },
    } as any);

    // Process data
    const pools: PoolData[] = useMemo(() => {
        const ethPrice = ethPriceData ? parseFloat(formatUnits(ethPriceData as bigint, 18)) : 0;
        const uniswapLowPrice = uniswapLowPriceData ? parseFloat(formatUnits(uniswapLowPriceData as bigint, 18)) : 0;
        const uniswapHighPrice = uniswapHighPriceData ? parseFloat(formatUnits(uniswapHighPriceData as bigint, 18)) : 0;
        const aerodromePrice = aerodromePriceData ? parseFloat(formatUnits(aerodromePriceData as bigint, 18)) : 0;

        const explorerBase = targetNetwork.id === 8453 ? "https://basescan.org" : "https://basescan.org";
        const networkName = targetNetwork.id === 8453 ? "base" : "ethereum";

        const poolsArray: PoolData[] = [];

        // Helper to create pool data
        const createPoolData = (
            poolAddress: string,
            dexAddress: string,
            poolName: string,
            dexName: string,
            feeRate: string,
            memerBalanceData: any,
            wethBalanceData: any,
            memerPrice: number,
            tradingUrl: string
        ): PoolData | null => {
            if (!poolAddress || !memerBalanceData || !wethBalanceData) return null;

            const memerBalance = parseFloat(formatUnits(memerBalanceData as bigint, 18));
            const ethBalance = parseFloat(formatUnits(wethBalanceData as bigint, 18));

            // Calculate MEMER price in ETH
            const memerPriceETH = ethPrice > 0 ? memerPrice / ethPrice : 0;

            // Calculate total liquidity in USD
            const totalLiquidityUSD = (memerBalance * memerPrice) + (ethBalance * ethPrice);

            // Only include pools with actual liquidity
            if (totalLiquidityUSD <= 0 || memerBalance <= 0) return null;

            return {
                poolAddress,
                dexAddress,
                poolName,
                dexName,
                feeRate,
                memerBalance,
                ethBalance,
                memerPriceUSD: memerPrice,
                memerPriceETH,
                ethPriceUSD: ethPrice,
                totalLiquidityUSD,
                explorerLink: `${explorerBase}/address/${poolAddress}`,
                tradingLink: tradingUrl,
                hasLiquidity: true,
            };
        };

        // Uniswap Low Fee Pool
        const lowPool = createPoolData(
            UNISWAP_LOW,
            DEX_ROUTERS.UNISWAP,
            "Uniswap V3 Low Fee",
            "Uniswap V3",
            "0.3%",
            memerBalanceLow,
            wethBalanceLow,
            uniswapLowPrice,
            `https://app.uniswap.org/#/swap?inputCurrency=ETH&outputCurrency=${MEMER_TOKEN}&chain=${networkName}`
        );
        if (lowPool) poolsArray.push(lowPool);

        // Uniswap High Fee Pool
        const highPool = createPoolData(
            UNISWAP_HIGH,
            DEX_ROUTERS.UNISWAP,
            "Uniswap V3 High Fee",
            "Uniswap V3",
            "1.0%",
            memerBalanceHigh,
            wethBalanceHigh,
            uniswapHighPrice,
            `https://app.uniswap.org/#/swap?inputCurrency=ETH&outputCurrency=${MEMER_TOKEN}&chain=${networkName}`
        );
        if (highPool) poolsArray.push(highPool);

        // Aerodrome Pool
        const aeroPool = createPoolData(
            AERODROME_POOL,
            DEX_ROUTERS.AERODROME,
            "Aerodrome",
            "Aerodrome",
            "0.3%",
            memerBalanceAero,
            wethBalanceAero,
            aerodromePrice,
            `https://aerodrome.finance/swap?from=0x4200000000000000000000000000000000000006&to=${MEMER_TOKEN}`
        );
        if (aeroPool) poolsArray.push(aeroPool);

        return poolsArray;
    }, [
        ethPriceData,
        uniswapLowPriceData,
        uniswapHighPriceData,
        aerodromePriceData,
        memerBalanceLow,
        memerBalanceHigh,
        memerBalanceAero,
        wethBalanceLow,
        wethBalanceHigh,
        wethBalanceAero,
        UNISWAP_LOW,
        UNISWAP_HIGH,
        AERODROME_POOL,
        MEMER_TOKEN,
        targetNetwork.id,
    ]);

    // Calculate totals
    const totalLiquidity = pools.reduce((sum, pool) => sum + pool.totalLiquidityUSD, 0);
    const avgPrice = pools.length > 0
        ? pools.reduce((sum, pool) => sum + pool.memerPriceUSD, 0) / pools.length
        : 0;

    // Generate external links
    const externalLinks = {
        uniswap: `https://app.uniswap.org/#/swap?inputCurrency=ETH&outputCurrency=${MEMER_TOKEN}&chain=${targetNetwork.id === 8453 ? "base" : "ethereum"}`,
        aerodrome: `https://aerodrome.finance/swap?from=0x4200000000000000000000000000000000000006&to=${MEMER_TOKEN}`,
        dextools: `https://www.dextools.io/app/en/base/pair-explorer/${AERODROME_POOL || UNISWAP_LOW}`,
        dexscreener: `https://dexscreener.com/base/${MEMER_TOKEN}`,
    };

    return {
        pools,
        totalLiquidity,
        avgPrice,
        externalLinks,
        isLoading: pools.length === 0 && (!!UNISWAP_LOW || !!AERODROME_POOL),
        hasData: pools.length > 0,
    };
}
