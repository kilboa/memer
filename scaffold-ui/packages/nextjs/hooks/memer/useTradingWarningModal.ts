"use client";

import { useState, useCallback } from "react";
import { toast } from "react-hot-toast";

interface TradingWarningModalState {
    isOpen: boolean;
    dexName: string;
    onContinueCallback?: () => void;
}

const STORAGE_KEY = "memer-trading-warning-dismissed";

export const useTradingWarningModal = () => {
    const [modalState, setModalState] = useState<TradingWarningModalState>({
        isOpen: false,
        dexName: "",
        onContinueCallback: undefined,
    });

    // Check if user has dismissed the warning before
    const hasUserDismissedWarning = useCallback((): boolean => {
        if (typeof window === "undefined") return false;

        try {
            const dismissed = localStorage.getItem(STORAGE_KEY);
            return dismissed === "true";
        } catch (error) {
            console.warn("Failed to read trading warning preference:", error);
            return false;
        }
    }, []);

    // Mark warning as dismissed
    const markWarningAsDismissed = useCallback((): void => {
        if (typeof window === "undefined") return;

        try {
            localStorage.setItem(STORAGE_KEY, "true");
        } catch (error) {
            console.warn("Failed to save trading warning preference:", error);
        }
    }, []);

    // Show the modal
    const showModal = useCallback((dexName: string, onContinue?: () => void) => {
        // If user has already dismissed the warning, proceed directly
        if (hasUserDismissedWarning()) {
            if (onContinue) {
                onContinue();
            }
            return;
        }

        setModalState({
            isOpen: true,
            dexName,
            onContinueCallback: onContinue,
        });
    }, [hasUserDismissedWarning]);

    // Hide the modal
    const hideModal = useCallback(() => {
        setModalState({
            isOpen: false,
            dexName: "",
            onContinueCallback: undefined,
        });
    }, []);

    // Handle continue action
    const handleContinue = useCallback(() => {
        // Mark as dismissed for future sessions
        markWarningAsDismissed();

        // Execute the callback if provided
        if (modalState.onContinueCallback) {
            modalState.onContinueCallback();
        }

        // Show success toast
        toast.success(`Redirecting to ${modalState.dexName}...`, {
            duration: 2000,
            position: "top-center",
        });

        // Hide modal
        hideModal();
    }, [modalState.onContinueCallback, modalState.dexName, markWarningAsDismissed, hideModal]);

    // Handle close action
    const handleClose = useCallback(() => {
        hideModal();

        // Show info toast
        toast("Trading cancelled", {
            duration: 2000,
            position: "top-center",
            icon: "ℹ️",
        });
    }, [hideModal]);

    // Reset user preference (for testing/admin purposes)
    const resetUserPreference = useCallback(() => {
        if (typeof window === "undefined") return;

        try {
            localStorage.removeItem(STORAGE_KEY);
            toast.success("Trading warning preference reset", {
                duration: 2000,
                position: "top-center",
            });
        } catch (error) {
            console.warn("Failed to reset trading warning preference:", error);
            toast.error("Failed to reset preference");
        }
    }, []);

    // Utility function to show modal for specific DEXs
    const showUniswapWarning = useCallback((onContinue?: () => void) => {
        showModal("Uniswap", onContinue);
    }, [showModal]);

    const showAerodromeWarning = useCallback((onContinue?: () => void) => {
        showModal("Aerodrome", onContinue);
    }, [showModal]);

    return {
        // Modal state
        isOpen: modalState.isOpen,
        dexName: modalState.dexName,

        // Actions
        showModal,
        showUniswapWarning,
        showAerodromeWarning,
        hideModal,
        handleContinue,
        handleClose,

        // Utilities
        hasUserDismissedWarning: hasUserDismissedWarning(),
        resetUserPreference,
    };
};

// Hook for scroll-based modal triggering (for trading page)
export const useScrollTriggerModal = () => {
    const [hasTriggered, setHasTriggered] = useState(false);
    const { showModal, hasUserDismissedWarning } = useTradingWarningModal();

    const checkScrollTrigger = useCallback((elementId: string, dexName: string) => {
        if (hasTriggered || hasUserDismissedWarning) return;

        const element = document.getElementById(elementId);
        if (!element) return;

        const rect = element.getBoundingClientRect();
        const isVisible = rect.top < window.innerHeight && rect.bottom > 0;

        if (isVisible) {
            setHasTriggered(true);
            showModal(dexName);
        }
    }, [hasTriggered, hasUserDismissedWarning, showModal]);

    const resetTrigger = useCallback(() => {
        setHasTriggered(false);
    }, []);

    return {
        checkScrollTrigger,
        resetTrigger,
        hasTriggered,
    };
};
