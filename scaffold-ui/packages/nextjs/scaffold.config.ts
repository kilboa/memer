import { Chain } from "viem";
import { base, baseSepolia, mainnet } from "viem/chains";

export type ScaffoldConfig = {
    targetNetworks: Chain[];
    availableNetworks: Chain[];
    pollingInterval: number;
    alchemyApiKey: string;
    walletConnectProjectId: string;
    walletAutoConnect: boolean;
};

// Define Anvil network configuration
const anvilNetwork: Chain = {
    id: 31337,
    name: "Anvil",
    nativeCurrency: {
        name: "Ether",
        symbol: "ETH",
        decimals: 18,
    },
    rpcUrls: {
        default: {
            http: [process.env.NEXT_PUBLIC_ANVIL_RPC_URL || "http://127.0.0.1:8545"],
        },
        public: {
            http: [process.env.NEXT_PUBLIC_ANVIL_RPC_URL || "http://127.0.0.1:8545"],
        },
    },
    blockExplorers: {
        default: { name: "Local Explorer", url: "" },
    },
};

// Get target network based on environment
const getTargetNetworkFromEnv = (): Chain => {
    const chainId = Number(process.env.NEXT_PUBLIC_CHAIN_ID || 31337);

    switch (chainId) {
        case 8453: // Base mainnet
            return base;
        case 84532: // Base Sepolia
            return baseSepolia;
        case 31337: // Anvil
            return anvilNetwork;
        default:
            console.warn(`Unknown chain ID: ${chainId}, defaulting to Anvil`);
            return anvilNetwork;
    }
};

// Get all available networks for switching
const getAllAvailableNetworks = (): Chain[] => {
    return [base, mainnet, baseSepolia, anvilNetwork];
};

const scaffoldConfig = {
    // Target network is determined by NEXT_PUBLIC_CHAIN_ID environment variable
    // This ensures the UI uses the correct chain (Anvil, Base mainnet, etc.)
    targetNetworks: [getTargetNetworkFromEnv()],

    // All available networks for wallet connections and switching
    availableNetworks: getAllAvailableNetworks(),

    // Polling interval for RPC calls
    pollingInterval: Number(process.env.NEXT_PUBLIC_RPC_POLLING_INTERVAL || 300000),

    // Alchemy API key
    alchemyApiKey: process.env.NEXT_PUBLIC_ALCHEMY_API_KEY || "demo",

    // WalletConnect project ID - trim whitespace/newlines
    walletConnectProjectId: (process.env.NEXT_PUBLIC_WALLET_CONNECT_PROJECT_ID || "demo").trim(),

    // Whether to auto-connect to wallets
    walletAutoConnect: true,
};

export default scaffoldConfig;
