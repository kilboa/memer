import { useEffect, useState } from "react";
import { useAccount, useSwitchChain, useChainId } from "wagmi";

/**
 * Automatically prompts user to switch to the target chain if connected on wrong chain
 * @param targetChainId - The expected chain ID for this deployment
 */
export const useAutoSwitchChain = (targetChainId: number) => {
    const { isConnected, address } = useAccount();
    const currentChainId = useChainId();
    const { switchChain, isPending } = useSwitchChain();
    const [hasPrompted, setHasPrompted] = useState(false);
    const [userDeclined, setUserDeclined] = useState(false);

    useEffect(() => {
        // Only prompt once per session per address
        if (!isConnected || !address) {
            setHasPrompted(false);
            setUserDeclined(false);
            return;
        }

        // Don't prompt if already on correct chain
        if (currentChainId === targetChainId) {
            setHasPrompted(false);
            setUserDeclined(false);
            return;
        }

        // Don't re-prompt if user already declined or we already prompted
        if (hasPrompted || userDeclined || isPending) {
            return;
        }

        // Auto-request chain switch
        setHasPrompted(true);

        setTimeout(() => {
            try {
                switchChain(
                    { chainId: targetChainId },
                    {
                        onError: () => {
                            setUserDeclined(true);
                        },
                        onSuccess: () => {
                            setHasPrompted(false);
                            setUserDeclined(false);
                        },
                    }
                );
            } catch (e) {
                console.error("Error requesting chain switch:", e);
                setUserDeclined(true);
            }
        }, 800); // Small delay to let connection stabilize
    }, [isConnected, address, currentChainId, targetChainId, hasPrompted, userDeclined, isPending, switchChain]);

    return {
        isOnTargetChain: currentChainId === targetChainId,
        needsChainSwitch: isConnected && currentChainId !== targetChainId,
        isSwitching: isPending,
        currentChainId,
        targetChainId,
    };
};
