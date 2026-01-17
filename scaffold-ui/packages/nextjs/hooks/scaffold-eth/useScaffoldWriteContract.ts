import { useState } from "react";
import { useTargetNetwork } from "./useTargetNetwork";
import { Abi, ExtractAbiFunctionNames } from "abitype";
import { Config, UseWriteContractParameters, useAccount, useWriteContract } from "wagmi";
import { useDeployedContractInfo, useTransactor } from "~~/hooks/scaffold-eth";
import { notification } from "~~/utils/scaffold-eth";
import {
    ContractAbi,
    ContractName,
    ScaffoldWriteContractOptions,
    ScaffoldWriteContractVariables,
} from "~~/utils/scaffold-eth/contract";

/**
 * Wrapper around wagmi's useWriteContract hook which automatically loads (by name) the contract ABI and address from
 * the contracts present in deployedContracts.ts & externalContracts.ts corresponding to targetNetworks configured in scaffold.config.ts
 * @param contractName - name of the contract to be written to
 * @param writeContractParams - wagmi's useWriteContract parameters
 */
export const useScaffoldWriteContract = <TContractName extends ContractName>(
    contractName: TContractName,
    writeContractParams?: UseWriteContractParameters,
) => {
    const { chain } = useAccount();
    const writeTx = useTransactor();
    const [isMining, setIsMining] = useState(false);
    const { targetNetwork } = useTargetNetwork();

    const wagmiContractWrite = useWriteContract(writeContractParams);

    const { data: deployedContractData } = useDeployedContractInfo(contractName);

    const sendContractWriteAsyncTx = async <
        TFunctionName extends ExtractAbiFunctionNames<ContractAbi<TContractName> & Abi, "nonpayable" | "payable">,
    >(
        variables: ScaffoldWriteContractVariables<TContractName, TFunctionName>,
        options?: ScaffoldWriteContractOptions,
    ) => {
        if (!deployedContractData) {
            notification.error("Target Contract is not deployed, did you forget to run `yarn deploy`?");
            return;
        }

        if (!chain?.id) {
            notification.error("Please connect your wallet");
            return;
        }
        if (chain?.id !== targetNetwork.id) {
            notification.error("You are on the wrong network");
            return;
        }

        try {
            setIsMining(true);
            const { blockConfirmations, onBlockConfirmation, ...mutateOptions } = options || {};
            const makeWriteWithParams = () =>
                wagmiContractWrite.writeContractAsync(
                    {
                        abi: (deployedContractData as any).abi as Abi,
                        address: (deployedContractData as any).address,
                        ...variables,
                    } as any,
                    mutateOptions as any,
                );
            const writeTxResult = await writeTx(makeWriteWithParams, { blockConfirmations, onBlockConfirmation });

            return writeTxResult;
        } catch (e: any) {
            throw e;
        } finally {
            setIsMining(false);
        }
    };

    const sendContractWriteTx = <
        TContractName extends ContractName,
        TFunctionName extends ExtractAbiFunctionNames<ContractAbi<TContractName> & Abi, "nonpayable" | "payable">,
    >(
        variables: ScaffoldWriteContractVariables<TContractName, TFunctionName>,
        options?: Omit<ScaffoldWriteContractOptions, "onBlockConfirmation" | "blockConfirmations">,
    ) => {
        if (!deployedContractData) {
            notification.error("Target Contract is not deployed, did you forget to run `yarn deploy`?");
            return;
        }
        if (!chain?.id) {
            notification.error("Please connect your wallet");
            return;
        }
        if (chain?.id !== targetNetwork.id) {
            notification.error("You are on the wrong network");
            return;
        }

        wagmiContractWrite.writeContract(
            {
                abi: (deployedContractData as any).abi as Abi,
                address: (deployedContractData as any).address,
                ...variables,
            } as any,
            options as any,
        );
    };

    return {
        ...wagmiContractWrite,
        isMining,
        // Overwrite wagmi's writeContactAsync
        writeContractAsync: sendContractWriteAsyncTx,
        // Overwrite wagmi's writeContract
        writeContract: sendContractWriteTx,
    };
};
