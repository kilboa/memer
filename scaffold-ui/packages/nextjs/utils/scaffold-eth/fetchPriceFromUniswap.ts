import { ChainWithAttributes, getAlchemyHttpUrl } from "./networks";
import { CurrencyAmount, Token } from "@uniswap/sdk-core";
import { Pair, Route } from "@uniswap/v2-sdk";
import { Address, createPublicClient, http, parseAbi } from "viem";

// Environment-aware RPC URL resolution
function getRPCUrl(chainId: number): string {
    switch (chainId) {
        case 31337: // Anvil
            return process.env.NEXT_PUBLIC_ANVIL_RPC_URL || "http://localhost:8545";
        case 8453: // Base Mainnet
            return process.env.NEXT_PUBLIC_ALCHEMY_BASE_MAINNET_URL || "https://mainnet.base.org";
        case 84532: // Base Sepolia
            return process.env.NEXT_PUBLIC_ALCHEMY_BASE_SEPOLIA_URL || "https://sepolia.base.org";
        default:
            return "http://localhost:8545";
    }
}

// Dynamic contract loading helper
async function loadDeployedContracts(chainId: number) {
    try {
        const module = await import(`~~/contracts/deployedContracts${chainId}`);
        return module.default || {};
    } catch (error) {
        console.warn(`No contracts found for chain ${chainId}`);
        return {};
    }
}

// Dynamic ABI loading helper
async function loadContractABI(chainId: number, contractName: string) {
    try {
        const response = await fetch(`/contracts/abi/${chainId}/${contractName}ABI.json`);
        if (response.ok) {
            const data = await response.json();
            return data.abi || [];
        }
    } catch (error) {
        console.warn(`Failed to load ABI for ${contractName} on chain ${chainId}`);
    }
    return [];
}

const ABI = parseAbi([
    "function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast)",
    "function token0() external view returns (address)",
    "function token1() external view returns (address)",
]);

export const fetchPriceFromUniswap = async (targetNetwork: ChainWithAttributes): Promise<number> => {
    if (
        targetNetwork.nativeCurrency.symbol !== "ETH" &&
        targetNetwork.nativeCurrency.symbol !== "SEP" &&
        !targetNetwork.nativeCurrencyTokenAddress
    ) {
        return 0;
    }

    // For Anvil (31337) and forked chains, use deployed MemerUSDTierManager contract
    if (targetNetwork.id === 31337) {
        try {
            console.log(`Fetching ETH/USD price from deployed MemerUSDTierManager contract on chain ${targetNetwork.id}`);

            // Dynamically load contracts for this chain
            const deployedContracts = await loadDeployedContracts(targetNetwork.id);
            const memerUSDTierManagerABI = await loadContractABI(targetNetwork.id, 'MemerUSDTierManager');

            if (!deployedContracts?.memerUSDTierManager?.address || !memerUSDTierManagerABI.length) {
                console.warn(`MemerUSDTierManager contract not found for chain ${targetNetwork.id}, using fallback price`);
                return 2500; // Reasonable ETH price fallback
            }

            // Create public client for the target network
            const publicClient = createPublicClient({
                chain: targetNetwork,
                transport: http(getRPCUrl(targetNetwork.id)),
            });

            // Get ETH/USD price from your deployed contract
            const ethUsdPrice = await publicClient.readContract({
                address: deployedContracts.memerUSDTierManager.address as Address,
                abi: memerUSDTierManagerABI,
                functionName: 'getETHUSDPrice',
            } as any);

            // Convert from contract format (likely with 18 decimals) to standard price
            const price = Number(ethUsdPrice) / 1e18;
            console.log(`ETH/USD price from contract on chain ${targetNetwork.id}: ${price}`);

            return price;
        } catch (error) {
            console.error("Error fetching price from MemerUSDTierManager contract:", error);
            // Fallback to a reasonable mock price if contract call fails
            console.log("Using fallback mock price for local environment");
            return 2500; // Reasonable ETH price fallback
        }
    }

    try {
        // Create dynamic public client based on target network
        const publicClient = createPublicClient({
            chain: targetNetwork,
            transport: http(getRPCUrl(targetNetwork.id)),
        });

        const DAI = new Token(1, "0x6B175474E89094C44Da98b954EedeAC495271d0F", 18);
        const TOKEN = new Token(
            1,
            targetNetwork.nativeCurrencyTokenAddress || "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2",
            18,
        );
        const pairAddress = Pair.getAddress(TOKEN, DAI) as Address;

        // Check if contract exists on this chain before calling
        const code = await publicClient.getBytecode({ address: pairAddress });
        if (!code || code === "0x") {
            console.log(`ℹ️ [fetchPriceFromUniswap] No pair contract at ${pairAddress}, skipping.`);
            return 0;
        }

        const wagmiConfig = {
            address: pairAddress,
            abi: ABI,
        };

        const reserves = await publicClient.readContract({
            ...wagmiConfig,
            functionName: "getReserves",
        } as any);

        const token0Address = await publicClient.readContract({
            ...wagmiConfig,
            functionName: "token0",
        } as any);

        const token1Address = await publicClient.readContract({
            ...wagmiConfig,
            functionName: "token1",
        } as any);
        const token0 = [TOKEN, DAI].find(token => token.address === token0Address) as Token;
        const token1 = [TOKEN, DAI].find(token => token.address === token1Address) as Token;
        const pair = new Pair(
            CurrencyAmount.fromRawAmount(token0, reserves[0].toString()),
            CurrencyAmount.fromRawAmount(token1, reserves[1].toString()),
        );
        const route = new Route([pair], TOKEN, DAI);
        const price = parseFloat(route.midPrice.toSignificant(6));
        return price;
    } catch (error) {
        console.error(
            `useNativeCurrencyPrice - Error fetching ${targetNetwork.nativeCurrency.symbol} price from Uniswap: `,
            error,
        );
        return 0;
    }
};
