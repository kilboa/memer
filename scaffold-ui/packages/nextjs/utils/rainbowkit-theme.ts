import { Theme } from "@rainbow-me/rainbowkit";

// MEMER Brand Colors
const MEMER_COLORS = {
    gold: "#D4AF37",
    goldHover: "#FFB800",
    goldDark: "#C19B2C",
    goldLight: "#FFF8E7",
    green: "#2E7D32",
    greenLight: "#4caf50",
    dark: "#1A1A1A",
    medium: "#4A4A4A",
    light: "#6B6B6B",
    gray: "#666666",
    bgLight: "#FAFAFA",
    bgWhite: "#FFFFFF",
    error: "#ef4444",
};

/**
 * Custom MEMER Light Theme for RainbowKit
 */
export const memerLightTheme = (): Theme => ({
    blurs: {
        modalOverlay: "blur(4px)",
    },
    colors: {
        accentColor: MEMER_COLORS.gold,
        accentColorForeground: MEMER_COLORS.dark,
        actionButtonBorder: "transparent",
        actionButtonBorderMobile: "transparent",
        actionButtonSecondaryBackground: MEMER_COLORS.bgLight,
        closeButton: MEMER_COLORS.light,
        closeButtonBackground: MEMER_COLORS.bgLight,
        connectButtonBackground: MEMER_COLORS.gold,
        connectButtonBackgroundError: MEMER_COLORS.error,
        connectButtonInnerBackground: MEMER_COLORS.goldLight,
        connectButtonText: MEMER_COLORS.dark,
        connectButtonTextError: MEMER_COLORS.bgWhite,
        connectionIndicator: MEMER_COLORS.green,
        downloadBottomCardBackground: "linear-gradient(126deg, rgba(255, 255, 255, 0) 9.49%, rgba(171, 171, 171, 0.04) 71.04%), #FFFFFF",
        downloadTopCardBackground: "linear-gradient(126deg, rgba(171, 171, 171, 0.2) 9.49%, rgba(255, 255, 255, 0) 71.04%), #FFFFFF",
        error: MEMER_COLORS.error,
        generalBorder: "rgba(212, 175, 55, 0.1)",
        generalBorderDim: "rgba(212, 175, 55, 0.05)",
        menuItemBackground: "rgba(212, 175, 55, 0.05)",
        modalBackdrop: "rgba(0, 0, 0, 0.5)",
        modalBackground: MEMER_COLORS.bgWhite,
        modalBorder: "rgba(212, 175, 55, 0.1)",
        modalText: MEMER_COLORS.dark,
        modalTextDim: MEMER_COLORS.light,
        modalTextSecondary: MEMER_COLORS.medium,
        profileAction: MEMER_COLORS.bgLight,
        profileActionHover: "rgba(212, 175, 55, 0.1)",
        profileForeground: MEMER_COLORS.bgWhite,
        selectedOptionBorder: MEMER_COLORS.gold,
        standby: MEMER_COLORS.goldHover,
    },
    fonts: {
        body: '"Roboto", "Helvetica", "Arial", sans-serif',
    },
    radii: {
        actionButton: "12px",
        connectButton: "12px",
        menuButton: "12px",
        modal: "16px",
        modalMobile: "16px",
    },
    shadows: {
        connectButton: "0 4px 12px rgba(212, 175, 55, 0.15)",
        dialog: "0 12px 32px rgba(0, 0, 0, 0.15)",
        profileDetailsAction: "0 2px 8px rgba(0, 0, 0, 0.08)",
        selectedOption: "0 4px 12px rgba(212, 175, 55, 0.2)",
        selectedWallet: "0 4px 12px rgba(212, 175, 55, 0.2)",
        walletLogo: "0 2px 8px rgba(0, 0, 0, 0.08)",
    },
});

/**
 * Custom MEMER Dark Theme for RainbowKit
 */
export const memerDarkTheme = (): Theme => ({
    blurs: {
        modalOverlay: "blur(4px)",
    },
    colors: {
        accentColor: MEMER_COLORS.goldHover,
        accentColorForeground: MEMER_COLORS.dark,
        actionButtonBorder: "transparent",
        actionButtonBorderMobile: "transparent",
        actionButtonSecondaryBackground: "#1f2937",
        closeButton: "#9ca3af",
        closeButtonBackground: "#1f2937",
        connectButtonBackground: MEMER_COLORS.goldHover,
        connectButtonBackgroundError: MEMER_COLORS.error,
        connectButtonInnerBackground: "#1f2937",
        connectButtonText: MEMER_COLORS.dark,
        connectButtonTextError: "#f9fafb",
        connectionIndicator: MEMER_COLORS.greenLight,
        downloadBottomCardBackground: "linear-gradient(126deg, rgba(255, 255, 255, 0) 9.49%, rgba(171, 171, 171, 0.04) 71.04%), #1f2937",
        downloadTopCardBackground: "linear-gradient(126deg, rgba(171, 171, 171, 0.2) 9.49%, rgba(255, 255, 255, 0) 71.04%), #1f2937",
        error: "#f87171",
        generalBorder: "rgba(255, 184, 0, 0.1)",
        generalBorderDim: "rgba(255, 184, 0, 0.05)",
        menuItemBackground: "rgba(255, 184, 0, 0.05)",
        modalBackdrop: "rgba(0, 0, 0, 0.7)",
        modalBackground: "#1f2937",
        modalBorder: "rgba(255, 184, 0, 0.1)",
        modalText: "#f9fafb",
        modalTextDim: "#9ca3af",
        modalTextSecondary: "#6b7280",
        profileAction: "#111827",
        profileActionHover: "rgba(255, 184, 0, 0.1)",
        profileForeground: "#1f2937",
        selectedOptionBorder: MEMER_COLORS.goldHover,
        standby: MEMER_COLORS.gold,
    },
    fonts: {
        body: '"Roboto", "Helvetica", "Arial", sans-serif',
    },
    radii: {
        actionButton: "12px",
        connectButton: "12px",
        menuButton: "12px",
        modal: "16px",
        modalMobile: "16px",
    },
    shadows: {
        connectButton: "0 4px 12px rgba(255, 184, 0, 0.15)",
        dialog: "0 12px 32px rgba(0, 0, 0, 0.3)",
        profileDetailsAction: "0 2px 8px rgba(0, 0, 0, 0.2)",
        selectedOption: "0 4px 12px rgba(255, 184, 0, 0.2)",
        selectedWallet: "0 4px 12px rgba(255, 184, 0, 0.2)",
        walletLogo: "0 2px 8px rgba(0, 0, 0, 0.2)",
    },
});
