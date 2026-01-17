// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IEntryPoint
 * @dev Interface for the EntryPoint contract from EIP-4337 (Account Abstraction)
 * This is a simplified version of the interface with only the methods needed for our implementation
 */
interface IEntryPoint {
    /**
     * @dev Enum for the post-operation mode
     */
    enum PostOpMode {
        opSucceeded, // User operation succeeded
        opReverted, // User operation reverted
        postOpReverted // Post operation reverted
    }

    /**
     * @dev Struct for a user operation
     */
    struct UserOperation {
        address sender;
        uint256 nonce;
        bytes initCode;
        bytes callData;
        uint256 callGasLimit;
        uint256 verificationGasLimit;
        uint256 preVerificationGas;
        uint256 maxFeePerGas;
        uint256 maxPriorityFeePerGas;
        bytes paymasterAndData;
        bytes signature;
    }

    /**
     * @dev Deposits funds for a specific account
     * @param account The account to deposit for
     */
    function depositTo(address account) external payable;

    /**
     * @dev Withdraws funds to a specific address
     * @param withdrawAddress The address to withdraw to
     * @param amount The amount to withdraw
     */
    function withdrawTo(address payable withdrawAddress, uint256 amount) external;

    /**
     * @dev Gets the deposit info for a specific account
     * @param account The account to get deposit info for
     * @return deposit The deposit amount
     * @return staked Whether the account is staked
     * @return stake The stake amount
     * @return unstakeDelaySec The unstake delay in seconds
     * @return withdrawTime The withdraw time
     */
    function getDepositInfo(address account)
        external
        view
        returns (uint256 deposit, bool staked, uint256 stake, uint32 unstakeDelaySec, uint256 withdrawTime);

    /**
     * @dev Gets the balance of a specific account
     * @param account The account to get the balance for
     * @return The balance of the account
     */
    function balanceOf(address account) external view returns (uint256);
}
