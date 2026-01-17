/**
 * Mobile Device Detection Utilities
 * Detects mobile devices and mobile browsers for responsive wallet connection handling
 */

/**
 * Detects if the current device is a mobile device
 * @returns true if device is mobile (iOS or Android)
 */
export const isMobileDevice = (): boolean => {
    if (typeof window === "undefined") return false;

    const userAgent = navigator.userAgent || navigator.vendor || (window as any).opera;

    // Check for mobile devices
    const mobileRegex = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i;
    return mobileRegex.test(userAgent);
};

/**
 * Detects if the current device is iOS
 * @returns true if device is iOS (iPhone, iPad, iPod)
 */
export const isIOSDevice = (): boolean => {
    if (typeof window === "undefined") return false;

    const userAgent = navigator.userAgent || navigator.vendor || (window as any).opera;
    return /iPhone|iPad|iPod/i.test(userAgent);
};

/**
 * Detects if the current device is Android
 * @returns true if device is Android
 */
export const isAndroidDevice = (): boolean => {
    if (typeof window === "undefined") return false;

    const userAgent = navigator.userAgent || navigator.vendor || (window as any).opera;
    return /Android/i.test(userAgent);
};

/**
 * Detects if running in a mobile browser (Safari, Chrome, Firefox, etc.)
 * @returns true if in a mobile browser
 */
export const isMobileBrowser = (): boolean => {
    if (typeof window === "undefined") return false;

    // Check for touch support
    const hasTouchScreen =
        "ontouchstart" in window || navigator.maxTouchPoints > 0 || (navigator as any).msMaxTouchPoints > 0;

    // Check for mobile viewport
    const isMobileViewport = window.innerWidth <= 768;

    return isMobileDevice() && hasTouchScreen && isMobileViewport;
};

/**
 * Detects if running inside a wallet app's browser (MetaMask, Rainbow, etc.)
 * @returns true if inside a wallet app browser
 */
export const isWalletAppBrowser = (): boolean => {
    if (typeof window === "undefined") return false;

    // Check for wallet-specific objects
    const hasMetaMask = !!(window as any).ethereum?.isMetaMask;
    const hasRainbow = !!(window as any).ethereum?.isRainbow;
    const hasCoinbase = !!(window as any).ethereum?.isCoinbaseWallet;
    const hasTrust = !!(window as any).ethereum?.isTrust;

    return hasMetaMask || hasRainbow || hasCoinbase || hasTrust;
};

/**
 * Gets a descriptive string of the current platform
 * @returns Platform description string
 */
export const getPlatformDescription = (): string => {
    if (typeof window === "undefined") return "server";

    if (isWalletAppBrowser()) return "wallet-browser";
    if (isIOSDevice()) return "ios";
    if (isAndroidDevice()) return "android";
    if (isMobileBrowser()) return "mobile-browser";
    return "desktop";
};
