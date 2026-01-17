"use client";

import { createWeb3Modal } from "@web3modal/wagmi/react";
import { http, createConfig, Config } from "wagmi";
import { walletConnect, coinbaseWallet, injected } from "wagmi/connectors";
import { Chain } from "viem";
import scaffoldConfig from "~~/scaffold.config";
import { isMobileDevice, isIOSDevice } from "~~/utils/mobileDetection";

const { targetNetworks } = scaffoldConfig;
const projectId = scaffoldConfig.walletConnectProjectId;

// Configure chains
const chains = targetNetworks as [Chain, ...Chain[]];

// Lazy config creation - only creates on client to avoid SSR IndexedDB issues
let cachedConfig: Config | null = null;

const getMetadata = () => {
    const appUrl = typeof window !== "undefined"
        ? window.location.origin
        : process.env.NEXT_PUBLIC_APP_URL || "https://memer-client-dev.vercel.app";

    return {
        name: "MEMER Token Dashboard",
        description: "Manage your MEMER tokens and participate in global mutual aid networks",
        url: appUrl,
        icons: [`${appUrl}/favicon.ico`],
        // Standard redirect metadata for WalletConnect v2
        redirect: {
            native: "memer://",
            universal: appUrl,
        },
    };
};

/**
 * Log with prefix for easier debugging in console
 */
const log = (category: string, message: string, data?: any) => {
    // DEBUG: Removed console.log for production
};

/**
 * Check if we're on mobile device
 */
const shouldUseMobileOptimization = (): boolean => {
    if (typeof window === "undefined") return false;

    const isMobile = isMobileDevice();
    const isIOS = isIOSDevice();

    if (isMobile) {
        log("DEVICE", `Mobile device detected: iOS=${isIOS}`);
    }

    return isMobile;
};

/**
 * Create config only on client side to avoid WalletConnect SSR issues
 */
export const getWeb3ModalConfig = (): Config => {
    // Return cached config if exists
    if (cachedConfig) {
        log("CONFIG", "Using cached Wagmi config");
        return cachedConfig;
    }

    // During SSR, return a minimal config without WalletConnect
    if (typeof window === "undefined") {
        log("CONFIG", "SSR detected - using minimal config without WalletConnect");
        return createConfig({
            chains,
            connectors: [
                injected({ shimDisconnect: true }),
            ],
            transports: chains.reduce(
                (acc, chain) => ({
                    ...acc,
                    [chain.id]: http(),
                }),
                {} as Record<number, ReturnType<typeof http>>
            ),
            ssr: true,
        });
    }

    // Client side - create full config with WalletConnect
    const metadata = getMetadata();
    const isMobileOptimized = shouldUseMobileOptimization();
    const isIOS = isIOSDevice();

    log("CONFIG", "Creating full Web3Modal config", {
        projectId: projectId ? `${projectId.slice(0, 8)}...` : "NOT SET",
        mobileOptimized: isMobileOptimized,
        isIOS,
        universalLinksConfigured: isIOS ? "CHECK: /.well-known/apple-app-site-association" : "N/A",
    });

    cachedConfig = createConfig({
        chains,
        connectors: [
            // WalletConnect - CRITICAL FOR MOBILE: showQrModal must be TRUE
            // This enables the WalletConnect pairing modal (second modal) where users
            // can select MetaMask/Rainbow/etc. and trigger proper mobile deep linking
            walletConnect({
                projectId,
                metadata,
                // TRUE = Show WalletConnect pairing modal with QR + wallet list
                // This is the proven working flow on mobile (like firelight.finance)
                showQrModal: true,
                relayUrl: "wss://relay.walletconnect.org",
            }),

            // Coinbase Wallet - Works reliably via HTTPS redirect
            coinbaseWallet({
                appName: metadata.name,
                appLogoUrl: metadata.icons[0],
                preference: { options: "all" },
            }),

            // Injected - For browser extensions and in-app browsers
            injected({
                shimDisconnect: true,
            }),
        ],
        transports: chains.reduce(
            (acc, chain) => ({
                ...acc,
                [chain.id]: http(),
            }),
            {} as Record<number, ReturnType<typeof http>>
        ),
        ssr: false,
        // Enable multi-injected provider discovery for better wallet detection
        multiInjectedProviderDiscovery: true,
    });

    log("CONFIG", "✅ Wagmi config created successfully");
    return cachedConfig;
};

// Export for backward compatibility
export const web3modalConfig = getWeb3ModalConfig();

// Create Web3Modal instance - ONLY run on client side
let web3modalInstance: ReturnType<typeof createWeb3Modal> | null = null;

/**
 * Initialize Web3Modal with comprehensive logging
 */
export const initWeb3Modal = () => {
    if (typeof window === "undefined") {
        log("INIT", "SSR detected - skipping Web3Modal initialization");
        return null;
    }

    if (web3modalInstance) {
        log("INIT", "Web3Modal already initialized");
        return web3modalInstance;
    }

    log("INIT", "Starting Web3Modal initialization");
    const config = getWeb3ModalConfig();

    // Log device and connection info for debugging
    const isMobile = isMobileDevice();
    const isIOS = isIOSDevice();

    log("DEVICE", "Connection info", {
        userAgent: navigator.userAgent.slice(0, 60) + "...",
        isMobile,
        isIOS,
        url: window.location.origin,
        universalLinksPath: "/.well-known/apple-app-site-association",
    });

    // WalletConnect/Web3Modal storage diagnostics (helps debug iOS loops)
    try {
        const keys = Object.keys(localStorage);
        const wcKeys = keys.filter(key => key.startsWith("wc@") || key.startsWith("W3M") || key.startsWith("wagmi"));

        log("STORAGE", "localStorage summary", {
            totalKeys: keys.length,
            wcKeysCount: wcKeys.length,
            wcKeys: wcKeys.slice(0, 20),
        });
    } catch (e) {
        log("STORAGE", "⚠️ Could not access localStorage");
    }

    try {
        web3modalInstance = createWeb3Modal({
            wagmiConfig: config,
            projectId,
            enableAnalytics: false,
            enableOnramp: false,
            themeMode: "light",
            themeVariables: {
                "--w3m-font-family": "Inter, Roboto, sans-serif",
                "--w3m-accent": "#D4AF37",
                "--w3m-border-radius-master": "12px",
            },
            // On mobile: Show minimal featured wallets to surface WalletConnect pairing option
            // This makes "WalletConnect" appear as a connection method (like firelight.finance)
            // instead of showing individual wallet buttons that don't work on mobile
            featuredWalletIds: isMobileDevice()
                ? [] // Empty = shows generic "WalletConnect" option prominently
                : [
                    "c57ca95b47569778a828d19178114f4db188b89b763c899ba0be274e97267d96", // MetaMask
                    "1ae92b26df02f0abca6304df07debccd18262fdf5fe82daa81593582dac9a369", // Rainbow
                    "4622a2b2d6af1c9844944291e5e7351a6aa24cd7b23099efac1b2fd875da31a0", // Trust Wallet
                ],
            allWallets: isMobileDevice() ? "HIDE" : "SHOW",
            defaultChain: chains[0],
        });

        log("INIT", "✅ Web3Modal initialized successfully");

        // Add connection event logging
        if (typeof window !== "undefined") {
            window.addEventListener("w3m:open", () => {
                log("EVENT", "Web3Modal opened");
            });

            window.addEventListener("w3m:close", () => {
                log("EVENT", "Web3Modal closed");
            });

            window.addEventListener("w3m:connecting", () => {
                log("EVENT", "Connection attempt initiated");
                if (isMobileDevice()) {
                    log("EVENT", "Mobile: Attempting deep link to wallet app (or awaiting manual selection)");
                }
            });

            window.addEventListener("w3m:connected", () => {
                log("EVENT", "✅ Successfully connected to wallet");
            });

            window.addEventListener("w3m:error", (error: any) => {
                log("EVENT", "❌ Connection error occurred", error);
                if (isMobileDevice() && isIOSDevice()) {
                    log("EVENT", "iOS Tip: If deep link failed, try opening from wallet app's browser instead");
                }
            });
        }
    } catch (error) {
        console.error("❌ Failed to initialize Web3Modal:", error);
        log("INIT", "❌ CRITICAL: Web3Modal initialization failed", error);
        throw error;
    }

    return web3modalInstance;
};

/**
 * Debug helper: Log current connection state
 */
export const debugConnectionState = () => {
    log("DEBUG", "Current connection state", {
        isMobile: isMobileDevice(),
        isIOS: isIOSDevice(),
        projectId: projectId ? "SET" : "NOT SET",
        web3modalInstance: web3modalInstance ? "initialized" : "not initialized",
        localStorage: typeof localStorage !== "undefined" ? "available" : "unavailable",
    });

    log("DEBUG", "Mobile Wallet Connection Options:", {
        option1: "Use wallet app's built-in browser (MOST RELIABLE)",
        option2: "Deep link via WalletConnect (requires Universal Links config)",
        option3: "Use Coinbase (HTTPS redirect, works on all iOS versions)",
    });
};

/**
 * Helper: Provide user guidance for iOS
 */
export const getIOSConnectionGuidance = () => {
    if (!isIOSDevice()) return null;

    return {
        primary: "Open MetaMask app → Browser tab → Visit this site",
        secondary: "Or try: Tap wallet option → Wait for deep link",
        fallback: "Or use Coinbase wallet (most reliable on iOS)",
        note: "Universal Links configuration required for full deep link support",
    };
};

// Export the config for use in WagmiProvider
export { web3modalConfig as wagmiConfig };
