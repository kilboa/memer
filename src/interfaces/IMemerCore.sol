// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMemerCore
 * @dev Interface for the MemerCore token contract
 */
interface IMemerCore {
    /**
     * @dev Transfers tokens to a specified address
     * @param to The address to transfer to
     * @param value The amount to transfer
     * @return success Whether the transfer was successful
     */
    function transfer(address to, uint256 value) external returns (bool);

    /**
     * @dev Approves the spender to spend the specified amount of tokens
     * @param spender The address to approve
     * @param value The amount to approve
     * @return success Whether the approval was successful
     */
    function approve(address spender, uint256 value) external returns (bool);

    /**
     * @dev Transfers tokens from one address to another
     * @param from The address to transfer from
     * @param to The address to transfer to
     * @param value The amount to transfer
     * @return success Whether the transfer was successful
     */
    function transferFrom(address from, address to, uint256 value) external returns (bool);

    /**
     * @dev Gets the balance of a specified address
     * @param account The address to get the balance of
     * @return The balance of the address
     */
    function balanceOf(address account) external view returns (uint256);

    /**
     * @dev Gets the allowance of a spender for a specified owner
     * @param owner The address that owns the tokens
     * @param spender The address that can spend the tokens
     * @return The amount of tokens the spender can spend
     */
    function allowance(address owner, address spender) external view returns (uint256);

    /**
     * @dev Returns the owner of the contract
     * @return The address of the owner
     */
    function owner() external view returns (address);

    /**
     * @dev Returns whether the contract is paused
     * @return Whether the contract is paused
     */
    function paused() external view returns (bool);

    /**
     * @dev Checks if an address is blacklisted
     * @param account The address to check
     * @return Whether the address is blacklisted
     */
    function isBlacklisted(address account) external view returns (bool);
}
