/**
 * GitcoinPassportService.ts
 * Service for interacting with the Gitcoin Passport API
 */

import axios from 'axios';

// Gitcoin Passport API endpoint
const GITCOIN_API_ENDPOINT = 'https://api.scorer.gitcoin.co';

// Types for Gitcoin Passport API responses
interface PassportScore {
    score: number;
    status: 'DONE' | 'PROCESSING' | 'ERROR';
    evidence?: {
        type: string;
        success: boolean;
    };
    error?: string;
}

interface PassportStamp {
    provider: string;
    credential: string;
    verified: boolean;
}

interface Passport {
    address: string;
    stamps: PassportStamp[];
}

interface SigningMessageResponse {
    message: string;
    nonce: string;
}

/**
 * Service for interacting with the Gitcoin Passport API
 */
export class GitcoinPassportService {
    private apiKey: string;
    private scorerId: string;
    private endpoint: string;

    /**
     * Constructor
     * @param apiKey Gitcoin Passport API key
     * @param scorerId Gitcoin Passport Scorer ID (community ID)
     * @param endpoint API endpoint (defaults to production)
     */
    constructor(apiKey: string, scorerId: string = 'memer-dao', endpoint: string = GITCOIN_API_ENDPOINT) {
        this.apiKey = apiKey;
        this.scorerId = scorerId;
        this.endpoint = endpoint;
    }

    /**
     * Get a user's passport score
     * @param address User's Ethereum address
     * @returns Score object
     */
    async getScore(address: string): Promise<PassportScore> {
        try {
            const response = await axios.get(
                `${this.endpoint}/registry/score/${this.scorerId}/${address}`,
                {
                    headers: {
                        'Content-Type': 'application/json',
                        'X-API-Key': this.apiKey,
                    },
                }
            );

            return response.data;
        } catch (error) {
            console.error('Error getting passport score:', error);
            return {
                score: 0,
                status: 'ERROR',
                error: error instanceof Error ? error.message : 'Unknown error',
            };
        }
    }

    /**
     * Submit a passport for scoring
     * @param address User's Ethereum address
     * @param signature Optional signature for verification
     * @param nonce Optional nonce for signature verification
     * @returns Score submission result
     */
    async submitPassport(
        address: string,
        signature?: string,
        nonce?: string
    ): Promise<PassportScore> {
        try {
            const payload: any = {
                address,
                community: this.scorerId,
            };

            // Add signature and nonce if provided
            if (signature && nonce) {
                payload.signature = signature;
                payload.nonce = nonce;
            }

            const response = await axios.post(
                `${this.endpoint}/registry/submit-passport`,
                payload,
                {
                    headers: {
                        'Content-Type': 'application/json',
                        'X-API-Key': this.apiKey,
                    },
                }
            );

            return response.data;
        } catch (error) {
            console.error('Error submitting passport:', error);
            return {
                score: 0,
                status: 'ERROR',
                error: error instanceof Error ? error.message : 'Unknown error',
            };
        }
    }

    /**
     * Get a signing message for passport verification
     * @returns Signing message and nonce
     */
    async getSigningMessage(): Promise<SigningMessageResponse> {
        try {
            const response = await axios.get(
                `${this.endpoint}/registry/signing-message`,
                {
                    headers: {
                        'Content-Type': 'application/json',
                        'X-API-Key': this.apiKey,
                    },
                }
            );

            return response.data;
        } catch (error) {
            console.error('Error getting signing message:', error);
            throw error;
        }
    }

    /**
     * Generate a verification signature for on-chain verification
     * @param address User's Ethereum address
     * @param signer Function to sign messages with the user's wallet
     * @returns Verification data to be submitted on-chain
     */
    async generateVerification(
        address: string,
        signer: (message: string) => Promise<string>
    ): Promise<string> {
        try {
            // 1. Get signing message
            const { message, nonce } = await this.getSigningMessage();

            // 2. Sign the message
            const signature = await signer(message);

            // 3. Submit passport with signature
            const result = await this.submitPassport(address, signature, nonce);

            // 4. If successful, return the signature for on-chain verification
            if (result.status === 'DONE' || result.status === 'PROCESSING') {
                return signature;
            } else {
                throw new Error(result.error || 'Failed to verify passport');
            }
        } catch (error) {
            console.error('Error generating verification:', error);
            throw error;
        }
    }

    /**
     * Wait for passport scoring to complete
     * @param address User's Ethereum address
     * @param maxAttempts Maximum number of attempts
     * @param interval Interval between attempts in ms
     * @returns Final score
     */
    async waitForScoring(
        address: string,
        maxAttempts: number = 10,
        interval: number = 1000
    ): Promise<PassportScore> {
        let attempts = 0;
        let score: PassportScore;

        do {
            score = await this.getScore(address);

            if (score.status === 'DONE' || score.status === 'ERROR') {
                return score;
            }

            // Wait before trying again
            await new Promise(resolve => setTimeout(resolve, interval));
            attempts++;
        } while (attempts < maxAttempts);

        // If we've reached max attempts, return the last score
        return score!;
    }

    /**
     * Check if a user's score meets the minimum requirement
     * @param address User's Ethereum address
     * @param minimumScore Minimum required score
     * @returns Whether the user meets the minimum score
     */
    async meetsMinimumScore(address: string, minimumScore: number): Promise<boolean> {
        const score = await this.getScore(address);
        return score.status === 'DONE' && score.score >= minimumScore;
    }
}

// Create a singleton instance with the provided API key
const GITCOIN_API_KEY = 'FXgjhoMd.mi6xahunwtLctAuKr4CHAAYHdjsv0Ou7';
const SCORER_ID = 'memer-dao'; // Replace with your actual scorer ID if different
export const gitcoinPassportService = new GitcoinPassportService(GITCOIN_API_KEY, SCORER_ID);

export default gitcoinPassportService;
