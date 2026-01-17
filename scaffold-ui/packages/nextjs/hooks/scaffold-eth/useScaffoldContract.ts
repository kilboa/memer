import scaffoldConfig from "../../scaffold.config";

/**
 * Gets a deployed contract by contract name and returns a contract instance
 * @param contractName - name of the deployed contract
 */
export const useScaffoldContract = ({ contractName }: { contractName: string }) => {
    // Return a simplified contract object for now
    return {
        data: {
            address: "0x0000000000000000000000000000000000000000",
            abi: [],
        },
    };
};
