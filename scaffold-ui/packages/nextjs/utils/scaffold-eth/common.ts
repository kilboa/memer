/**
 * Common utilities for scaffold-eth
 */

/**
 * A replacer function for JSON.stringify to handle BigInt values
 */
export const replacer = (key: string, value: any) => {
    // Convert BigInt to string to avoid JSON serialization errors
    if (typeof value === 'bigint') {
        return value.toString();
    }
    return value;
};


/**
 * Checks if an address is the zero address
 * @param address - The address to check
 * @returns True if the address is the zero address
 */
export const isZeroAddress = (address: string): boolean => {
    return address === "0x0000000000000000000000000000000000000000";
};

/**
 * Formats an address for display
 * @param address - The address to format
 * @param ensName - The ENS name of the address
 * @param displayFull - Whether to display the full address
 * @returns The formatted address
 */
export const formatAddress = (address: string, ensName?: string, displayFull = false): string => {
    if (!address) return "";
    if (ensName) return ensName;
    if (displayFull) return address;
    return `${address.slice(0, 6)}...${address.slice(-4)}`;
};

/**
 * Formats a timestamp as a relative time string (e.g. "2 hours ago")
 * @param timestamp - The timestamp to format (in seconds)
 * @returns The formatted timestamp
 */
export const formatTimestamp = (timestamp: number): string => {
    const date = new Date(timestamp * 1000);
    return date.toLocaleString();
};
