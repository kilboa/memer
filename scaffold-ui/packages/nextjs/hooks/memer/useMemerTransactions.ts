import { useState, useEffect } from "react";
import { usePublicClient, useAccount } from "wagmi";
import { Address, formatEther, getAddress } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

interface MemerTransaction {
    hash: string;
    blockNumber: bigint;
    timestamp: number;
    from: Address;
    to: Address;
    value: string;
    type: 'transfer' | 'mint' | 'burn' | 'approve' | 'other';
    tokenAmount?: string;
    gasUsed: bigint;
    gasPrice: bigint;
}

export function useMemerTransactions(userAddress?: Address) {
    const { targetNetwork } = useTargetNetwork();
    const { address: connectedAddress } = useAccount();
    const publicClient = usePublicClient();

    const [transactions, setTransactions] = useState<MemerTransaction[]>([]);
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);

    // Get MEMER contract address
    const memerCoreContract = (deployedContracts as any).memerCore;
    const filterAddress = userAddress || connectedAddress;

    useEffect(() => {
        if (!publicClient || !memerCoreContract || !filterAddress) return;

        const fetchMemerTransactions = async () => {
            try {
                setIsLoading(true);
                setError(null);

                // Get the latest block number
                const latestBlock = await publicClient.getBlockNumber();
                const fromBlock = latestBlock - BigInt(1000); // Look at last 1000 blocks

                // Get Transfer events for the MEMER token
                const transferLogs = await publicClient.getLogs({
                    address: memerCoreContract.address as Address,
                    event: {
                        type: 'event',
                        name: 'Transfer',
                        inputs: [
                            { name: 'from', type: 'address', indexed: true },
                            { name: 'to', type: 'address', indexed: true },
                            { name: 'value', type: 'uint256', indexed: false }
                        ]
                    },
                    fromBlock,
                    toBlock: 'latest'
                });

                // Filter logs for the connected user (either sender or receiver)
                const userLogs = transferLogs.filter(log => {
                    const from = log.args?.from as Address;
                    const to = log.args?.to as Address;
                    return from === filterAddress || to === filterAddress;
                });

                // Convert logs to transaction objects
                const memerTxs: MemerTransaction[] = [];

                for (const log of userLogs.slice(0, 50)) { // Limit to 50 most recent
                    try {
                        const tx = await publicClient.getTransaction({ hash: log.transactionHash });
                        const receipt = await publicClient.getTransactionReceipt({ hash: log.transactionHash });
                        const block = await publicClient.getBlock({ blockNumber: log.blockNumber });

                        const from = log.args?.from as Address;
                        const to = log.args?.to as Address;
                        const value = log.args?.value as bigint;

                        // Determine transaction type
                        let type: MemerTransaction['type'] = 'transfer';
                        if (from === '0x0000000000000000000000000000000000000000') {
                            type = 'mint';
                        } else if (to === '0x0000000000000000000000000000000000000000') {
                            type = 'burn';
                        }

                        memerTxs.push({
                            hash: log.transactionHash,
                            blockNumber: log.blockNumber,
                            timestamp: Number(block.timestamp) * 1000,
                            from: tx.from,
                            to: tx.to || '0x0000000000000000000000000000000000000000',
                            value: formatEther(tx.value),
                            type,
                            tokenAmount: formatEther(value),
                            gasUsed: receipt.gasUsed,
                            gasPrice: tx.gasPrice || BigInt(0)
                        });
                    } catch (txError) {
                        console.warn('Error fetching transaction details:', txError);
                    }
                }

                // Sort by block number (most recent first)
                memerTxs.sort((a, b) => Number(b.blockNumber - a.blockNumber));

                setTransactions(memerTxs);
            } catch (err) {
                console.error('Error fetching MEMER transactions:', err);
                setError('Failed to fetch MEMER transactions');
            } finally {
                setIsLoading(false);
            }
        };

        fetchMemerTransactions();
    }, [publicClient, memerCoreContract, filterAddress, targetNetwork.id]);

    return {
        transactions,
        isLoading,
        error,
        refetch: () => {
            if (publicClient && memerCoreContract && filterAddress) {
                // Trigger refetch by updating a dependency
                setTransactions([]);
            }
        }
    };
}

// Hook to get all MEMER transactions (not filtered by user)
export function useAllMemerTransactions() {
    const { targetNetwork } = useTargetNetwork();
    const publicClient = usePublicClient();

    const [transactions, setTransactions] = useState<MemerTransaction[]>([]);
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);

    const memerCoreContract = (deployedContracts as any).memerCore;

    useEffect(() => {
        // DEBUG: Removed console.log for production
        if (!publicClient || !memerCoreContract) {
            return;
        }

        const fetchAllMemerTransactions = async () => {
            try {
                setIsLoading(true);
                setError(null);

                const latestBlock = await publicClient.getBlockNumber();

                // Chain-conditional block range limits
                let fromBlock: bigint;
                let toBlock: bigint | 'latest';

                if (targetNetwork.id === 31337) {
                    // Anvil: Limited to 500 block range, search RECENT blocks where deployments likely happened
                    // Since Anvil is at block 33M+, deployments happened recently, not at genesis
                    fromBlock = latestBlock - BigInt(499);
                    toBlock = latestBlock;
                } else {
                    // Base mainnet/testnet: Can query larger ranges
                    fromBlock = latestBlock - BigInt(10000); // Last 10k blocks for performance
                    toBlock = 'latest';
                }

                const transferLogs = await publicClient.getLogs({
                    address: memerCoreContract.address as Address,
                    event: {
                        type: 'event',
                        name: 'Transfer',
                        inputs: [
                            { name: 'from', type: 'address', indexed: true },
                            { name: 'to', type: 'address', indexed: true },
                            { name: 'value', type: 'uint256', indexed: false }
                        ]
                    },
                    fromBlock,
                    toBlock
                });

                const memerTxs: MemerTransaction[] = [];

                for (const log of transferLogs.slice(0, 20)) { // Limit to 20 most recent
                    try {
                        const tx = await publicClient.getTransaction({ hash: log.transactionHash });
                        const receipt = await publicClient.getTransactionReceipt({ hash: log.transactionHash });
                        const block = await publicClient.getBlock({ blockNumber: log.blockNumber });

                        const from = log.args?.from as Address;
                        const to = log.args?.to as Address;
                        const value = log.args?.value as bigint;

                        let type: MemerTransaction['type'] = 'transfer';
                        if (from === '0x0000000000000000000000000000000000000000') {
                            type = 'mint';
                        } else if (to === '0x0000000000000000000000000000000000000000') {
                            type = 'burn';
                        }

                        memerTxs.push({
                            hash: log.transactionHash,
                            blockNumber: log.blockNumber,
                            timestamp: Number(block.timestamp) * 1000,
                            from: tx.from,
                            to: tx.to || '0x0000000000000000000000000000000000000000',
                            value: formatEther(tx.value),
                            type,
                            tokenAmount: formatEther(value),
                            gasUsed: receipt.gasUsed,
                            gasPrice: tx.gasPrice || BigInt(0)
                        });
                    } catch (txError) {
                        console.warn('Error fetching transaction details:', txError);
                    }
                }

                memerTxs.sort((a, b) => Number(b.blockNumber - a.blockNumber));

                setTransactions(memerTxs);
            } catch (err) {
                console.error('❌ Error fetching all MEMER transactions:', err);
                setError('Failed to fetch MEMER transactions');
            } finally {
                setIsLoading(false);
            }
        };

        fetchAllMemerTransactions();
    }, [publicClient, memerCoreContract, targetNetwork.id]);

    return {
        transactions,
        isLoading,
        error
    };
}
