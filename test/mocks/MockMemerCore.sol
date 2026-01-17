// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

// import {IMemerCore} from "../../src/interfaces/IMemerCore.sol";

/**
 * @title MockMemerCore
 * @dev Mock implementation of the MemerCore contract for testing
 */
contract MockMemerCore {
    mapping(address => uint256) private balances;
    mapping(address => mapping(address => uint256)) private allowances;

    bytes4 public constant TRANSFER_SELECTOR = bytes4(keccak256("transfer(address,uint256)"));
    bytes4 public constant APPROVE_SELECTOR = bytes4(keccak256("approve(address,uint256)"));

    /**
     * @dev Transfers tokens to a specified address
     * @param to The address to transfer to
     * @param value The amount to transfer
     * @return success Whether the transfer was successful
     */
    function transfer(address to, uint256 value) external returns (bool) {
        balances[msg.sender] -= value;
        balances[to] += value;
        return true;
    }

    /**
     * @dev Approves the spender to spend the specified amount of tokens
     * @param spender The address to approve
     * @param value The amount to approve
     * @return success Whether the approval was successful
     */
    function approve(address spender, uint256 value) external returns (bool) {
        allowances[msg.sender][spender] = value;
        return true;
    }

    /**
     * @dev Transfers tokens from one address to another
     * @param from The address to transfer from
     * @param to The address to transfer to
     * @param value The amount to transfer
     * @return success Whether the transfer was successful
     */
    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        allowances[from][msg.sender] -= value;
        balances[from] -= value;
        balances[to] += value;
        return true;
    }

    /**
     * @dev Gets the balance of a specified address
     * @param account The address to get the balance of
     * @return The balance of the address
     */
    function balanceOf(address account) external view returns (uint256) {
        return balances[account];
    }

    /**
     * @dev Gets the allowance of a spender for a specified owner
     * @param owner The address that owns the tokens
     * @param spender The address that can spend the tokens
     * @return The amount of tokens the spender can spend
     */
    function allowance(address owner, address spender) external view returns (uint256) {
        return allowances[owner][spender];
    }

    /**
     * @dev Sets the balance of a specified address (for testing)
     * @param account The address to set the balance of
     * @param amount The amount to set
     */
    function setBalance(address account, uint256 amount) external {
        balances[account] = amount;
    }
}
