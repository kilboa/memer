"use client";

import { useEffect, useState } from "react";
import { AddressLogsTab } from "./AddressLogsTab";
import { createPublicClient, http } from "viem";
import { hardhat } from "viem/chains";

type AddressCodeTabProps = {
    bytecode: string;
    assembly: string;
};

type PageProps = {
    address: string;
    contractData?: AddressCodeTabProps | null;
};

/**
 * Contract tabs component for displaying different views of a contract
 * This is a simplified version that doesn't rely on all the hooks
 */
export const ContractTabs = ({ address, contractData }: PageProps) => {
    const [activeTab, setActiveTab] = useState("transactions");
    const [isContract, setIsContract] = useState(false);

    // Create a public client for interacting with the blockchain
    const publicClient = createPublicClient({
        chain: hardhat,
        transport: http(),
    });

    useEffect(() => {
        const checkIsContract = async () => {
            try {
                const contractCode = await publicClient.getBytecode({ address: address as `0x${string}` });
                setIsContract(contractCode !== undefined && contractCode !== "0x");
            } catch (error) {
                console.error("Error checking if address is a contract:", error);
                setIsContract(false);
            }
        };

        checkIsContract();
    }, [address, publicClient]);

    return (
        <>
            {isContract && (
                <div className="tabs tabs-lifted w-min">
                    <button
                        className={`tab ${activeTab === "transactions" ? "tab-active" : ""}`}
                        onClick={() => setActiveTab("transactions")}
                    >
                        Transactions
                    </button>
                    <button
                        className={`tab ${activeTab === "code" ? "tab-active" : ""}`}
                        onClick={() => setActiveTab("code")}
                    >
                        Code
                    </button>
                    <button
                        className={`tab  ${activeTab === "storage" ? "tab-active" : ""}`}
                        onClick={() => setActiveTab("storage")}
                    >
                        Storage
                    </button>
                    <button
                        className={`tab  ${activeTab === "logs" ? "tab-active" : ""}`}
                        onClick={() => setActiveTab("logs")}
                    >
                        Logs
                    </button>
                </div>
            )}
            {activeTab === "transactions" && (
                <div className="pt-4">
                    <p>Transaction data would be displayed here.</p>
                </div>
            )}
            {activeTab === "code" && contractData && (
                <div className="pt-4">
                    <h3 className="font-bold text-lg mb-2">Bytecode</h3>
                    <pre className="mockup-code overflow-auto max-h-[300px] mb-4">
                        <code className="px-5 whitespace-pre-wrap break-words">{contractData.bytecode}</code>
                    </pre>
                    <h3 className="font-bold text-lg mb-2">Assembly</h3>
                    <pre className="mockup-code overflow-auto max-h-[300px]">
                        <code className="px-5 whitespace-pre-wrap break-words">{contractData.assembly}</code>
                    </pre>
                </div>
            )}
            {activeTab === "storage" && (
                <div className="pt-4">
                    <p>Storage data would be displayed here.</p>
                </div>
            )}
            {activeTab === "logs" && <AddressLogsTab address={address as `0x${string}`} />}
        </>
    );
};
