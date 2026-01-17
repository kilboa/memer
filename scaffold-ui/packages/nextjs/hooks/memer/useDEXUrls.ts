import { useTargetNetwork } from "~/hooks/scaffold-eth";
import deployedContracts from "~~/contracts/deployedContracts";

/**
 * Hook to generate dynamic DEX trading URLs with pre-populated MEMER token
 * Automatically adapts to the current network (Anvil, testnet, mainnet)
 */
export const useDEXUrls = () => {
    const { targetNetwork } = useTargetNetwork();

    // Get MEMER token address from deployed contracts
    const memerAddress = deployedContracts.memerCore?.address || "";

    // Base WETH address (constant across Base network and Anvil forks)
    const wethAddress = "0x4200000000000000000000000000000000000006";

    // Determine chain name for Uniswap URL parameter
    const chainName =
        targetNetwork.id === 8453
            ? "base" // Base mainnet
            : targetNetwork.id === 84532
                ? "base-sepolia" // Base Sepolia testnet
                : targetNetwork.id === 31337
                    ? "base" // Anvil fork of Base (treat as Base)
                    : "ethereum"; // Fallback to Ethereum mainnet

    // Construct Uniswap V3 URL with pre-populated trading pair
    // Format: /swap?inputCurrency=ETH&outputCurrency=TOKEN&chain=CHAIN
    const uniswapUrl = memerAddress
        ? `https://app.uniswap.org/#/swap?inputCurrency=ETH&outputCurrency=${memerAddress}&chain=${chainName}`
        : "https://app.uniswap.org/#/swap"; // Fallback to default swap page

    // Construct Aerodrome URL with pre-populated trading pair
    // Format: /swap?from=ETH&to=TOKEN
    const aerodromeUrl = memerAddress
        ? `https://aerodrome.finance/swap?from=ETH&to=${memerAddress}`
        : "https://aerodrome.finance/swap"; // Fallback to default swap page

    return {
        uniswapUrl,
        aerodromeUrl,
        memerAddress,
        wethAddress,
        chainName,
        // Helper flag to check if addresses are available
        isReady: !!memerAddress,
    };
};
