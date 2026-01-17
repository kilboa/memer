import { useCallback, useEffect, useState, useMemo } from "react";
import {
    Block,
    Hash,
    Transaction,
    TransactionReceipt,
    createTestClient,
    publicActions,
    walletActions,
    webSocket,
} from "viem";
import { decodeTransactionData } from "~~/utils/scaffold-eth";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

const BLOCKS_PER_PAGE = 20;

// Environment-aware WebSocket URL resolution
function getWebSocketUrl(chainId: number): string {
    switch (chainId) {
        case 31337: // Anvil
            return "ws://127.0.0.1:8545";
        case 8453: // Base Mainnet
            return "wss://base-mainnet.g.alchemy.com/v2/" + (process.env.NEXT_PUBLIC_ALCHEMY_API_KEY || "demo");
        case 84532: // Base Sepolia
            return "wss://base-sepolia.g.alchemy.com/v2/" + (process.env.NEXT_PUBLIC_ALCHEMY_API_KEY || "demo");
        default:
            return "ws://127.0.0.1:8545";
    }
}

export const useFetchBlocks = () => {
    const { targetNetwork } = useTargetNetwork();
    const [blocks, setBlocks] = useState<Block[]>([]);
    const [transactionReceipts, setTransactionReceipts] = useState<{
        [key: string]: TransactionReceipt;
    }>({});
    const [currentPage, setCurrentPage] = useState(0);
    const [totalBlocks, setTotalBlocks] = useState(BigInt(0));
    const [error, setError] = useState<Error | null>(null);

    // Create dynamic test client based on target network
    const testClient = useMemo(() => createTestClient({
        chain: targetNetwork,
        mode: targetNetwork.id === 31337 ? "anvil" : "hardhat",
        transport: webSocket(getWebSocketUrl(targetNetwork.id)),
    }).extend(publicActions).extend(walletActions), [targetNetwork]);

    const fetchBlocks = useCallback(async () => {
        setError(null);

        try {
            const blockNumber = await testClient.getBlockNumber();
            setTotalBlocks(blockNumber);

            const startingBlock = blockNumber - BigInt(currentPage * BLOCKS_PER_PAGE);
            const blockNumbersToFetch = Array.from(
                { length: Number(BLOCKS_PER_PAGE < startingBlock + BigInt(1) ? BLOCKS_PER_PAGE : startingBlock + BigInt(1)) },
                (_, i) => startingBlock - BigInt(i),
            );

            const blocksWithTransactions = blockNumbersToFetch.map(async blockNumber => {
                try {
                    return testClient.getBlock({ blockNumber, includeTransactions: true });
                } catch (err) {
                    setError(err instanceof Error ? err : new Error("An error occurred."));
                    throw err;
                }
            });
            const fetchedBlocks = await Promise.all(blocksWithTransactions);

            fetchedBlocks.forEach((block: any) => {
                block.transactions.forEach((tx: any) => decodeTransactionData(tx as Transaction));
            });

            const txReceipts = await Promise.all(
                fetchedBlocks.flatMap((block: any) =>
                    block.transactions.map(async (tx: any) => {
                        try {
                            const receipt = await testClient.getTransactionReceipt({ hash: (tx as Transaction).hash });
                            return { [(tx as Transaction).hash]: receipt };
                        } catch (err) {
                            setError(err instanceof Error ? err : new Error("An error occurred."));
                            throw err;
                        }
                    }),
                ),
            );

            setBlocks(fetchedBlocks);
            setTransactionReceipts(prevReceipts => ({ ...prevReceipts, ...Object.assign({}, ...txReceipts) }));
        } catch (err) {
            setError(err instanceof Error ? err : new Error("An error occurred."));
        }
    }, [currentPage, testClient]);

    useEffect(() => {
        fetchBlocks();
    }, [fetchBlocks]);

    useEffect(() => {
        const handleNewBlock = async (newBlock: any) => {
            try {
                if (currentPage === 0) {
                    if (newBlock.transactions.length > 0) {
                        const transactionsDetails = await Promise.all(
                            newBlock.transactions.map((txHash: string) => testClient.getTransaction({ hash: txHash as Hash })),
                        );
                        newBlock.transactions = transactionsDetails;
                    }

                    newBlock.transactions.forEach((tx: Transaction) => decodeTransactionData(tx as Transaction));

                    const receipts = await Promise.all(
                        newBlock.transactions.map(async (tx: Transaction) => {
                            try {
                                const receipt = await testClient.getTransactionReceipt({ hash: (tx as Transaction).hash });
                                return { [(tx as Transaction).hash]: receipt };
                            } catch (err) {
                                setError(err instanceof Error ? err : new Error("An error occurred fetching receipt."));
                                throw err;
                            }
                        }),
                    );

                    setBlocks(prevBlocks => [newBlock, ...prevBlocks.slice(0, BLOCKS_PER_PAGE - 1)]);
                    setTransactionReceipts(prevReceipts => ({ ...prevReceipts, ...Object.assign({}, ...receipts) }));
                }
                if (newBlock.number) {
                    setTotalBlocks(newBlock.number);
                }
            } catch (err) {
                setError(err instanceof Error ? err : new Error("An error occurred."));
            }
        };

        return testClient.watchBlocks({ onBlock: handleNewBlock, includeTransactions: true });
    }, [currentPage, testClient]);

    return {
        blocks,
        transactionReceipts,
        currentPage,
        totalBlocks,
        setCurrentPage,
        error,
    };
};
