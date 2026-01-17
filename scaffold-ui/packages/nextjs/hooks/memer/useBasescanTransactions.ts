import { useState, useEffect } from "react";
import { useAccount } from "wagmi";

interface BasescanTransaction {
    blockNumber: string;
    timeStamp: string;
    hash: string;
    from: string;
    to: string;
    value: string;
    contractAddress: string;
    tokenName: string;
    tokenSymbol: string;
    tokenDecimal: string;
    transactionIndex: string;
    gas: string;
    gasPrice: string;
    gasUsed: string;
    cumulativeGasUsed: string;
    confirmations: string;
}

interface FormattedTransaction {
    hash: string;
    blockNumber: bigint;
    timestamp: number;
    from: string;
    to: string;
    value: string;
    tokenAmount: string;
    type: 'transfer' | 'mint' | 'burn';
}

export function useBasescanTransactions(tokenAddress?: string) {
    const { address } = useAccount();
    const [transactions, setTransactions] = useState<FormattedTransaction[]>([]);
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);

    useEffect(() => {
        if (!address || !tokenAddress) {
            setTransactions([]);
            return;
        }

        const fetchTransactions = async () => {
            setIsLoading(true);
            setError(null);

            try {
                // Check if API key is configured
                const apiKey = process.env.NEXT_PUBLIC_BASESCAN_API_KEY;
                if (!apiKey) {
                    setError("Basescan API key not configured");
                    setIsLoading(false);
                    return;
                }

                // Using Basescan API V2 (Base network) - requires API key and chainid
                // Free tier: 5 calls/sec, 100k calls/day
                // Base mainnet chainid: 8453
                const url = `https://api.basescan.org/v2/api?chainid=8453&module=account&action=tokentx&contractaddress=${tokenAddress}&address=${address}&page=1&offset=100&sort=desc&apikey=${apiKey}`;

                const response = await fetch(url);
                const data = await response.json();

                if (data.status === "1" && Array.isArray(data.result)) {
                    const formatted: FormattedTransaction[] = data.result.map((tx: BasescanTransaction) => {
                        // Determine transaction type
                        let type: 'transfer' | 'mint' | 'burn' = 'transfer';
                        if (tx.from === '0x0000000000000000000000000000000000000000') {
                            type = 'mint';
                        } else if (tx.to === '0x0000000000000000000000000000000000000000') {
                            type = 'burn';
                        }

                        // Format token amount (divide by decimals)
                        const decimals = parseInt(tx.tokenDecimal || '18');
                        const amount = BigInt(tx.value) / BigInt(10 ** decimals);

                        return {
                            hash: tx.hash,
                            blockNumber: BigInt(tx.blockNumber),
                            timestamp: parseInt(tx.timeStamp) * 1000, // Convert to milliseconds
                            from: tx.from,
                            to: tx.to,
                            value: tx.value,
                            tokenAmount: amount.toString(),
                            type
                        };
                    });

                    setTransactions(formatted);
                } else {
                    // No transactions found or API error
                    setTransactions([]);
                    if (data.message && data.message !== "No transactions found") {
                        setError(data.message);
                    }
                }
            } catch (err) {
                console.error("Error fetching Basescan transactions:", err);
                setError("Failed to fetch transactions from Basescan");
                setTransactions([]);
            } finally {
                setIsLoading(false);
            }
        };

        fetchTransactions();
    }, [address, tokenAddress]);

    return {
        transactions,
        isLoading,
        error
    };
}

// Hook for getting all recent MEMER token transfers (network activity)
export function useBasescanNetworkActivity(tokenAddress?: string, limit: number = 50) {
    const [transactions, setTransactions] = useState<FormattedTransaction[]>([]);
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);

    useEffect(() => {
        if (!tokenAddress) {
            setTransactions([]);
            return;
        }

        const fetchNetworkActivity = async () => {
            setIsLoading(true);
            setError(null);

            try {
                // Check if API key is configured
                const apiKey = process.env.NEXT_PUBLIC_BASESCAN_API_KEY;
                if (!apiKey) {
                    setError("Basescan API key not configured");
                    setIsLoading(false);
                    return;
                }

                // Get recent token transfers for the contract - requires API key (V2 API)
                // Base mainnet chainid: 8453
                const url = `https://api.basescan.org/v2/api?chainid=8453&module=account&action=tokentx&contractaddress=${tokenAddress}&page=1&offset=${limit}&sort=desc&apikey=${apiKey}`;

                const response = await fetch(url);
                const data = await response.json();

                if (data.status === "1" && Array.isArray(data.result)) {
                    const formatted: FormattedTransaction[] = data.result.map((tx: BasescanTransaction) => {
                        let type: 'transfer' | 'mint' | 'burn' = 'transfer';
                        if (tx.from === '0x0000000000000000000000000000000000000000') {
                            type = 'mint';
                        } else if (tx.to === '0x0000000000000000000000000000000000000000') {
                            type = 'burn';
                        }

                        const decimals = parseInt(tx.tokenDecimal || '18');
                        const amount = BigInt(tx.value) / BigInt(10 ** decimals);

                        return {
                            hash: tx.hash,
                            blockNumber: BigInt(tx.blockNumber),
                            timestamp: parseInt(tx.timeStamp) * 1000,
                            from: tx.from,
                            to: tx.to,
                            value: tx.value,
                            tokenAmount: amount.toString(),
                            type
                        };
                    });

                    setTransactions(formatted);
                } else {
                    setTransactions([]);
                    if (data.message && data.message !== "No transactions found") {
                        setError(data.message);
                    }
                }
            } catch (err) {
                console.error("Error fetching network activity:", err);
                setError("Failed to fetch network activity from Basescan");
                setTransactions([]);
            } finally {
                setIsLoading(false);
            }
        };

        fetchNetworkActivity();
    }, [tokenAddress, limit]);

    return {
        transactions,
        isLoading,
        error
    };
}
