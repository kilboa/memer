import { Transaction } from "viem";

/**
 * Decodes transaction data into a more readable format
 * @param transaction - The transaction to decode
 * @returns The transaction with decoded data
 */
export const decodeTransactionData = (transaction: Transaction): Transaction => {
    // This is a simple implementation; you might want to enhance it
    // with more detailed decoding based on your project's needs
    return transaction;
};

/**
 * Gets the function details from a transaction
 * @param transaction - The transaction to get function details from
 * @returns A string representation of the function called
 */
export const getFunctionDetails = (transaction: Transaction): string => {
    const functionSignature = transaction.input.substring(0, 10);

    // This is a placeholder - you might want to implement a more
    // detailed function that maps function signatures to readable names
    // based on your project's ABIs
    return functionSignature === "0x" ? "No function called" : "Function called";
};
