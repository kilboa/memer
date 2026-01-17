import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useDAOStats() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerCharityDAOCoreContract = (deployedContracts as any)[targetNetwork.id]?.memerCharityDAOCore;
    const gitcoinVerifierContract = (deployedContracts as any)[targetNetwork.id]?.gitcoinPassportVerifier;

    // Get total user count
    const { data: totalUsers, isLoading: usersLoading } = useReadContract({
        address: memerCharityDAOCoreContract?.address as `0x${string}`,
        abi: memerCharityDAOCoreContract?.abi,
        functionName: "getUserCount",
        query: {
            enabled: !!memerCharityDAOCoreContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get minimum balance requirement
    const { data: minBalance, isLoading: minBalanceLoading } = useReadContract({
        address: memerCharityDAOCoreContract?.address as `0x${string}`,
        abi: memerCharityDAOCoreContract?.abi,
        functionName: "getMinimumBalance",
        query: {
            enabled: !!memerCharityDAOCoreContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    // Get user's voting power (if connected)
    const { data: userVotingPower, isLoading: votingPowerLoading } = useReadContract({
        address: memerCharityDAOCoreContract?.address as `0x${string}`,
        abi: memerCharityDAOCoreContract?.abi,
        functionName: "getVotingPower",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerCharityDAOCoreContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get user's wallet holding (if connected)
    const { data: userHolding, isLoading: holdingLoading } = useReadContract({
        address: memerCharityDAOCoreContract?.address as `0x${string}`,
        abi: memerCharityDAOCoreContract?.abi,
        functionName: "getWalletHolding",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerCharityDAOCoreContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    // Get human verification status (if connected)
    const { data: isHumanVerified, isLoading: verificationLoading } = useReadContract({
        address: gitcoinVerifierContract?.address as `0x${string}`,
        abi: gitcoinVerifierContract?.abi,
        functionName: "isHumanVerified",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!gitcoinVerifierContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    const isLoading = usersLoading || minBalanceLoading || votingPowerLoading || holdingLoading || verificationLoading;

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    // Calculate user eligibility
    const userBalance = userHolding ? Number(formatUnits(userHolding as unknown as bigint, 18)) : 0;
    const minimumRequired = minBalance ? Number(formatUnits(minBalance as unknown as bigint, 18)) : 0;
    const meetsMinimum = userBalance >= minimumRequired;
    const canVote = Boolean(address && meetsMinimum && isHumanVerified);

    return {
        data: {
            // Global DAO stats
            totalUsers: Number(totalUsers || 0),
            minimumBalance: formatUnits((minBalance as unknown as bigint) || BigInt(0), 18),
            minimumBalanceFormatted: minimumRequired.toLocaleString(),

            // User-specific data (if connected)
            userVotingPower: userVotingPower ? formatUnits(userVotingPower as unknown as bigint, 18) : "0",
            userBalance: formatUnits((userHolding as unknown as bigint) || BigInt(0), 18),
            userBalanceFormatted: userBalance.toLocaleString(),
            isHumanVerified: Boolean(isHumanVerified),
            meetsMinimum,
            canVote,

            // Calculated stats
            votingPowerPercentage: userVotingPower && totalUsers ?
                (Number(formatUnits(userVotingPower as unknown as bigint, 18)) / Number(totalUsers)) * 100 : 0,
        },
        isLoading: false,
        error: null,
    };
}
