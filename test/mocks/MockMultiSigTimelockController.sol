// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title MockMultiSigTimelockController
 * @dev Mock implementation of MultiSigTimelockController for testing
 */
contract MockMultiSigTimelockController {
    /* Events */
    event CallScheduled(
        bytes32 indexed id,
        uint256 indexed index,
        address target,
        uint256 value,
        bytes data,
        bytes32 predecessor,
        uint256 delay
    );
    event CallExecuted(bytes32 indexed id, uint256 indexed index, address target, uint256 value, bytes data);
    event Cancelled(bytes32 indexed id);
    event MinDelayChange(uint256 oldDuration, uint256 newDuration);

    address[] private s_owners;
    uint256 private s_threshold;
    uint256 private s_minDelay;
    mapping(bytes32 => bool) private s_queuedOperations;
    mapping(bytes32 => bool) private s_executedOperations;

    constructor(address[] memory owners, uint256 threshold, uint256 minDelay) {
        s_owners = owners;
        s_threshold = threshold;
        s_minDelay = minDelay;
    }

    /**
     * @notice Schedules an operation
     * @param target Target address for the operation
     * @param value ETH value to send
     * @param data Function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     * @param delay The delay before the operation can be executed
     */
    function schedule(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 predecessor,
        bytes32 salt,
        uint256 delay
    ) external {
        bytes32 operationId = keccak256(abi.encode(target, value, data, predecessor, salt));
        s_queuedOperations[operationId] = true;

        emit CallScheduled(operationId, 0, target, value, data, predecessor, delay);
    }

    /**
     * @notice Executes a scheduled operation
     * @param target Target address for the operation
     * @param value ETH value to send
     * @param payload Function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     */
    function execute(address target, uint256 value, bytes calldata payload, bytes32 predecessor, bytes32 salt)
        external
        payable
    {
        bytes32 operationId = keccak256(abi.encode(target, value, payload, predecessor, salt));

        require(s_queuedOperations[operationId], "Operation not queued");
        require(!s_executedOperations[operationId], "Operation already executed");

        s_executedOperations[operationId] = true;
        s_queuedOperations[operationId] = false;

        emit CallExecuted(operationId, 0, target, value, payload);

        // Execute the call
        (bool success,) = target.call{value: value}(payload);
        require(success, "Operation execution failed");
    }

    /**
     * @notice Cancels a scheduled operation
     * @param id The operation ID to cancel
     */
    function cancel(bytes32 id) external {
        require(s_queuedOperations[id], "Operation not queued");

        s_queuedOperations[id] = false;

        emit Cancelled(id);
    }

    /**
     * @notice Schedules a batch operation
     * @param targets Array of target addresses
     * @param values Array of ETH values
     * @param payloads Array of function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     * @param delay The delay before the operation can be executed
     */
    function scheduleBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt,
        uint256 delay
    ) external {
        require(targets.length == values.length && targets.length == payloads.length, "Length mismatch");

        bytes32 operationId = keccak256(abi.encode(targets, values, payloads, predecessor, salt));
        s_queuedOperations[operationId] = true;

        for (uint256 i = 0; i < targets.length; i++) {
            emit CallScheduled(operationId, i, targets[i], values[i], payloads[i], predecessor, delay);
        }
    }

    /**
     * @notice Executes a batch operation
     * @param targets Array of target addresses
     * @param values Array of ETH values
     * @param payloads Array of function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     */
    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt
    ) external payable {
        require(targets.length == values.length && targets.length == payloads.length, "Length mismatch");

        bytes32 operationId = keccak256(abi.encode(targets, values, payloads, predecessor, salt));

        require(s_queuedOperations[operationId], "Operation not queued");
        require(!s_executedOperations[operationId], "Operation already executed");

        s_executedOperations[operationId] = true;
        s_queuedOperations[operationId] = false;

        for (uint256 i = 0; i < targets.length; i++) {
            address target = targets[i];
            uint256 value = values[i];
            bytes calldata payload = payloads[i];

            (bool success,) = target.call{value: value}(payload);
            require(success, "Operation execution failed");

            emit CallExecuted(operationId, i, target, value, payload);
        }
    }

    /**
     * @notice Checks if an operation is pending
     * @param id The operation ID to check
     * @return Whether the operation is pending
     */
    function isOperationPending(bytes32 id) external view returns (bool) {
        return s_queuedOperations[id] && !s_executedOperations[id];
    }

    /**
     * @notice Checks if an operation is ready for execution
     * @param id The operation ID to check
     * @return Whether the operation is ready
     */
    function isOperationReady(bytes32 id) external view returns (bool) {
        return s_queuedOperations[id] && !s_executedOperations[id];
    }

    /**
     * @notice Checks if an operation has been executed
     * @param id The operation ID to check
     * @return Whether the operation has been executed
     */
    function isOperationDone(bytes32 id) external view returns (bool) {
        return s_executedOperations[id];
    }

    /**
     * @notice Gets the timestamp when an operation becomes ready
     * @return The ready timestamp
     */
    function getTimestamp(
        bytes32 /* id */
    )
        external
        view
        returns (uint256)
    {
        return block.timestamp + s_minDelay;
    }

    /**
     * @notice Gets the minimum delay for operations
     * @return The minimum delay in seconds
     */
    function getMinDelay() external view returns (uint256) {
        return s_minDelay;
    }

    /**
     * @notice Updates the minimum delay for operations
     * @param newDelay The new minimum delay in seconds
     */
    function updateDelay(uint256 newDelay) external {
        uint256 oldDelay = s_minDelay;
        s_minDelay = newDelay;
        emit MinDelayChange(oldDelay, newDelay);
    }

    /**
     * @notice Hash an operation
     * @param target Target address for the operation
     * @param value ETH value to send
     * @param data Function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     * @return The operation hash
     */
    function hashOperation(address target, uint256 value, bytes calldata data, bytes32 predecessor, bytes32 salt)
        external
        pure
        returns (bytes32)
    {
        return keccak256(abi.encode(target, value, data, predecessor, salt));
    }

    /**
     * @notice Hash a batch operation
     * @param targets Array of target addresses
     * @param values Array of ETH values
     * @param payloads Array of function call data
     * @param predecessor ID of operation that must be executed before this one
     * @param salt Unique value to differentiate operations with same parameters
     * @return The operation hash
     */
    function hashOperationBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata payloads,
        bytes32 predecessor,
        bytes32 salt
    ) external pure returns (bytes32) {
        return keccak256(abi.encode(targets, values, payloads, predecessor, salt));
    }

    /**
     * @notice Gets the list of owners
     * @return The array of owner addresses
     */
    function getOwners() external view returns (address[] memory) {
        return s_owners;
    }

    /**
     * @notice Gets the required number of confirmations
     * @return The threshold value
     */
    function getThreshold() external view returns (uint256) {
        return s_threshold;
    }

    /**
     * @notice Adds a new owner
     * @param owner Address of the new owner
     */
    function addOwner(address owner) external {
        s_owners.push(owner);
    }

    /**
     * @notice Removes an owner
     * @param owner Address of the owner to remove
     */
    function removeOwner(address owner) external {
        for (uint256 i = 0; i < s_owners.length; i++) {
            if (s_owners[i] == owner) {
                s_owners[i] = s_owners[s_owners.length - 1];
                s_owners.pop();
                break;
            }
        }
    }

    /**
     * @notice Updates the threshold
     * @param newThreshold The new threshold value
     */
    function updateThreshold(uint256 newThreshold) external {
        s_threshold = newThreshold;
    }

    /**
     * @notice Checks if an address is an owner
     * @param owner Address to check
     * @return Whether the address is an owner
     */
    function isOwner(address owner) external view returns (bool) {
        for (uint256 i = 0; i < s_owners.length; i++) {
            if (s_owners[i] == owner) {
                return true;
            }
        }
        return false;
    }
}
