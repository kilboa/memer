"use client";

import React, { useState } from "react";
import { DocumentDuplicateIcon, CheckIcon } from "@heroicons/react/24/outline";
import { useDEXUrls } from "~/hooks/memer/useDEXUrls";

type Variant = "icon-only" | "full" | "dashboard" | "mobile-compact";

interface TokenAddressCopyProps {
    variant?: Variant;
    className?: string;
}

/**
 * Displays MEMER token address with copy functionality
 * Supports multiple display variants for different UI contexts
 */
export const TokenAddressCopy: React.FC<TokenAddressCopyProps> = ({
    variant = "full",
    className = ""
}) => {
    const { memerAddress, isReady } = useDEXUrls();
    const [copied, setCopied] = useState(false);

    const handleCopy = async () => {
        if (!memerAddress) return;

        try {
            await navigator.clipboard.writeText(memerAddress);
            setCopied(true);
            setTimeout(() => setCopied(false), 2000);
        } catch (err) {
            console.error('Failed to copy address:', err);
        }
    };

    if (!isReady || !memerAddress) {
        return null;
    }

    // Format address for display
    const shortAddress = `${memerAddress.slice(0, 6)}...${memerAddress.slice(-4)}`;

    // Icon-only variant for mobile header
    if (variant === "icon-only") {
        return (
            <button
                onClick={handleCopy}
                className={`btn btn-ghost btn-sm flex items-center gap-1 ${className}`}
                title={`Copy MEMER address: ${memerAddress}`}
            >
                {copied ? (
                    <CheckIcon className="h-5 w-5 text-success" />
                ) : (
                    <DocumentDuplicateIcon className="h-5 w-5" />
                )}
            </button>
        );
    }

    // Full variant for desktop header
    if (variant === "full") {
        return (
            <div className={`flex items-center gap-2 ${className}`}>
                <span className="text-xs font-mono text-base-content/70">
                    MEMER: {shortAddress}
                </span>
                <button
                    onClick={handleCopy}
                    className="btn btn-ghost btn-xs"
                    title={`Copy full address: ${memerAddress}`}
                >
                    {copied ? (
                        <CheckIcon className="h-4 w-4 text-success" />
                    ) : (
                        <DocumentDuplicateIcon className="h-4 w-4" />
                    )}
                </button>
            </div>
        );
    }

    // Mobile-compact variant for dashboard menu
    if (variant === "mobile-compact") {
        return (
            <div className={`flex items-center gap-1 text-xs ${className}`}>
                <span className="text-base-content/70">|</span>
                <span className="font-mono text-base-content/70">MEMER:</span>
                <span className="font-mono text-base-content">{shortAddress}</span>
                <button
                    onClick={handleCopy}
                    className="btn btn-ghost btn-xs min-h-0 h-6 w-6 p-0"
                    title={`Copy full address: ${memerAddress}`}
                >
                    {copied ? (
                        <CheckIcon className="h-3 w-3 text-success" />
                    ) : (
                        <DocumentDuplicateIcon className="h-3 w-3" />
                    )}
                </button>
            </div>
        );
    }

    // Dashboard variant - more prominent
    if (variant === "dashboard") {
        return (
            <div className={`card bg-base-200 shadow-sm ${className}`}>
                <div className="card-body p-4">
                    <div className="flex items-center justify-between gap-4">
                        <div className="flex-1">
                            <h3 className="text-sm font-semibold text-base-content/70 mb-1">
                                MEMER Token Address
                            </h3>
                            <p className="text-sm font-mono break-all">
                                {memerAddress}
                            </p>
                        </div>
                        <button
                            onClick={handleCopy}
                            className="btn btn-primary btn-sm"
                        >
                            {copied ? (
                                <>
                                    <CheckIcon className="h-4 w-4" />
                                    <span>Copied!</span>
                                </>
                            ) : (
                                <>
                                    <DocumentDuplicateIcon className="h-4 w-4" />
                                    <span>Copy</span>
                                </>
                            )}
                        </button>
                    </div>
                </div>
            </div>
        );
    }

    return null;
};
