"use client";

import { Address, formatEther } from "viem";
import { useReadContract } from "wagmi";
import { useDisplayUsdMode } from "~~/hooks/scaffold-eth/useDisplayUsdMode";
import { useTargetNetwork } from "~~/hooks/scaffold-eth/useTargetNetwork";
import { useDeployedContracts } from "~~/hooks/scaffold-eth/useDeployedContracts";
import { useGlobalState } from "~~/services/store/store";
import { ArrowsRightLeftIcon } from "@heroicons/react/24/outline";

type MemerBalanceProps = {
    address?: Address;
    className?: string;
    usdMode?: boolean;
};

/**
 * Display MEMER token balance and USD equivalent for an address.
 */
export const MemerBalance = ({ address, className = "", usdMode }: MemerBalanceProps) => {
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

    const { displayUsdMode, toggleDisplayUsdMode } = useDisplayUsdMode({ defaultUsdMode: usdMode });

    // Handle loading state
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

    // Handle zero balance as valid result (memerBalance can be 0n which is falsy but valid)
    const formattedMemerBalance = memerBalance !== undefined && memerBalance !== null
        ? Number(formatEther(memerBalance as unknown as bigint))
        : 0;
    const memerPriceUsd = memerUsdPrice ? Number(memerUsdPrice) / 1e18 : 0;
    const usdValue = formattedMemerBalance * memerPriceUsd;

    // Only allow toggle if we have a valid price
    const canToggle = memerPriceUsd > 0;

    return (
        <button
            className={`btn btn-sm btn-ghost flex flex-col font-normal items-center hover:bg-transparent ${className} ${!canToggle ? 'cursor-default' : ''}`}
            onClick={canToggle ? toggleDisplayUsdMode : undefined}
        >
            <div className="w-full flex items-center justify-center">
                {displayUsdMode && canToggle ? (
                    <>
                        <span className="text-[0.8em] font-bold mr-1">$</span>
                        <span>{usdValue.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</span>
                        <ArrowsRightLeftIcon className="h-3 w-3 ml-1 opacity-50" />
                    </>
                ) : (
                    <>
                        <span>{formattedMemerBalance.toLocaleString('en-US', { minimumFractionDigits: 4, maximumFractionDigits: 4 })}</span>
                        <span className="text-[0.8em] font-bold ml-1">MEMER</span>
                        {canToggle && <ArrowsRightLeftIcon className="h-3 w-3 ml-1 opacity-50" />}
                    </>
                )}
            </div>
        </button>
    );
};
