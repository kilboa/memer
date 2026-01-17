import { connectorsForWallets, WalletList } from "@rainbow-me/rainbowkit";
import {
    coinbaseWallet,
    ledgerWallet,
    metaMaskWallet,
    rainbowWallet,
    safeWallet,
    walletConnectWallet,
} from "@rainbow-me/rainbowkit/wallets";
import * as chains from "viem/chains";
import scaffoldConfig from "~~/scaffold.config";
import { isMobileDevice } from "~~/utils/mobileDetection";

const { targetNetworks } = scaffoldConfig;
const projectId = scaffoldConfig.walletConnectProjectId;

/**
 * Get wallets based on device type
 * Mobile: Show only WalletConnect + Coinbase (best mobile experience)
 * Desktop: Show all available wallets
 */
const getWallets = () => {
    // Check if we're on client-side and if it's a mobile device
    const isMobile = typeof window !== "undefined" && isMobileDevice();

    // Mobile-optimized wallet list (WalletConnect works best on mobile)
    if (isMobile) {
        // We defer to Web3Modal's internal UI for mobile selection
        // But we provide these as connectors to Wagmi
        return [
            walletConnectWallet,
            coinbaseWallet,
            metaMaskWallet, // Include in case of in-app browser
            rainbowWallet,
        ];
    }

    // Desktop: Show all wallets
    // WalletConnect first as it's the most universal option
    return [
        walletConnectWallet,
        metaMaskWallet,
        rainbowWallet,
        coinbaseWallet,
        ledgerWallet,
        safeWallet,
    ];
};

type CoinbaseWalletOptions = Parameters<typeof coinbaseWallet>[0];
const coinbaseSmartWalletOnly = (params: CoinbaseWalletOptions) => coinbaseWallet(params);
coinbaseSmartWalletOnly.preference = "smartWalletOnly";

// Dynamic wallet groups that check for client-side at runtime
const getRainbowGroups = () => {
    const wallets = getWallets();
    const hasBaseNetworks = (targetNetworks as unknown as chains.Chain[]).some(
        network => network.id === chains.baseSepolia.id || network.id === chains.base.id,
    );

    if (hasBaseNetworks) {
        return [
            { groupName: "Smart Wallets", wallets: [coinbaseSmartWalletOnly] },
            { groupName: "Supported Wallets", wallets },
        ];
    }

    return [{ groupName: "Supported Wallets", wallets }];
};

/**
 * wagmi connectors for the wagmi context
 * Uses dynamic wallet loading to avoid SSR issues with WalletConnect
 */
export const wagmiConnectors = connectorsForWallets(getRainbowGroups(), {
    appName: "MEMER Token Dashboard",
    appDescription: "Manage your MEMER tokens and participate in global mutual aid networks",
    appUrl: typeof window !== 'undefined' ? window.location.origin : "https://memer-client-dev.vercel.app",
    appIcon: typeof window !== 'undefined' ? `${window.location.origin}/favicon.ico` : undefined,
    projectId: projectId,
});
