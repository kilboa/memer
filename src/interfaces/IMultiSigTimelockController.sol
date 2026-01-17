// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMultiSigTimelockController
 * @notice Interface for the MultiSigTimelockController contract
 * @dev Defines the interface for timelock controller operations
 */
interface IMultiSigTimelockController {
    /**
     * @notice Schedule an operation containing a single transaction
     * @param target The target address for the transaction
     * @param value The amount of ETH to send
     * @param data The calldata to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     * @param delay The delay before the operation can be executed
     */
    function schedule(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 predecessor,
        bytes32 salt,
        uint256 delay
    ) external;

    /**
     * @notice Schedule an operation containing a batch of transactions
     * @param targets The target addresses for the transactions
     * @param values The amounts of ETH to send
     * @param payloads The calldatas to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     * @param delay The delay before the operation can be executed
     */
    function scheduleBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt,
        uint256 delay
    ) external;

    /**
     * @notice Cancel an operation
     * @param id The operation ID to cancel
     */
    function cancel(bytes32 id) external;

    /**
     * @notice Execute an operation containing a single transaction
     * @param target The target address for the transaction
     * @param value The amount of ETH to send
     * @param payload The calldata to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     */
    function execute(address target, uint256 value, bytes calldata payload, bytes32 predecessor, bytes32 salt)
        external
        payable;

    /**
     * @notice Execute an operation containing a batch of transactions
     * @param targets The target addresses for the transactions
     * @param values The amounts of ETH to send
     * @param payloads The calldatas to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     */
    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt
    ) external payable;

    /**
     * @notice Get the timestamp at which an operation becomes ready
     * @param id The operation ID
     * @return The timestamp
     */
    function getTimestamp(bytes32 id) external view returns (uint256);

    /**
     * @notice Get the minimum delay for operations
     * @return The minimum delay
     */
    function getMinDelay() external view returns (uint256);

    /**
     * @notice Check if an operation is pending
     * @param id The operation ID
     * @return Whether the operation is pending
     */
    function isOperationPending(bytes32 id) external view returns (bool);

    /**
     * @notice Check if an operation is ready
     * @param id The operation ID
     * @return Whether the operation is ready
     */
    function isOperationReady(bytes32 id) external view returns (bool);

    /**
     * @notice Check if an operation is done
     * @param id The operation ID
     * @return Whether the operation is done
     */
    function isOperationDone(bytes32 id) external view returns (bool);

    /**
     * @notice Hash an operation
     * @param target The target address for the transaction
     * @param value The amount of ETH to send
     * @param data The calldata to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     * @return The operation hash
     */
    function hashOperation(address target, uint256 value, bytes calldata data, bytes32 predecessor, bytes32 salt)
        external
        pure
        returns (bytes32);

    /**
     * @notice Hash a batch operation
     * @param targets The target addresses for the transactions
     * @param values The amounts of ETH to send
     * @param payloads The calldatas to send
     * @param predecessor The operation ID of the predecessor operation
     * @param salt A salt to disambiguate operations
     * @return The operation hash
     */
    function hashOperationBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt
    ) external pure returns (bytes32);
}
