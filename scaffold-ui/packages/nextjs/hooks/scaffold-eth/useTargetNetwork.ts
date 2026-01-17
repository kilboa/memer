import { useMemo } from "react";
import scaffoldConfig from "../../scaffold.config";

/**
 * Gets the target network from scaffold.config.
 */
export const useTargetNetwork = () => {
    const targetNetwork = useMemo(() => {
        const network = scaffoldConfig.targetNetworks[0];
        return {
            ...network,
            id: network.id,
        };
    }, []);

    return {
        targetNetwork,
    };
};
