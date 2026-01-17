"use client";

import dynamic from "next/dynamic";
import { useState, useEffect } from "react";
import { useAccount, useDisconnect } from "wagmi";
import { useAppKit } from "@reown/appkit/react";

/**
 * Reown AppKit Connect Button - Client-only component
 * Uses Reown AppKit's built-in web component which handles all states internally:
 * - Connect Wallet (disconnected state)
 * - Connecting... (during connection)
 * - Address display (connected state)
 * - Account modal (when clicking connected address)
 */
const Web3ModalConnectButtonInner = () => {
    const [mounted, setMounted] = useState(false);
    const { address, isConnected } = useAccount();
    const { disconnect } = useDisconnect();
    const { open } = useAppKit();

    useEffect(() => {
        setMounted(true);
    }, []);

    // Show skeleton during hydration and initialization
    if (!mounted) {
        return (
            <button
                className="btn btn-primary btn-sm px-4 py-2 rounded-lg font-medium"
                disabled
                style={{
                    backgroundColor: "#D4AF37",
                    borderColor: "#D4AF37",
                    color: "#1a1a1a",
                }}
            >
                Connect Wallet
            </button>
        );
    }

    // BOMB-PROOF WORKAROUND: If connected, show a custom UI that bypasses the spinning Reown icon
    if (isConnected && address) {
        const shortAddress = `${address.substring(0, 6)}...${address.substring(address.length - 4)}`;
        return (
            <div className="flex items-center gap-2">
                <div
                    className="btn btn-sm px-4 py-2 rounded-lg font-medium cursor-pointer"
                    style={{
                        backgroundColor: "#D4AF37",
                        borderColor: "#D4AF37",
                        color: "#1a1a1a",
                    }}
                    onClick={() => open()}
                >
                    <span>{shortAddress}</span>
                </div>
                <button
                    className="btn btn-outline btn-xs px-2"
                    onClick={() => disconnect()}
                >
                    Logout
                </button>
            </div>
        );
    }

    // DISCONNECTED: Show the Reown AppKit button which will handle the "Connect" flow
    // If it spins here, at least we know it's only during the first connection
    return (
        <div className="flex items-center">
            <button
                className="btn btn-primary btn-sm px-4 py-2 rounded-lg font-medium"
                onClick={() => open()}
                style={{
                    backgroundColor: "#D4AF37",
                    borderColor: "#D4AF37",
                    color: "#1a1a1a",
                }}
            >
                Connect Wallet
            </button>
            <div style={{ display: 'none' }}>
                <appkit-button />
            </div>
        </div>
    );
};

// Export as dynamic component with SSR disabled to avoid prerendering issues
export const Web3ModalConnectButton = dynamic(
    () => Promise.resolve(Web3ModalConnectButtonInner),
    {
        ssr: false,
        loading: () => (
            <button
                className="btn btn-primary btn-sm px-4 py-2 rounded-lg font-medium"
                disabled
                style={{
                    backgroundColor: "#D4AF37",
                    borderColor: "#D4AF37",
                    color: "#1a1a1a",
                }}
            >
                Connect Wallet
            </button>
        ),
    }
);
