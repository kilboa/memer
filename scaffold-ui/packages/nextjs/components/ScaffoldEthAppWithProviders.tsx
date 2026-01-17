"use client";

import { useEffect, useState, useMemo } from "react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { Toaster } from "react-hot-toast";
import { WagmiProvider } from "wagmi";
import { Footer } from "~~/components/Footer";
import { Header } from "~~/components/Header";
import { Web3DebugPanel } from "~~/components/debug/Web3DebugPanel";
import { ProgressBar } from "~~/components/scaffold-eth/ProgressBar";
import { useInitializeNativeCurrencyPrice, useAutoSwitchChain } from "~~/hooks/scaffold-eth";
import { getReownWagmiConfig, initReownAppKit } from "~~/services/web3/reownAppKit";

import { useAccount } from "wagmi";

// Add global shims to resolve "ReferenceError: module is not defined"
// which often occurs when Coinbase SDK or other polyfilled modules
// are loaded in a browser environment that doesn't define standard Node globals.
// This must happen at the TOP LEVEL before SDKs are imported/initialized.
if (typeof window !== "undefined") {
    // @ts-ignore
    window.module = window.module || {};
    // @ts-ignore
    window.global = window.global || window;
    // @ts-ignore
    window.process = window.process || { env: { NODE_ENV: 'development' } };
}

const ScaffoldEthApp = ({ children }: { children: React.ReactNode }) => {
    useInitializeNativeCurrencyPrice();
    const { address, isConnected, isConnecting, status } = useAccount();

    useEffect(() => {
        if (isConnected || address) {
            console.log("🟢 [ScaffoldEthApp] Wallet connected:", address, "Status:", status);
        } else {
            console.log("⚪ [ScaffoldEthApp] Wallet status:", status);
        }
    }, [address, isConnected, status]);

    // Auto-prompt chain switch when wallet connects on wrong chain
    const targetChainId = Number(process.env.NEXT_PUBLIC_CHAIN_ID || 8453);
    useAutoSwitchChain(targetChainId);

    return (
        <>
            <div className="flex flex-col min-h-screen">
                <Header />
                <main className="relative flex flex-col flex-1">{children}</main>
                <Footer />
            </div>
            <Toaster />
        </>
    );
};

export const queryClient = new QueryClient({
    defaultOptions: {
        queries: {
            refetchOnWindowFocus: false,
        },
    },
});

export const ScaffoldEthAppWithProviders = ({ children }: { children: React.ReactNode }) => {
    const [mounted, setMounted] = useState(false);

    // Get Reown AppKit wagmi config - will be created by WagmiAdapter
    const wagmiConfig = useMemo(() => {
        // Initialize AppKit first to create the adapter
        if (typeof window !== "undefined") {
            initReownAppKit();
        }
        return getReownWagmiConfig();
    }, []);

    // Mark as mounted after hydration
    useEffect(() => {
        setMounted(true);

        // Ensure AppKit is initialized on mount if not already
        if (typeof window !== "undefined") {
            initReownAppKit();
        }
    }, []);

    // STRICT HYDRATION GUARD: Don't render WagmiProvider until mounted on the client.
    // This prevents React hydration mismatches (Errors #418, #423) and ensures
    // the Reown AppKit state is correctly synchronized with the UI.
    if (!mounted || !wagmiConfig) {
        return null;
    }

    return (
        <WagmiProvider config={wagmiConfig}>
            <QueryClientProvider client={queryClient}>
                <ProgressBar />
                <Web3DebugPanel />
                <ScaffoldEthApp>{children}</ScaffoldEthApp>
            </QueryClientProvider>
        </WagmiProvider>
    );
};
