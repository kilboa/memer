// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Safe} from "@safe-contracts/contracts/Safe.sol";
// import {OwnerManager} from "@safe-contracts/contracts/base/OwnerManager.sol";
// import {SelfAuthorized} from "@safe-contracts/contracts/common/SelfAuthorized.sol";
import {Enum} from "@safe-contracts/contracts/libraries/Enum.sol";

// import {Pausable} from "openzeppelin-contracts/contracts/utils/Pausable.sol";
// import {ITransactionGuard, GuardManager} from "@safe-contracts/contracts/base/GuardManager.sol";
// import {ISafe} from "@safe-contracts/contracts/interfaces/ISafe.sol";

/**
 * @title MultiSigWallet
 * @dev Multi-signature wallet supporting N-of-M signing (e.g., 2-of-3), with additional features:
 * - Daily transaction limits for enhanced security
 * - Emergency stop mechanism
 * - Timelock for sensitive operations
 * - Enhanced owner management
 */
contract MultiSigWallet is Safe {
    /* Errors */
    error MultiSigWallet__AlreadyInitialized();
    error MultiSigWallet__CannotRemoveLastOwner();
    error MultiSigWallet__NotAnOwner();
    error MultiSigWallet__InvalidInitialization();
    error MultiSigWallet__OnlyDeployerCanInitialize();
    // error MultiSigWallet__MustLowerThresholdFirst(uint256 currentThreshold, uint256 futureOwnerCount);
    error MultiSigWallet__ThresholdTooLow();
    error MultiSigWallet__ThresholdTooHigh(uint256 threshold, uint256 ownerCount);
    error MultiSigWallet__ETHPaymentFailed();
    error MultiSigWallet__GS010InsufficientGas();
    error MultiSigWallet__DailyLimitExceeded();

    /* Constants */
    uint256 private constant LARGE_ETH_TRANSACTION_THRESHOLD = 1 * 10 ** 18; // 1 ETH

    /* State Variables */
    // The address that deployed this contract - has exclusive initialization rights
    address private immutable i_deployer;
    // Factory-related state
    uint256 private s_dailyLimit;
    // Timestamp of the start of the current day (for daily limit tracking)
    uint256 private s_lastDay;
    // Amount already spent today
    uint256 private s_spentToday;
    // Flag to prevent double initialization
    bool private s_isInitialized;
    // Duration that must pass before certain transactions can be executed
    uint256 private s_timelockDuration;
    // Tracking initialization explicitly
    bool private s_wasSetupCalled;

    /* Structs */
    struct TransactionDetails {
        address to; // Recipient address
        uint256 value; // Transaction value
        bytes data; // Transaction data
        address tokenContract; // Token contract address (if applicable)
    }

    /* Events */
    event WalletCreated(address indexed walletAddress, address[] owners, uint256 threshold, uint256 dailyLimit);
    // event OwnerRemoved(address indexed removedOwner);
    event LargeTransactionExecuted(
        address indexed executor, address indexed recipient, uint256 amount, bool isERC20, address tokenAddress
    );

    /**
     * @dev Constructor only sets the deployer address for initialization protection
     * This is the minimal constructor needed for proxy compatibility
     */
    constructor() payable {
        i_deployer = msg.sender;
    }

    /**
     * @dev Initializes the MultiSigWallet with owners and parameters
     * @param _owners Array of owner addresses (e.g., your 3 wallet addresses)
     * @param _threshold Number of required signatures (e.g., 2 for 2-of-3)
     * @param _dailyLimit Maximum amount that can be spent in a day
     * @param _timelockDuration Required waiting period for sensitive transactions
     */
    /**
     * @dev Protected initialization function
     * @notice Can only be called once by the deployer
     */
    /**
     * @dev Initializes the MultiSigWallet with owners and parameters
     */
    function initialize(address[] memory _owners, uint256 _threshold, uint256 _dailyLimit, uint256 _timelockDuration)
        external
        payable
    {
        // Only deployer can initialize
        if (msg.sender != i_deployer) {
            revert MultiSigWallet__OnlyDeployerCanInitialize();
        }

        // Prevent multiple initializations
        if (s_wasSetupCalled) {
            revert MultiSigWallet__AlreadyInitialized();
        }

        // Validate inputs
        if (_owners.length == 0 || _threshold == 0 || _threshold > _owners.length) {
            revert MultiSigWallet__InvalidInitialization();
        }

        // Set daily limit to maximum possible value for ETH
        // s_dailyLimit = type(uint256).max;

        // Manually set up owners before calling Safe's setup
        address currentOwner = SENTINEL_OWNERS;
        for (uint256 i = 0; i < _owners.length; i++) {
            address owner = _owners[i];

            // Validation checks similar to Safe's OwnerManager
            if (owner == address(0) || owner == SENTINEL_OWNERS || owner == address(this) || currentOwner == owner) {
                revert MultiSigWallet__InvalidInitialization();
            }

            // No duplicate owners
            if (owners[owner] != address(0)) {
                revert MultiSigWallet__InvalidInitialization();
            }

            owners[currentOwner] = owner;
            currentOwner = owner;
        }

        // Complete the linked list
        owners[currentOwner] = SENTINEL_OWNERS;

        // Set internal tracking
        ownerCount = _owners.length;
        threshold = _threshold;

        // Mark setup as complete
        s_wasSetupCalled = true;

        // Initialize additional settings
        s_dailyLimit = _dailyLimit;
        s_timelockDuration = _timelockDuration;
        s_lastDay = block.timestamp / 1 days;
        s_spentToday = 0;

        emit WalletCreated(address(this), _owners, _threshold, _dailyLimit);
    }

    /// @dev Similar to Safe's handlePayment but for our specific implementation
    /// @param gasUsed Amount of gas used by the transaction
    /// @param baseGas Base gas value for calculation
    /// @param gasPrice Gas price for the transaction
    /// @param gasToken Token used for gas payment (address(0) for native token)
    /// @param refundReceiver Address to receive the refund
    /// @return payment Amount to be paid
    function _handlePayment(
        uint256 gasUsed,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver
    ) internal returns (uint256 payment) {
        // Guard against no payment needed
        if (gasPrice == 0) {
            return 0;
        }

        // Calculate actual gas used including base gas
        uint256 totalGas = gasUsed + baseGas;

        // If using native token (ETH)
        if (gasToken == address(0)) {
            // Calculate payment amount
            payment = totalGas * gasPrice;

            // Determine refund recipient
            address payable receiver = refundReceiver == address(0) ? payable(tx.origin) : refundReceiver;

            // Process the payment
            bool success;
            assembly {
                success := call(gas(), receiver, payment, 0, 0, 0, 0)
            }
            if (!success) {
                revert MultiSigWallet__ETHPaymentFailed();
            }
        } else {
            // For ERC20 token payments
            payment = totalGas * gasPrice;
            address receiver = refundReceiver == address(0) ? tx.origin : refundReceiver;
            if (!_transferTokenSecure(gasToken, receiver, payment)) {
                revert MultiSigWallet__ETHPaymentFailed();
            }
        }
    }

    // Public wrapper function for _handlePayment
    function handlePaymentWrapper(
        uint256 gasUsed,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver
    ) external returns (uint256 payment) {
        return _handlePayment(gasUsed, baseGas, gasPrice, gasToken, refundReceiver);
    }

    // Helper function to calculate the maximum of two values
    function max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a >= b ? a : b;
    }

    // Gas availability check (from original implementation)
    function checkGasAvailability(uint256 safeTxGas) internal view {
        if (gasleft() < max((safeTxGas * 64) / 63, safeTxGas + 2500) + 500) {
            revert MultiSigWallet__GS010InsufficientGas();
        }
    }

    // First, let's add a private helper function to handle day transitions
    function _getCurrentDay() private view returns (uint256) {
        return block.timestamp / 1 days;
    }

    function _updateDailySpent(uint256 amount) private {
        uint256 currentDay = _getCurrentDay();
        // Reset spent amount if we're in a new day
        if (currentDay > s_lastDay) {
            s_spentToday = amount; // Set to current transaction amount
            s_lastDay = currentDay;
        } else {
            // Same day, just add to total
            s_spentToday += amount;
        }
    }

    // Public wrapper function for _updateDailySpent
    function updateDailySpent(uint256 amount) external {
        _updateDailySpent(amount);
    }

    // Our wrapper for token transfers
    function _transferTokenSecure(address token, address receiver, uint256 amount) internal returns (bool) {
        // Additional safety checks
        if (token == address(0) || receiver == address(0) || amount == 0) {
            return false;
        }

        // Low-level call with transfer signature
        (bool success, bytes memory data) =
            token.call(abi.encodeWithSignature("transfer(address,uint256)", receiver, amount));

        // Add more detailed logging
        if (data.length > 0) {}
        // Comprehensive check:
        // 1. Call must succeed
        // 2. Either no return data, or return data decodes to true
        return success && (data.length == 0 || abi.decode(data, (bool)));
    }

    function _executeTransactionWithChecks(
        address to,
        uint256 value,
        bytes calldata data,
        Enum.Operation operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver,
        bytes memory signatures
    ) internal returns (bool success) {
        // We can extract the large transaction check logic into a separate internal function
        TransactionDetails memory details =
            TransactionDetails({to: to, value: value, data: data, tokenContract: gasToken});
        _checkAndEmitLargeTransactionEvent(details);
        // Update daily spending tracking
        if (value > 0) {
            // Check if we need to reset daily spent amount
            uint256 currentDay = block.timestamp / 1 days;
            if (currentDay > s_lastDay) {
                s_spentToday = 0;
                s_lastDay = currentDay;
            }

            // Check daily limit
            if (s_spentToday + value > s_dailyLimit) {
                revert MultiSigWallet__DailyLimitExceeded();
            }
            s_spentToday += value;
        }

        // Call the parent contract's execTransaction
        success = this.execTransaction{value: msg.value}(
            to, value, data, operation, safeTxGas, baseGas, gasPrice, gasToken, refundReceiver, signatures
        );

        return success;
    }

    function _checkAndEmitLargeTransactionEvent(TransactionDetails memory details) internal {
        // First, check for large ETH transactions
        if (details.value > LARGE_ETH_TRANSACTION_THRESHOLD) {
            emit LargeTransactionExecuted(
                msg.sender,
                details.to,
                details.value,
                false, // Not an ERC20 transaction
                address(0) // No token address for ETH
            );
        }

        // Then check for ERC20 transfers
        if (details.data.length >= 4) {
            // Extract function selector from the data
            bytes memory transferDataBytes = details.data;
            bytes4 selector;
            assembly {
                selector := mload(add(transferDataBytes, 32))
            }

            // Check if this is an ERC20 transfer
            if (
                selector == bytes4(keccak256("transfer(address,uint256)"))
                    || selector == bytes4(keccak256("transferFrom(address,address,uint256)"))
            ) {
                // Decode the transfer parameters
                bytes memory dataBytes = details.data;
                bytes memory dataSlice = new bytes(dataBytes.length - 4);
                for (uint256 i = 4; i < dataBytes.length; i++) {
                    dataSlice[i - 4] = dataBytes[i];
                }
                (address recipient, uint256 amount) = abi.decode(dataSlice, (address, uint256));

                // Check for large token transfers
                if (amount > 100_000 * 10 ** 18) {
                    emit LargeTransactionExecuted(
                        msg.sender,
                        recipient,
                        amount,
                        true, // Is an ERC20 transaction
                        details.tokenContract // Token contract address
                    );
                }
            }
        }
    }

    // Public function that users will call
    function executeTransactionWithChecks(
        address to,
        uint256 value,
        bytes calldata data,
        Enum.Operation operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver,
        bytes memory signatures
    ) external payable returns (bool) {
        // Check for large ETH transactions before calling internal method
        if (value > LARGE_ETH_TRANSACTION_THRESHOLD) {
            emit LargeTransactionExecuted(
                address(this), // Use the wallet's address, not msg.sender
                to,
                value,
                false,
                address(0)
            );
        }

        // Proceed with transaction execution
        return _executeTransactionWithChecks(
            to, value, data, operation, safeTxGas, baseGas, gasPrice, gasToken, refundReceiver, signatures
        );
    }

    // Internal function to validate daily limit
    function _validateDailyLimit(uint256 amount) internal view returns (bool) {
        if (amount == 0) return true;
        uint256 currentDay = block.timestamp / 1 days;
        if (currentDay > s_lastDay) return true;
        return (s_spentToday + amount <= s_dailyLimit);
    }

    // Public wrapper function for _validateDailyLimit
    function validateDailyLimit(uint256 amount) external view returns (bool) {
        return _validateDailyLimit(amount);
    }

    function findPreviousOwner(address targetOwner) internal view returns (address) {
        // Start at sentinel
        address currentOwner = SENTINEL_OWNERS;
        // Traverse the linked list
        while (owners[currentOwner] != SENTINEL_OWNERS) {
            if (owners[currentOwner] == targetOwner) {
                return currentOwner;
            }
            currentOwner = owners[currentOwner];
        }
        revert MultiSigWallet__NotAnOwner();
    }

    function removeOwner(address ownerToRemove) external authorized {
        // Get current counts
        uint256 currentOwnerCount = ownerCount; // From Safe contract
        uint256 currentThreshold = threshold; // From Safe contract

        // Basic ownership validation
        if (!isOwner(ownerToRemove)) {
            revert MultiSigWallet__NotAnOwner();
        }

        // Prevent complete wallet bricking
        if (currentOwnerCount <= 1) {
            revert MultiSigWallet__CannotRemoveLastOwner();
        }

        // Find the previous owner in the linked list (needed for Safe's removal mechanism)
        address prevOwner = findPreviousOwner(ownerToRemove);

        // Call Safe's internal removal implementation
        removeOwner(prevOwner, ownerToRemove, currentThreshold);
    }

    function adjustThreshold(uint256 newThreshold) external authorized {
        uint256 numOwners = getOwners().length;

        // Prevent setting threshold too low
        if (newThreshold == 0) {
            revert MultiSigWallet__ThresholdTooLow();
        }

        // Prevent setting threshold higher than owner count
        if (newThreshold > numOwners) {
            revert MultiSigWallet__ThresholdTooHigh(newThreshold, numOwners);
        }

        threshold = newThreshold;
    }

    // Getter Functions
    function getDailyLimit() external view returns (uint256) {
        return s_dailyLimit;
    }

    function getSpentToday() public view returns (uint256) {
        uint256 currentDay = _getCurrentDay();
        // If it's a new day, we should return 0
        if (currentDay > s_lastDay) {
            return 0;
        }
        return s_spentToday;
    }

    function getTimelockDuration() external view returns (uint256) {
        return s_timelockDuration;
    }
}
