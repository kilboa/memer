import { useAccount, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import deployedContracts from "~~/contracts/deployedContracts";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

export function useDAOProposals() {
    const { address } = useAccount();
    const { targetNetwork } = useTargetNetwork();

    const memerCharityDAOGovernanceContract = (deployedContracts as any)[targetNetwork.id]?.memerCharityDAOGovernanceSimplified;

    const { data: proposalCount, isLoading: countLoading } = useReadContract({
        address: memerCharityDAOGovernanceContract?.address as `0x${string}`,
        abi: memerCharityDAOGovernanceContract?.abi,
        functionName: "getProposalCount",
        query: {
            enabled: !!memerCharityDAOGovernanceContract,
            refetchInterval: 60000, // 1 minute
        },
    });

    // Get the last 10 proposals (or all if less than 10)
    const proposalIds = proposalCount ?
        Array.from({ length: Math.min(Number(proposalCount), 10) }, (_, i) =>
            Number(proposalCount) - i - 1
        ).filter(id => id >= 0) : [];

    // Fetch individual proposals
    const proposalQueries = proposalIds.map(id =>
        useReadContract({
            address: memerCharityDAOGovernanceContract?.address as `0x${string}`,
            abi: memerCharityDAOGovernanceContract?.abi,
            functionName: "getProposal",
            args: [BigInt(id)],
            query: {
                enabled: !!memerCharityDAOGovernanceContract && id >= 0,
                refetchInterval: 120000, // 2 minutes
            },
        })
    );

    // Fetch quorum for each proposal
    const quorumQueries = proposalIds.map(id =>
        useReadContract({
            address: memerCharityDAOGovernanceContract?.address as `0x${string}`,
            abi: memerCharityDAOGovernanceContract?.abi,
            functionName: "getQuorum",
            args: [BigInt(id)],
            query: {
                enabled: !!memerCharityDAOGovernanceContract && id >= 0,
                refetchInterval: 120000, // 2 minutes
            },
        })
    );

    const isLoading = countLoading || proposalQueries.some(q => q.isLoading) || quorumQueries.some(q => q.isLoading);
    const hasError = proposalQueries.some(q => q.error) || quorumQueries.some(q => q.error);

    if (isLoading) {
        return {
            data: null,
            isLoading: true,
            error: null,
        };
    }

    if (hasError) {
        return {
            data: null,
            isLoading: false,
            error: "Failed to load proposals",
        };
    }

    // Process proposals data
    const proposals = proposalIds.map((id, index) => {
        const proposalData = proposalQueries[index]?.data;
        const quorumData = quorumQueries[index]?.data;

        if (!proposalData || !Array.isArray(proposalData)) return null;

        const [
            proposer,
            charityAddress,
            ipfsHash,
            votesFor,
            votesAgainst,
            startTime,
            endTime,
            executed,
            cancelled
        ] = proposalData;

        const now = Math.floor(Date.now() / 1000);
        const startTimeNum = Number(startTime);
        const endTimeNum = Number(endTime);

        let status = "pending";
        if (cancelled) status = "cancelled";
        else if (executed) status = "executed";
        else if (now < startTimeNum) status = "upcoming";
        else if (now >= startTimeNum && now <= endTimeNum) status = "active";
        else if (now > endTimeNum) status = "ended";

        const totalVotes = Number(votesFor) + Number(votesAgainst);
        const quorumRequired = Number(quorumData || 0);
        const quorumMet = totalVotes >= quorumRequired;

        return {
            id,
            proposer: proposer as string,
            charityAddress: charityAddress as string,
            ipfsHash: ipfsHash as string,
            votesFor: formatUnits(votesFor as bigint, 18),
            votesAgainst: formatUnits(votesAgainst as bigint, 18),
            totalVotes: formatUnits(BigInt(totalVotes), 18),
            startTime: startTimeNum,
            endTime: endTimeNum,
            executed: Boolean(executed),
            cancelled: Boolean(cancelled),
            status,
            quorumRequired: formatUnits(BigInt(quorumRequired), 18),
            quorumMet,
            timeRemaining: status === "active" ? Math.max(0, endTimeNum - now) : 0,
        };
    }).filter(Boolean);

    return {
        data: {
            proposals,
            totalCount: Number(proposalCount || 0),
            activeProposals: proposals.filter(p => p?.status === "active"),
            upcomingProposals: proposals.filter(p => p?.status === "upcoming"),
        },
        isLoading: false,
        error: null,
    };
}
