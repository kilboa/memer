"use client";

import { Address, formatEther } from "viem";
import { useReadContract } from "wagmi";
import { useDisplayUsdMode } from "~~/hooks/scaffold-eth/useDisplayUsdMode";
import { useTargetNetwork } from "~~/hooks/scaffold-eth/useTargetNetwork";
import { useDeployedContracts } from "~~/hooks/scaffold-eth/useDeployedContracts";
import { useGlobalState } from "~~/services/store/store";
import { ArrowsRightLeftIcon } from "@heroicons/react/24/outline";

type BalanceProps = {
    address?: Address;
    className?: string;
    usdMode?: boolean;
    showToggleIcon?: boolean;
};

/**
 * Display MEMER balance in USD for the connected wallet.
 * Shows "MEMER USD $X,XXX.XX" format with optional toggle icon.
 */
export const Balance = ({ address, className = "", usdMode, showToggleIcon = true }: BalanceProps) => {
    const { targetNetwork } = useTargetNetwork();

    // Get deployed contracts dynamically
    const { contracts, loading: contractsLoading } = useDeployedContracts(targetNetwork.id);

    // Get MEMER token balance
    const {
        data: memerBalance,
        isError: isMemerError,
        isLoading: isMemerLoading,
    } = useReadContract({
        address: contracts?.memerCore?.address as `0x${string}`,
        abi: contracts?.memerCore?.abi || [],
        functionName: 'balanceOf',
        args: [address || "0x0000000000000000000000000000000000000000"],
        query: {
            enabled: !!address && !!contracts?.memerCore?.address && !!contracts?.memerCore?.abi,
        },
    } as any);

    // Get MEMER USD price
    const {
        data: memerUsdPrice,
        isError: isPriceError,
        isLoading: isPriceLoading,
    } = useReadContract({
        address: contracts?.memerUSDTierManager?.address as `0x${string}`,
        abi: contracts?.memerUSDTierManager?.abi || [],
        functionName: 'getMemerUSDPrice',
        query: {
            enabled: !!contracts?.memerUSDTierManager?.address && !!contracts?.memerUSDTierManager?.abi,
        },
    } as any);

    // Handle loading states
    if (!address) {
        return null;
    }

    if (contractsLoading || isMemerLoading || isPriceLoading) {
        return (
            <div className="animate-pulse flex space-x-4">
                <div className="rounded-md bg-slate-300 h-6 w-6"></div>
                <div className="flex items-center space-y-6">
                    <div className="h-2 w-28 bg-slate-300 rounded"></div>
                </div>
            </div>
        );
    }

    // Calculate MEMER balance in USD
    const formattedMemerBalance = memerBalance !== undefined && memerBalance !== null
        ? Number(formatEther(memerBalance as unknown as bigint))
        : 0;
    const memerPriceUsd = memerUsdPrice ? Number(memerUsdPrice) / 1e18 : 0;
    const usdValue = formattedMemerBalance * memerPriceUsd;

    return (
        <div className={`${className}`}>
            <ArrowsRightLeftIcon className="h-4 w-4" />
            <span>MEMER bal in USD ${usdValue.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</span>
        </div>
    );
};
