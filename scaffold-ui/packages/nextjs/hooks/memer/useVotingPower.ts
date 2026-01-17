import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useVotingPower() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerCharityDAOContract = (deployedContracts as any)[targetNetwork.id]?.memerCharityDAOCore;
    const gitcoinVerifierContract = (deployedContracts as any)[targetNetwork.id]?.gitcoinPassportVerifier;

    const { data: votingPower, isLoading: powerLoading, error: powerError } = useReadContract({
        address: memerCharityDAOContract?.address as `0x${string}`,
        abi: memerCharityDAOContract?.abi,
        functionName: "getVotingPower",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!memerCharityDAOContract,
            refetchInterval: 120000, // 2 minutes
        },
    });

    const { data: humanVerified, isLoading: verificationLoading } = useReadContract({
        address: gitcoinVerifierContract?.address as `0x${string}`,
        abi: gitcoinVerifierContract?.abi,
        functionName: "isHumanVerified",
        args: address ? [address] : undefined,
        query: {
            enabled: !!address && !!gitcoinVerifierContract,
            refetchInterval: 300000, // 5 minutes
        },
    });

    const isLoading = powerLoading || verificationLoading;

    if (!address) {
        return {
            data: null,
            isLoading: false,
            error: null,
        };
    }

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    if (powerError) {
        return {
            data: null,
            isLoading: false,
            error: powerError,
        };
    }

    return {
        data: {
            power: votingPower ? formatUnits(votingPower as unknown as bigint, 18) : "0",
            humanVerified: Boolean(humanVerified),
        },
        isLoading: false,
        error: null,
    };
}
