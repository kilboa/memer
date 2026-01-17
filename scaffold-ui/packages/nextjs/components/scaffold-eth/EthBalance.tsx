"use client";

import { Address, formatEther } from "viem";
import { useBalance } from "wagmi";

type EthBalanceProps = {
    address?: Address;
    className?: string;
};

/**
 * Display ETH balance for the connected wallet.
 * Shows "ETH X.XXXX" format.
 */
export const EthBalance = ({ address, className = "" }: EthBalanceProps) => {
    const {
        data: ethBalance,
        isError,
        isLoading,
    } = useBalance({
        address: address,
        query: {
            enabled: !!address,
        },
    });

    // Handle loading state
    if (!address) {
        return null;
    }

    if (isLoading) {
        return (
            <div className="animate-pulse flex space-x-4">
                <div className="rounded-md bg-slate-300 h-6 w-6"></div>
                <div className="flex items-center space-y-6">
                    <div className="h-2 w-20 bg-slate-300 rounded"></div>
                </div>
            </div>
        );
    }

    // Handle error or zero balance - never show "Error"
    const formattedEthBalance = ethBalance?.value !== undefined && !isError
        ? Number(formatEther(ethBalance.value))
        : 0;

    return (
        <div className={`btn btn-sm btn-ghost flex flex-col font-normal items-center hover:bg-transparent ${className}`}>
            <div className="w-full flex items-center justify-center">
                <span>{formattedEthBalance.toLocaleString('en-US', { minimumFractionDigits: 4, maximumFractionDigits: 4 })}</span>
                <span className="text-[0.8em] font-bold ml-1">ETH</span>
            </div>
        </div>
    );
};
