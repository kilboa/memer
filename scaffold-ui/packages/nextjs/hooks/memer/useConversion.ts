import { useState } from "react";
import { useReadContract } from "wagmi";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";
import { parseUnits, formatUnits } from "viem";

export function useConversion() {
    const { targetNetwork } = useTargetNetwork();
    const [memerAmount, setMemerAmount] = useState("1000");
    const [currencyAmount, setCurrencyAmount] = useState("50");
    const [currency, setCurrency] = useState<"USD" | "ETH">("USD");

    const memerUSDTierManagerContract = (deployedContracts as any).memerUSDTierManager;

    // Get pool addresses dynamically from deployed contracts (chain-specific)
    const uniswapPoolAddress = (deployedContracts as any).uniswapLowFeePool?.address;
    const aerodromePoolAddress = (deployedContracts as any).aerodromePool?.address;

    // Get ETH price first (needed for conversions)
    const { data: ethPrice } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Convert MEMER to USD
    const { data: memerToUsdResult } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "convertMEMERToUSD",
        args: memerAmount ? [parseUnits(memerAmount, 18)] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && !!memerAmount,
            refetchInterval: 30000,
        },
    } as any);

    // Convert MEMER to ETH (via USD)
    const memerToUsdNum = memerToUsdResult ? parseFloat(formatUnits(memerToUsdResult as any, 18)) : 0;
    const ethPriceNum = ethPrice ? parseFloat(formatUnits(ethPrice as any, 18)) : 0;
    const memerToEth = ethPriceNum > 0 ? memerToUsdNum / ethPriceNum : 0;

    // Convert currency amount to USD for MEMER conversion
    const currencyAmountNum = parseFloat(currencyAmount) || 0;
    const usdAmount = currency === "ETH" ? currencyAmountNum * ethPriceNum : currencyAmountNum;

    // Convert USD to MEMER
    const { data: usdToMemerResult } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "convertUSDToMEMER",
        args: usdAmount > 0 ? [parseUnits(usdAmount.toString(), 18)] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && usdAmount > 0,
            refetchInterval: 30000,
        },
    } as any);

    // Get MEMER price in USD
    const { data: memerPriceUSD } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPrice",
        query: {
            enabled: !!memerUSDTierManagerContract,
            refetchInterval: 30000,
        },
    } as any);

    // Calculate MEMER price in ETH
    const memerPriceUSDNum = memerPriceUSD ? parseFloat(formatUnits(memerPriceUSD as any, 18)) : 0;
    const memerPriceETH = ethPriceNum > 0 ? memerPriceUSDNum / ethPriceNum : 0;

    // Get price feed address
    const { data: priceFeedAddress } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getETHUSDPriceFeedAddress",
        query: {
            enabled: !!memerUSDTierManagerContract,
        },
    } as any);

    // Get individual pool prices (using pool-based API with dynamic addresses)
    const { data: uniswapPriceUSD } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: uniswapPoolAddress ? [uniswapPoolAddress] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && !!uniswapPoolAddress,
            refetchInterval: 30000,
        },
    } as any);

    const { data: aerodromePriceUSD } = useReadContract({
        address: memerUSDTierManagerContract?.address as `0x${string}`,
        abi: memerUSDTierManagerContract?.abi,
        functionName: "getMemerUSDPriceForPool",
        args: aerodromePoolAddress ? [aerodromePoolAddress] : undefined,
        query: {
            enabled: !!memerUSDTierManagerContract && !!aerodromePoolAddress,
            refetchInterval: 30000,
        },
    } as any);

    // Calculate individual DEX prices in ETH
    const uniswapPriceUSDNum = uniswapPriceUSD ? parseFloat(formatUnits(uniswapPriceUSD as any, 18)) : 0;
    const uniswapPriceETH = ethPriceNum > 0 ? uniswapPriceUSDNum / ethPriceNum : 0;

    const aerodromePriceUSDNum = aerodromePriceUSD ? parseFloat(formatUnits(aerodromePriceUSD as any, 18)) : 0;
    const aerodromePriceETH = ethPriceNum > 0 ? aerodromePriceUSDNum / ethPriceNum : 0;

    // Calculate price difference percentage
    const priceDiff = Math.abs(uniswapPriceUSDNum - aerodromePriceUSDNum);
    const avgPrice = (uniswapPriceUSDNum + aerodromePriceUSDNum) / 2;
    const priceDiffPercent = avgPrice > 0 ? ((priceDiff / avgPrice) * 100).toFixed(2) : "0";

    // Format results
    const usdToMemer = usdToMemerResult ? parseFloat(formatUnits(usdToMemerResult as any, 18)) : 0;

    return {
        // Input state
        memerAmount,
        setMemerAmount,
        currencyAmount,
        setCurrencyAmount,
        currency,
        setCurrency,

        // MEMER to Currency conversions
        memerToUsd: memerToUsdNum.toFixed(18),
        memerToEth: memerToEth.toFixed(18),

        // Currency to MEMER conversion
        currencyToMemer: usdToMemer.toFixed(4),

        // Current prices (default DEX - uses getMemerUSDPrice)
        memerPriceUSD: memerPriceUSDNum.toFixed(18),
        memerPriceETH: memerPriceETH.toFixed(18),
        ethPrice: ethPriceNum.toFixed(2),

        // Individual DEX prices
        uniswapPriceUSD: uniswapPriceUSDNum.toFixed(18),
        uniswapPriceETH: uniswapPriceETH.toFixed(18),
        aerodromePriceUSD: aerodromePriceUSDNum.toFixed(18),
        aerodromePriceETH: aerodromePriceETH.toFixed(18),
        priceDiffPercent,

        // Price feed
        priceFeedAddress: priceFeedAddress as string | undefined,
    };
}
