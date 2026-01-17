"use client";

import { Address, formatEther } from "viem";
import { useBalance } from "wagmi";
import { ArrowsRightLeftIcon } from "@heroicons/react/24/outline";
import { usePricingInfo } from "~~/hooks/memer/usePricingInfo";

type EthBalanceUSDProps = {
    address?: Address;
    className?: string;
    showToggleIcon?: boolean;
};

/**
 * Display ETH balance in USD for the connected wallet.
 * Shows "ETH $X,XXX.XX" format with optional toggle icon.
 */
export const EthBalanceUSD = ({ address, className = "", showToggleIcon = true }: EthBalanceUSDProps) => {
    const {
        data: ethBalance,
        isError: isBalanceError,
        isLoading: isBalanceLoading,
    } = useBalance({
        address: address,
        query: {
            enabled: !!address,
        },
    });

    // Use the fixed MemerUSDTierManager price feed
    const { data: pricingData, isLoading: isPricingLoading } = usePricingInfo();

    // Handle loading state
    if (!address) {
        return null;
    }

    if (isBalanceLoading || isPricingLoading) {
        return (
            <div className="animate-pulse flex space-x-4">
                <div className="rounded-md bg-slate-300 h-6 w-6"></div>
                <div className="flex items-center space-y-6">
                    <div className="h-2 w-24 bg-slate-300 rounded"></div>
                </div>
            </div>
        );
    }

    // Handle error or zero balance - never show "Error"
    const formattedEthBalance = ethBalance?.value !== undefined && !isBalanceError
        ? Number(formatEther(ethBalance.value))
        : 0;

    // Use the fixed MemerUSDTierManager price feed (now with correct 18 decimals)
    const ethUsdPrice = pricingData?.ethUsdPrice ? parseFloat(pricingData.ethUsdPrice) : 0;
    const usdValue = formattedEthBalance * ethUsdPrice;

    return (
        <div className={`${className}`}>
            <ArrowsRightLeftIcon className="h-4 w-4" />
            <span>ETH bal in USD ${usdValue.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</span>
        </div>
    );
};
