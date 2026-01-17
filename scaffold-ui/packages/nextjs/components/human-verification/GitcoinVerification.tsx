import React, { useState, useEffect } from 'react';
import { useAccount, useChainId } from 'wagmi';
import { usePublicClient, useWalletClient } from 'wagmi';
import { Address } from '~~/components/scaffold-eth';
import { gitcoinPassportService } from '~~/services/gitcoin-passport/GitcoinPassportService';
import deployedContracts from '~~/contracts/deployedContracts';
import { notification } from '~~/utils/scaffold-eth/notification';

// Type definition for contract objects in deployedContracts
interface ContractInfo {
    address: string;
    abi: any[];
    [key: string]: any; // Allow for other properties
}

// Type for the deployedContracts structure
type DeployedContracts = {
    [chainId: number]: {
        [contractName: string]: ContractInfo;
    };
};

// ABI snippets for the contracts - replace with your actual ABIs
const GitcoinPassportVerifier_ABI = [
    "function isHumanVerified(address user) view returns (bool)",
    "function verifyHuman(address user, bytes calldata signature) returns (bool)",
    "function s_minimumScore() view returns (uint256)",
];

const MemerCharityDAO_ABI = [
    "function verifyHuman(address user, bytes calldata verificationData)",
    "function getHumanVerifier() view returns (address)",
];

// Minimum score required for verification (from deployment reference)
const DEFAULT_MINIMUM_SCORE = 15;

export function GitcoinVerification() {
    const { address } = useAccount();
    const chainId = useChainId();
    const publicClient = usePublicClient();
    const { data: walletClient } = useWalletClient();

    const [isVerifying, setIsVerifying] = useState(false);
    const [isVerified, setIsVerified] = useState(false);
    const [error, setError] = useState('');
    const [verifierAddress, setVerifierAddress] = useState<string | null>(null);
    const [daoAddress, setDaoAddress] = useState<string | null>(null);
    const [minimumScore, setMinimumScore] = useState<number>(DEFAULT_MINIMUM_SCORE);
    const [currentScore, setCurrentScore] = useState<number | null>(null);
    const [loadingScore, setLoadingScore] = useState(false);

    // Function to get contract addresses from deployedContracts
    const getContractAddresses = () => {
        if (!chainId) return;

        const contracts = deployedContracts[chainId as unknown as keyof typeof deployedContracts];
        if (!contracts) {
            // Silently return - contracts may still be loading
            return;
        }

        // Look for MemerCharityDAO contract
        const daoContract = Object.entries(contracts).find(([name]) =>
            name.includes('MemerCharityDAO') || name.includes('CharityDAO')
        ) as [string, ContractInfo] | undefined;

        if (daoContract) {
            setDaoAddress(daoContract[1].address);
        }

        // Look for GitcoinPassportVerifier contract
        const verifierContract = Object.entries(contracts).find(([name]) =>
            name.includes('GitcoinPassportVerifier')
        ) as [string, ContractInfo] | undefined;

        if (verifierContract) {
            setVerifierAddress(verifierContract[1].address);
        }
    };

    // Function to fetch the verifier address from the DAO contract
    const fetchVerifierAddress = async () => {
        if (!daoAddress || !publicClient) return;

        try {
            const verifier = await publicClient.readContract({
                address: daoAddress as `0x${string}`,
                abi: MemerCharityDAO_ABI,
                functionName: 'getHumanVerifier',
            } as any);

            setVerifierAddress(verifier as string);
        } catch (err) {
            console.error('Error fetching verifier address:', err);
            notification.error('Error fetching verifier address. Please try again later.');
        }
    };

    // Function to fetch the minimum score from the verifier contract
    const fetchMinimumScore = async () => {
        if (!verifierAddress || !publicClient) return;

        try {
            const score = await publicClient.readContract({
                address: verifierAddress as `0x${string}`,
                abi: GitcoinPassportVerifier_ABI,
                functionName: 's_minimumScore',
            } as any);

            setMinimumScore(Number(score));
        } catch (err) {
            console.error('Error fetching minimum score:', err);
            // Keep the default minimum score
        }
    };

    // Function to fetch the user's current Gitcoin Passport score
    const fetchCurrentScore = async () => {
        if (!address) return;

        setLoadingScore(true);
        try {
            const scoreData = await gitcoinPassportService.getScore(address);
            if (scoreData.status === 'DONE') {
                setCurrentScore(scoreData.score);
            } else if (scoreData.status === 'ERROR') {
                console.warn('Error fetching score:', scoreData.error);
                setCurrentScore(null);
            } else {
                // Status is PROCESSING, wait for it to complete
                const finalScore = await gitcoinPassportService.waitForScoring(address);
                if (finalScore.status === 'DONE') {
                    setCurrentScore(finalScore.score);
                }
            }
        } catch (err) {
            console.error('Error fetching current score:', err);
            setCurrentScore(null);
        } finally {
            setLoadingScore(false);
        }
    };

    // Initialize contract addresses
    useEffect(() => {
        if (chainId) {
            getContractAddresses();
        }
    }, [chainId]);

    // Fetch verifier address if not directly found in deployedContracts
    useEffect(() => {
        if (daoAddress && !verifierAddress && publicClient) {
            fetchVerifierAddress();
        }
    }, [daoAddress, verifierAddress, publicClient]);

    // Fetch minimum score once verifier address is available
    useEffect(() => {
        if (verifierAddress && publicClient) {
            fetchMinimumScore();
        }
    }, [verifierAddress, publicClient]);

    // Check if user is already verified
    const checkVerificationStatus = async () => {
        if (!address || !verifierAddress || !publicClient) return;

        try {
            const verified = await publicClient.readContract({
                address: verifierAddress as `0x${string}`,
                abi: GitcoinPassportVerifier_ABI,
                functionName: 'isHumanVerified',
                args: [address],
            } as any);

            setIsVerified(verified as boolean);

            // If user is not verified, fetch their current score
            if (!(verified as boolean)) {
                fetchCurrentScore();
            }
        } catch (err) {
            console.error('Error checking verification status:', err);
            setError('Failed to check verification status. Please try again later.');
        }
    };

    // Trigger verification process
    const verifyWithGitcoin = async () => {
        if (!address || !daoAddress || !walletClient) {
            notification.error('Wallet not connected or contracts not loaded');
            return;
        }

        setIsVerifying(true);
        setError('');

        try {
            // 1. Generate verification from Gitcoin
            const signMessage = async (message: string): Promise<string> => {
                return await walletClient.signMessage({
                    message,
                    account: walletClient.account!,
                });
            };

            notification.info('Please sign the message to verify your Gitcoin Passport');

            const verification = await gitcoinPassportService.generateVerification(address, signMessage);

            notification.info('Submitting verification to the blockchain...');

            // 2. Submit to the DAO for on-chain verification
            const hash = await walletClient.writeContract({
                address: daoAddress as `0x${string}`,
                abi: MemerCharityDAO_ABI,
                functionName: 'verifyHuman',
                args: [address, verification],
            } as any);

            notification.success('Verification transaction submitted!');
            console.log('Verification transaction submitted:', hash);

            // 3. Check updated status after a short delay to allow transaction to be mined
            notification.info('Waiting for transaction confirmation...');
            setTimeout(async () => {
                await checkVerificationStatus();
                if (isVerified) {
                    notification.success('Verification successful! You are now verified as a human.');
                } else {
                    notification.warning('Verification may still be processing. Please check back in a few minutes.');
                }
            }, 5000);

        } catch (err: any) {
            console.error('Verification error:', err);

            // Provide more specific error messages
            if (err.message?.includes('user rejected')) {
                setError('You rejected the signature request. Please try again and approve the signature.');
                notification.error('Signature rejected');
            } else if (err.message?.includes('insufficient score')) {
                setError(`Your Gitcoin Passport score is too low. You need a minimum score of ${minimumScore}.`);
                notification.error('Insufficient Passport score');
            } else {
                setError(err.message || 'Verification failed. Please try again later.');
                notification.error('Verification failed');
            }
        } finally {
            setIsVerifying(false);
        }
    };

    // Check status on component mount and when address or verifier changes
    useEffect(() => {
        if (address && verifierAddress) {
            checkVerificationStatus();
        }
    }, [address, verifierAddress]);

    // Render score explanation
    const renderScoreExplanation = () => {
        return (
            <div className="mt-4 p-4 bg-base-200 rounded-lg">
                <h3 className="text-lg font-semibold mb-2">Understanding Gitcoin Passport Scores</h3>

                <p className="mb-2">
                    The Gitcoin Passport score is a measure of your unique humanity, calculated based on the
                    "stamps" you collect by verifying your identity across various platforms.
                </p>

                <div className="mb-2">
                    <span className="font-semibold">Minimum required score: </span>
                    <span className="badge badge-primary">{minimumScore}</span>
                </div>

                {currentScore !== null && (
                    <div className="mb-2">
                        <span className="font-semibold">Your current score: </span>
                        <span className={`badge ${currentScore >= minimumScore ? 'badge-success' : 'badge-warning'}`}>
                            {currentScore}
                        </span>
                    </div>
                )}

                <h4 className="font-semibold mt-3 mb-1">How to increase your score:</h4>
                <ul className="list-disc pl-5 space-y-1">
                    <li>Connect your social accounts (GitHub, Twitter, Google, etc.)</li>
                    <li>Verify your identity with BrightID</li>
                    <li>Connect accounts that are well-established (older accounts get higher scores)</li>
                    <li>Add more stamps - each verified platform increases your score</li>
                </ul>

                <div className="mt-3">
                    <a
                        href="https://passport.gitcoin.co"
                        target="_blank"
                        rel="noopener noreferrer"
                        className="link link-primary"
                    >
                        Visit Gitcoin Passport to add more stamps →
                    </a>
                </div>
            </div>
        );
    };

    return (
        <div className="bg-base-100 p-6 rounded-lg shadow-md">
            <h2 className="text-2xl font-bold mb-4">Human Verification</h2>

            {isVerified ? (
                <div className="verified-status">
                    <div className="flex items-center gap-2 text-success">
                        <svg xmlns="http://www.w3.org/2000/svg" className="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M5 13l4 4L19 7" />
                        </svg>
                        <span className="font-semibold">Verified Human</span>
                    </div>
                    <p className="mt-2">
                        Your account has been verified as a unique human. You can now participate in governance
                        and other activities that require human verification.
                    </p>
                </div>
            ) : (
                <div className="verification-panel">
                    <p className="mb-4">
                        Verify your identity using Gitcoin Passport to participate in governance.
                        You'll need stamps from providers like Google, GitHub, or Twitter to achieve
                        a minimum score of <span className="font-semibold">{minimumScore}</span>.
                    </p>

                    {loadingScore ? (
                        <div className="flex items-center gap-2 mb-4">
                            <span className="loading loading-spinner loading-sm"></span>
                            <span>Checking your Passport score...</span>
                        </div>
                    ) : currentScore !== null ? (
                        <div className="mb-4">
                            <span className="font-semibold">Your current score: </span>
                            <span className={`badge ${currentScore >= minimumScore ? 'badge-success' : 'badge-warning'}`}>
                                {currentScore}
                            </span>
                            {currentScore < minimumScore && (
                                <p className="text-warning text-sm mt-1">
                                    Your score is below the minimum requirement. Please add more stamps to your Passport.
                                </p>
                            )}
                        </div>
                    ) : null}

                    <div className="flex flex-col gap-4">
                        <button
                            onClick={verifyWithGitcoin}
                            disabled={isVerifying || !daoAddress || !verifierAddress}
                            className="btn btn-primary"
                        >
                            {isVerifying ? (
                                <>
                                    <span className="loading loading-spinner loading-sm"></span>
                                    Verifying...
                                </>
                            ) : 'Verify with Gitcoin Passport'}
                        </button>

                        {error && <p className="text-error">{error}</p>}

                        <a
                            href="https://passport.gitcoin.co"
                            target="_blank"
                            rel="noopener noreferrer"
                            className="text-primary hover:underline"
                        >
                            Need a Gitcoin Passport? Get one here →
                        </a>
                    </div>

                    {renderScoreExplanation()}
                </div>
            )}

            {address && (
                <div className="mt-4 pt-4 border-t border-base-300">
                    <div className="text-sm">
                        <span className="font-semibold">Your address:</span>{" "}
                        <Address address={address} />
                    </div>
                    {verifierAddress && (
                        <div className="text-sm mt-1">
                            <span className="font-semibold">Verifier contract:</span>{" "}
                            <Address address={verifierAddress} />
                        </div>
                    )}
                </div>
            )}
        </div>
    );
}

export default GitcoinVerification;
