// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Burnable} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {ERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import {ERC20Votes} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Votes.sol";
import {Pausable} from "openzeppelin-contracts/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {Nonces} from "openzeppelin-contracts/contracts/utils/Nonces.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IMemerController} from "./interfaces/IMemerController.sol";

/**
 * @title MemerCore
 * @dev Core token functionality with security features including blacklisting
 * Implements ERC20 with burning, voting, and permit capabilities
 * Includes checks for:
 * - Non-zero addresses.
 * - Sufficient balance of `from`.
 * - Sufficient allowance provided by `from` to the caller.
 * - Emits Transfer events as per ERC20.
 */
contract MemerCore is ERC20, ERC20Burnable, ERC20Permit, ERC20Votes, Pausable, ReentrancyGuard, Ownable {
    /* Errors */
    error MemerCore__AddressBlacklisted(address account);
    error MemerCore__InvalidBlacklistTarget();
    error MemerCore__EmptyReason();
    error MemerCore__ReasonTooLong();
    error MemerCore__ApproveToZeroAddress();
    error MemerCore__TransferToZeroAddress();
    error MemerCore__TransferFromZeroAddress();
    error MemerCore__InsufficientBalance(address account, uint256 amount, uint256 balance);
    error MemerCore__AllowanceExceeded(address owner, uint256 currentAllowance, uint256 requiredAllowance);
    error MemerCore__TransferFailed(string reason);
    error MemerCore__InvalidControllerAddress();
    error MemerCore__TransferValidationFailed(string reason);
    error MemerCore__TransferValidationUnexpectedFailure();

    /* State Variables */
    uint256 private constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 public constant MAX_BURN_AMOUNT = 1_000_000 * 1e18;
    uint256 public constant BURN_COOLDOWN = 1 days;
    uint256 public constant MAX_REASON_LENGTH = 100;

    IMemerController public controller;

    mapping(address => bool) private _blacklist;
    mapping(address => uint256) private lastBurnTimestamp;

    /* Events */
    event BlacklistUpdated(address indexed account, bool isBlacklisted, string reason, uint256 timestamp);
    event BlacklistAttemptPrevented(address indexed targetAddress, address indexed attemptedBy, string reason);
    event BlacklistStatusChecked(address indexed account, bool isBlacklisted, address indexed requestedBy);
    event Paused(address indexed by, uint256 timestamp);
    event Unpaused(address indexed by, uint256 timestamp);
    event TransferAttempted(
        address indexed from,
        address indexed to,
        uint256 amount,
        uint256 charityFee,
        bool transferSuccessful,
        string failureReason
    );

    constructor(address initialOwner)
        ERC20("Memer \u4E48\u4E48\u513F", "MEMER")
        ERC20Permit("Memer \u4E48\u4E48\u513F")
        Ownable(initialOwner)
    {
        _mint(msg.sender, INITIAL_SUPPLY);
    }

    function setController(address _controller) external onlyOwner {
        if (_controller == address(0)) revert MemerCore__InvalidControllerAddress();
        controller = IMemerController(_controller);
    }

    function approve(address spender, uint256 value) public virtual override whenNotPaused returns (bool) {
        if (spender == address(0)) {
            revert MemerCore__ApproveToZeroAddress();
        }

        // Reset allowance to zero before updating
        if (allowance(msg.sender, spender) > 0) {
            bool resetSuccess = super.approve(spender, 0);
            if (!resetSuccess) {
                revert MemerCore__TransferFailed("Reset allowance failed");
            }
        }

        bool success = super.approve(spender, value);
        if (!success) {
            revert MemerCore__TransferFailed("Approve failed");
        }

        return true;
    }

    function transfer(address to, uint256 value) public virtual override whenNotPaused returns (bool) {
        bool transferSuccessful = false;
        uint256 charityFee = 0;
        string memory failureReason = "";

        // Validate controller is set
        if (address(controller) == address(0)) {
            failureReason = "Invalid Controller Address";
            revert MemerCore__InvalidControllerAddress();
        }

        // Basic transfer checks
        if (to == address(0)) {
            failureReason = "Transfer to Zero Address";
            revert MemerCore__TransferToZeroAddress();
        }

        if (balanceOf(msg.sender) < value) {
            failureReason = "Insufficient Balance";
            revert MemerCore__InsufficientBalance(msg.sender, value, balanceOf(msg.sender));
        }

        // Validate transfer and get charity fee
        charityFee = controller.validateTransfer(msg.sender, to, value);

        // Handle charity fee if applicable
        if (charityFee > 0) {
            // Ensure charity fee doesn't exceed transfer amount
            require(charityFee < value, "Charity fee exceeds transfer amount");

            // Transfer charity fee to controller
            super._transfer(msg.sender, address(controller), charityFee);

            // Transfer remaining amount to recipient
            super._transfer(msg.sender, to, value - charityFee);
        } else {
            // If no charity fee, transfer full amount
            super._transfer(msg.sender, to, value);
        }

        // Mark transfer as successful
        transferSuccessful = true;

        // Emit event with comprehensive transfer details
        emit TransferAttempted(msg.sender, to, value, charityFee, transferSuccessful, failureReason);

        // Only return true if transfer was successful
        return transferSuccessful;
    }

    function transferFrom(address from, address to, uint256 value)
        public
        virtual
        override
        whenNotPaused
        returns (bool)
    {
        bool transferSuccessful = false;
        uint256 charityFee = 0;
        string memory failureReason = "";

        // Validate addresses
        if (from == address(0)) {
            failureReason = "Transfer From Zero Address";
            revert MemerCore__TransferFromZeroAddress();
        }

        if (to == address(0)) {
            failureReason = "Transfer To Zero Address";
            revert MemerCore__TransferToZeroAddress();
        }

        // Validate balance
        if (balanceOf(from) < value) {
            failureReason = "Insufficient Balance";
            revert MemerCore__InsufficientBalance(from, value, balanceOf(from));
        }

        // Validate allowance
        if (allowance(from, msg.sender) < value) {
            failureReason = "Allowance Exceeded";
            revert MemerCore__AllowanceExceeded(from, allowance(from, msg.sender), value);
        }

        // Validate transfer and get charity fee
        charityFee = controller.validateTransfer(from, to, value);

        // Handle charity fee if applicable
        if (charityFee > 0) {
            // Ensure charity fee doesn't exceed transfer amount
            require(charityFee < value, "Charity fee exceeds transfer amount");

            // Transfer charity fee to controller
            super._transfer(from, address(controller), charityFee);

            // Transfer remaining amount to recipient
            super._transfer(from, to, value - charityFee);
        } else {
            // If no charity fee, transfer full amount
            super._transfer(from, to, value);
        }

        // Decrease allowance
        _approve(from, msg.sender, allowance(from, msg.sender) - value);

        // Mark transfer as successful
        transferSuccessful = true;

        // Emit event with comprehensive transfer details
        emit TransferAttempted(from, to, value, charityFee, transferSuccessful, failureReason);

        // Only return true if transfer was successful
        return transferSuccessful;
    }

    function updateBlacklist(address account, bool shouldBlacklist, string calldata reason) external onlyOwner {
        if (account == address(0) || account == owner()) {
            revert MemerCore__InvalidBlacklistTarget();
        }
        if (bytes(reason).length == 0) {
            revert MemerCore__EmptyReason();
        }
        if (bytes(reason).length > MAX_REASON_LENGTH) {
            revert MemerCore__ReasonTooLong();
        }

        _blacklist[account] = shouldBlacklist;
        emit BlacklistUpdated(account, shouldBlacklist, reason, block.timestamp);
    }

    function isBlacklisted(address account) external view returns (bool) {
        return _blacklist[account];
    }

    function checkAndLogBlacklistStatus(address account) external returns (bool) {
        bool status = _blacklist[account];
        emit BlacklistStatusChecked(account, status, msg.sender);
        return status;
    }

    function _update(address from, address to, uint256 amount) internal virtual override(ERC20, ERC20Votes) {
        if (_blacklist[from] || _blacklist[to]) {
            emit BlacklistAttemptPrevented(
                _blacklist[from] ? from : to, msg.sender, "Transfer involving blacklisted address"
            );
            revert MemerCore__AddressBlacklisted(_blacklist[from] ? from : to);
        }

        super._update(from, to, amount);
    }

    function nonces(address account) public view override(ERC20Permit, Nonces) returns (uint256) {
        return super.nonces(account);
    }

    function pause() public onlyOwner {
        _pause();
        emit Paused(msg.sender, block.timestamp);
    }

    function unpause() public onlyOwner {
        _unpause();
        emit Unpaused(msg.sender, block.timestamp);
    }
}
