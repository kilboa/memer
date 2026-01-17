// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC721Receiver} from "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title LPTokenLocker
 * @dev Universal LP token locking mechanism supporting both ERC20 and ERC721 tokens
 * @notice Provides unified locking for Aerodrome LP tokens (ERC20) and Uniswap V3 positions (ERC721)
 * @notice Maintains backward compatibility with original LPTokenLocker interface
 */
contract LPTokenLocker is AccessControl, ReentrancyGuard, Pausable, IERC721Receiver {
    using SafeERC20 for IERC20;

    /* Token Type Enumeration */
    enum TokenType {
        ERC20,
        ERC721
    }

    /* Locked Asset Structure */
    struct LockedAsset {
        TokenType tokenType;
        address tokenAddress;
        uint256 tokenIdOrAmount; // NFT ID for ERC721, amount for ERC20
        uint256 lockEndTime;
        bool isWithdrawn;
        string dexSource; // "Uniswap", "Aerodrome", etc.
    }

    /* Unlock Schedule Structure */
    struct UnlockSchedule {
        uint256 firstUnlockTime; // 5 months
        uint256 secondUnlockTime; // 6 months
        uint256 firstUnlockPercentage; // 2500 = 25%
        bool configured;
    }

    /* Custom Errors */
    error LPTokenLocker__InvalidAddress();
    error LPTokenLocker__InvalidAmount();
    error LPTokenLocker__InvalidAssetIndex();
    error LPTokenLocker__AssetAlreadyWithdrawn();
    error LPTokenLocker__StillLocked();
    error LPTokenLocker__AlreadyPartiallyWithdrawn();
    error LPTokenLocker__NFTCannotBePartiallyWithdrawn();
    error LPTokenLocker__UnsupportedTokenType();
    error LPTokenLocker__UnlockScheduleNotConfigured();
    error LPTokenLocker__UnlockScheduleAlreadyConfigured();
    error LPTokenLocker__InvalidUnlockSchedule();
    error LPTokenLocker__UnauthorizedNFTTransfer();
    error LPTokenLocker__NoAssetsToWithdraw();

    /* Constants */
    uint256 private constant PERCENTAGE_DENOMINATOR = 10000; // For precise percentage calculations (100% = 10000)
    uint256 private constant MAX_LOCK_EXTENSION = 365 days; // Maximum allowed lock extension

    /* Role Definitions */
    bytes32 public constant LOCK_MANAGER_ROLE = keccak256("LOCK_MANAGER_ROLE");
    bytes32 public constant ASSET_RECOVERY_ROLE = keccak256("ASSET_RECOVERY_ROLE");

    /* State Variables */
    LockedAsset[] private s_lockedAssets;
    UnlockSchedule private s_unlockSchedule;
    mapping(uint256 => bool) private s_partiallyWithdrawn; // Track partial withdrawals for ERC20
    mapping(uint256 => uint256) private s_originalAmounts; // Track original amounts for ERC20 partial withdrawals

    /* Events */
    event AssetLocked(
        TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        string dexSource,
        uint256 assetIndex
    );
    event AssetWithdrawn(
        TokenType indexed tokenType,
        address indexed tokenAddress,
        uint256 tokenIdOrAmount,
        address indexed recipient,
        uint256 assetIndex
    );
    event UnlockScheduleConfigured(uint256 firstUnlockTime, uint256 secondUnlockTime, uint256 firstUnlockPercentage);
    event PartialWithdrawal(uint256 indexed assetIndex, uint256 phase, uint256 amount, uint256 timestamp);
    event AssetReceived(
        TokenType indexed tokenType, address indexed tokenAddress, uint256 tokenIdOrAmount, address indexed from
    );
    event LockDurationExtended(uint256 previousEndTime, uint256 newEndTime, uint256 extensionTime);

    /**
     * @dev Constructor initializes the universal LP token locker
     * @param initialAdmin Address with admin and initial lock manager privileges
     */
    constructor(address initialAdmin) {
        if (initialAdmin == address(0)) revert LPTokenLocker__InvalidAddress();

        // Setup access control
        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
        _grantRole(LOCK_MANAGER_ROLE, initialAdmin);
        _grantRole(ASSET_RECOVERY_ROLE, initialAdmin);
    }

    /**
     * @dev Handle the receipt of an NFT
     * @param from The address which previously owned the token
     * @param tokenId The NFT identifier which is being transferred
     * @return bytes4 `bytes4(keccak256("onERC721Received(address,address,uint256,bytes)"))`
     */
    function onERC721Received(
        address,
        /* operator */
        address from,
        uint256 tokenId,
        bytes calldata /* data */
    )
        external
        override
        returns (bytes4)
    {
        // Log NFT receipt for debugging
        emit AssetReceived(TokenType.ERC721, msg.sender, tokenId, from);
        return this.onERC721Received.selector;
    }

    /**
     * @dev Configures the phased unlock schedule
     * @param firstUnlockTime Timestamp for first unlock (25%)
     * @param secondUnlockTime Timestamp for second unlock (remaining 75%)
     * @param firstUnlockPercentage Percentage to unlock at first unlock (e.g., 2500 for 25%)
     */
    function configureUnlockSchedule(uint256 firstUnlockTime, uint256 secondUnlockTime, uint256 firstUnlockPercentage)
        external
        onlyRole(LOCK_MANAGER_ROLE)
    {
        // Prevent reconfiguration
        if (s_unlockSchedule.configured) revert LPTokenLocker__UnlockScheduleAlreadyConfigured();

        // Validate schedule
        if (firstUnlockTime >= secondUnlockTime) revert LPTokenLocker__InvalidUnlockSchedule();
        if (firstUnlockPercentage == 0 || firstUnlockPercentage >= PERCENTAGE_DENOMINATOR) {
            revert LPTokenLocker__InvalidUnlockSchedule();
        }

        s_unlockSchedule = UnlockSchedule({
            firstUnlockTime: firstUnlockTime,
            secondUnlockTime: secondUnlockTime,
            firstUnlockPercentage: firstUnlockPercentage,
            configured: true
        });

        emit UnlockScheduleConfigured(firstUnlockTime, secondUnlockTime, firstUnlockPercentage);
    }

    /**
     * @dev Lock either ERC20 tokens or ERC721 NFTs
     * @param tokenType Type of token being locked
     * @param tokenAddress Address of the token contract
     * @param tokenIdOrAmount NFT ID for ERC721, amount for ERC20
     * @param dexSource Source DEX name for tracking
     * @return assetIndex Index of the locked asset
     */
    function lockAsset(TokenType tokenType, address tokenAddress, uint256 tokenIdOrAmount, string calldata dexSource)
        external
        onlyRole(LOCK_MANAGER_ROLE)
        nonReentrant
        whenNotPaused
        returns (uint256 assetIndex)
    {
        if (tokenAddress == address(0)) revert LPTokenLocker__InvalidAddress();
        if (!s_unlockSchedule.configured) revert LPTokenLocker__UnlockScheduleNotConfigured();

        // Handle based on token type
        if (tokenType == TokenType.ERC20) {
            if (tokenIdOrAmount == 0) revert LPTokenLocker__InvalidAmount();

            // Check if tokens are already owned by this contract
            uint256 currentBalance = IERC20(tokenAddress).balanceOf(address(this));
            if (currentBalance < tokenIdOrAmount) {
                // Transfer ERC20 tokens to this contract only if we don't have enough
                uint256 needed = tokenIdOrAmount - currentBalance;
                IERC20(tokenAddress).safeTransferFrom(msg.sender, address(this), needed);
            }
            // If we already have enough tokens, no transfer needed (already received via direct transfer)
        } else if (tokenType == TokenType.ERC721) {
            // Check if NFT is already owned by this contract
            address currentOwner = IERC721(tokenAddress).ownerOf(tokenIdOrAmount);
            if (currentOwner != address(this)) {
                // Transfer NFT to this contract only if we don't already own it
                // Transfer from the current owner, not from msg.sender
                IERC721(tokenAddress).safeTransferFrom(currentOwner, address(this), tokenIdOrAmount);
            }
            // If we already own it, no transfer needed (already received via direct transfer)
        } else {
            revert LPTokenLocker__UnsupportedTokenType();
        }

        // Create locked asset record
        LockedAsset memory newAsset = LockedAsset({
            tokenType: tokenType,
            tokenAddress: tokenAddress,
            tokenIdOrAmount: tokenIdOrAmount,
            lockEndTime: s_unlockSchedule.secondUnlockTime,
            isWithdrawn: false,
            dexSource: dexSource
        });

        s_lockedAssets.push(newAsset);
        assetIndex = s_lockedAssets.length - 1;

        // Store original amount for ERC20 partial withdrawal tracking
        if (tokenType == TokenType.ERC20) {
            s_originalAmounts[assetIndex] = tokenIdOrAmount;
        }

        emit AssetLocked(tokenType, tokenAddress, tokenIdOrAmount, dexSource, assetIndex);
        return assetIndex;
    }

    /**
     * @dev Withdraw assets according to unlock schedule
     * @param assetIndex Index of asset to withdraw
     * @param recipient Address to receive the asset
     * @param isPartialWithdrawal Whether this is a partial (25%) or full withdrawal
     * @return success Whether the withdrawal was successful
     */
    function withdrawAsset(uint256 assetIndex, address recipient, bool isPartialWithdrawal)
        external
        nonReentrant
        whenNotPaused
        returns (bool success)
    {
        // Allow calls from the contract itself (for legacy functions) or from LOCK_MANAGER_ROLE
        if (msg.sender != address(this) && !hasRole(LOCK_MANAGER_ROLE, msg.sender)) {
            revert AccessControlUnauthorizedAccount(msg.sender, LOCK_MANAGER_ROLE);
        }
        if (assetIndex >= s_lockedAssets.length) revert LPTokenLocker__InvalidAssetIndex();
        if (recipient == address(0)) revert LPTokenLocker__InvalidAddress();

        LockedAsset storage asset = s_lockedAssets[assetIndex];
        if (asset.isWithdrawn) revert LPTokenLocker__AssetAlreadyWithdrawn();

        // Check unlock timing
        if (isPartialWithdrawal) {
            if (block.timestamp < s_unlockSchedule.firstUnlockTime) revert LPTokenLocker__StillLocked();
            if (s_partiallyWithdrawn[assetIndex]) revert LPTokenLocker__AlreadyPartiallyWithdrawn();
        } else {
            if (block.timestamp < s_unlockSchedule.secondUnlockTime) revert LPTokenLocker__StillLocked();
        }

        // Handle withdrawal based on token type
        if (asset.tokenType == TokenType.ERC20) {
            uint256 withdrawAmount;

            if (isPartialWithdrawal) {
                // Withdraw 25% for first unlock
                uint256 originalAmount = s_originalAmounts[assetIndex];
                withdrawAmount = (originalAmount * s_unlockSchedule.firstUnlockPercentage) / PERCENTAGE_DENOMINATOR;
                s_partiallyWithdrawn[assetIndex] = true;

                // Update remaining amount in storage
                asset.tokenIdOrAmount -= withdrawAmount;

                emit PartialWithdrawal(assetIndex, 1, withdrawAmount, block.timestamp);
            } else {
                // Withdraw remaining amount
                withdrawAmount = asset.tokenIdOrAmount;
                asset.isWithdrawn = true;
            }

            IERC20(asset.tokenAddress).safeTransfer(recipient, withdrawAmount);
            emit AssetWithdrawn(TokenType.ERC20, asset.tokenAddress, withdrawAmount, recipient, assetIndex);
        } else if (asset.tokenType == TokenType.ERC721) {
            // NFTs cannot be partially withdrawn - only full withdrawal allowed
            if (isPartialWithdrawal) revert LPTokenLocker__NFTCannotBePartiallyWithdrawn();

            asset.isWithdrawn = true;
            IERC721(asset.tokenAddress).safeTransferFrom(address(this), recipient, asset.tokenIdOrAmount);
            emit AssetWithdrawn(TokenType.ERC721, asset.tokenAddress, asset.tokenIdOrAmount, recipient, assetIndex);
        }

        return true;
    }

    /**
     * @dev Extends the lock duration for all assets
     * @param additionalTime Time in seconds to extend the lock
     */
    function extendLockDuration(uint256 additionalTime) external onlyRole(LOCK_MANAGER_ROLE) {
        if (additionalTime == 0) revert LPTokenLocker__InvalidAmount();
        if (additionalTime > MAX_LOCK_EXTENSION) revert LPTokenLocker__InvalidAmount();
        if (!s_unlockSchedule.configured) revert LPTokenLocker__UnlockScheduleNotConfigured();

        uint256 previousEndTime = s_unlockSchedule.secondUnlockTime;

        // Extend unlock schedule
        s_unlockSchedule.firstUnlockTime += additionalTime;
        s_unlockSchedule.secondUnlockTime += additionalTime;

        // Extend all asset lock times
        for (uint256 i = 0; i < s_lockedAssets.length; i++) {
            if (!s_lockedAssets[i].isWithdrawn) {
                s_lockedAssets[i].lockEndTime += additionalTime;
            }
        }

        emit LockDurationExtended(previousEndTime, s_unlockSchedule.secondUnlockTime, additionalTime);
    }

    /**
     * @dev Emergency function to recover any ERC20 tokens sent to this contract (excluding locked assets)
     * @param tokenAddress Address of the token to recover
     * @param tokenAmount Amount of tokens to recover
     * @param recipient Address to send the recovered tokens to
     */
    function recoverERC20(address tokenAddress, uint256 tokenAmount, address recipient)
        external
        onlyRole(ASSET_RECOVERY_ROLE)
        nonReentrant
    {
        if (tokenAddress == address(0) || recipient == address(0)) revert LPTokenLocker__InvalidAddress();
        if (tokenAmount == 0) revert LPTokenLocker__InvalidAmount();

        // Check if this token is currently locked as an asset
        for (uint256 i = 0; i < s_lockedAssets.length; i++) {
            if (
                s_lockedAssets[i].tokenAddress == tokenAddress && s_lockedAssets[i].tokenType == TokenType.ERC20
                    && !s_lockedAssets[i].isWithdrawn
            ) {
                revert LPTokenLocker__InvalidAddress(); // Prevent recovering locked tokens
            }
        }

        IERC20(tokenAddress).safeTransfer(recipient, tokenAmount);
    }

    /**
     * @dev Pauses the contract, preventing withdrawals
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @dev Unpauses the contract, allowing withdrawals
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /* View Functions */

    /**
     * @dev Get details of a locked asset
     * @param assetIndex Index of the asset
     * @return tokenType Type of token (ERC20 or ERC721)
     * @return tokenAddress Address of the token contract
     * @return tokenIdOrAmount Token ID for NFT or amount for ERC20
     * @return lockEndTime When the asset can be fully withdrawn
     * @return isWithdrawn Whether the asset has been fully withdrawn
     * @return dexSource Source DEX name
     */
    function getLockedAsset(uint256 assetIndex)
        external
        view
        returns (
            TokenType tokenType,
            address tokenAddress,
            uint256 tokenIdOrAmount,
            uint256 lockEndTime,
            bool isWithdrawn,
            string memory dexSource
        )
    {
        if (assetIndex >= s_lockedAssets.length) revert LPTokenLocker__InvalidAssetIndex();

        LockedAsset memory asset = s_lockedAssets[assetIndex];
        return (
            asset.tokenType,
            asset.tokenAddress,
            asset.tokenIdOrAmount,
            asset.lockEndTime,
            asset.isWithdrawn,
            asset.dexSource
        );
    }

    /**
     * @dev Get the total number of locked assets
     * @return Total number of assets
     */
    function getLockedAssetsCount() external view returns (uint256) {
        return s_lockedAssets.length;
    }

    /**
     * @dev Get unlock schedule details
     * @return configured Whether unlock schedule is configured
     * @return firstUnlockTime Timestamp for first unlock
     * @return secondUnlockTime Timestamp for second unlock
     * @return firstUnlockPercentage Percentage to unlock at first unlock
     */
    function getUnlockSchedule()
        external
        view
        returns (bool configured, uint256 firstUnlockTime, uint256 secondUnlockTime, uint256 firstUnlockPercentage)
    {
        return (
            s_unlockSchedule.configured,
            s_unlockSchedule.firstUnlockTime,
            s_unlockSchedule.secondUnlockTime,
            s_unlockSchedule.firstUnlockPercentage
        );
    }

    /**
     * @dev Check if an asset has been partially withdrawn
     * @param assetIndex Index of the asset
     * @return Whether the asset has been partially withdrawn
     */
    function isPartiallyWithdrawn(uint256 assetIndex) external view returns (bool) {
        if (assetIndex >= s_lockedAssets.length) revert LPTokenLocker__InvalidAssetIndex();
        return s_partiallyWithdrawn[assetIndex];
    }

    /**
     * @dev Get the original amount for an ERC20 asset (for partial withdrawal calculations)
     * @param assetIndex Index of the asset
     * @return Original amount of the ERC20 asset
     */
    function getOriginalAmount(uint256 assetIndex) external view returns (uint256) {
        if (assetIndex >= s_lockedAssets.length) revert LPTokenLocker__InvalidAssetIndex();
        return s_originalAmounts[assetIndex];
    }

    /**
     * @dev Calculate remaining time until first unlock
     * @return Seconds remaining until first unlock (0 if already passed)
     */
    function getRemainingTimeUntilFirstUnlock() external view returns (uint256) {
        if (!s_unlockSchedule.configured) return 0;
        return
            block.timestamp >= s_unlockSchedule.firstUnlockTime ? 0 : s_unlockSchedule.firstUnlockTime - block.timestamp;
    }

    /**
     * @dev Calculate remaining time until second unlock
     * @return Seconds remaining until second unlock (0 if already passed)
     */
    function getRemainingTimeUntilSecondUnlock() external view returns (uint256) {
        if (!s_unlockSchedule.configured) return 0;
        return
            block.timestamp >= s_unlockSchedule.secondUnlockTime
                ? 0
                : s_unlockSchedule.secondUnlockTime - block.timestamp;
    }

    /* Backward Compatibility Functions */
    /* These functions maintain compatibility with the original LPTokenLocker interface */

    // Legacy role definition for backward compatibility (maps to ASSET_RECOVERY_ROLE)
    bytes32 public constant TOKEN_RECOVERY_ROLE = ASSET_RECOVERY_ROLE;

    // Legacy events for backward compatibility
    event TokensLocked(address indexed token, uint256 amount, uint256 lockDuration, uint256 timestamp);
    event TokensWithdrawn(address indexed token, uint256 amount, address indexed recipient, uint256 timestamp);
    event LockManagerTransferred(address indexed previousManager, address indexed newManager);

    /**
     * @dev Legacy function: Returns the lock end time (for backward compatibility)
     * @return Timestamp when tokens can be withdrawn
     */
    function getLockEndTime() external view returns (uint256) {
        if (!s_unlockSchedule.configured) return 0;
        return s_unlockSchedule.secondUnlockTime;
    }

    /**
     * @dev Legacy function: Calculates remaining time until unlock (for backward compatibility)
     * @return Seconds remaining until tokens can be withdrawn
     */
    function getRemainingTimeUntilUnlock() external view returns (uint256) {
        return this.getRemainingTimeUntilSecondUnlock();
    }

    /**
     * @dev Legacy function: Returns the initial lock duration (for backward compatibility)
     * @return Original lock duration in seconds (returns 0 for new universal implementation)
     */
    function getInitialLockDuration() external pure returns (uint256) {
        return 0; // Not applicable in universal implementation
    }

    /**
     * @dev Legacy function: Returns the address of the locked LP token (for backward compatibility)
     * @return Address of the first locked ERC20 token, or zero address if none
     */
    function getLockedToken() external view returns (address) {
        // Return the first ERC20 token found, for backward compatibility
        for (uint256 i = 0; i < s_lockedAssets.length; i++) {
            if (s_lockedAssets[i].tokenType == TokenType.ERC20) {
                return s_lockedAssets[i].tokenAddress;
            }
        }
        return address(0);
    }

    /**
     * @dev Legacy function: Allows partial withdrawal according to the unlock schedule (for backward compatibility)
     * @param recipient Address to receive the withdrawn tokens
     * @return amount Amount of tokens withdrawn
     */
    function withdrawPartial(address recipient)
        external
        whenNotPaused
        onlyRole(LOCK_MANAGER_ROLE)
        returns (uint256 amount)
    {
        // Find the first ERC20 asset that can be partially withdrawn
        for (uint256 i = 0; i < s_lockedAssets.length; i++) {
            if (
                s_lockedAssets[i].tokenType == TokenType.ERC20 && !s_lockedAssets[i].isWithdrawn
                    && !s_partiallyWithdrawn[i] && block.timestamp >= s_unlockSchedule.firstUnlockTime
            ) {
                // SECURITY FIX: Handle return value from withdrawAsset
                bool success = this.withdrawAsset(i, recipient, true);
                require(success, "Partial withdrawal failed");

                // Calculate the amount that was withdrawn
                uint256 originalAmount = s_originalAmounts[i];
                amount = (originalAmount * s_unlockSchedule.firstUnlockPercentage) / PERCENTAGE_DENOMINATOR;

                // Emit legacy event
                emit TokensWithdrawn(s_lockedAssets[i].tokenAddress, amount, recipient, block.timestamp);
                return amount;
            }
        }

        revert LPTokenLocker__NoAssetsToWithdraw();
    }

    /**
     * @dev Legacy function: Allows withdrawal of all locked tokens after the lock period ends (for backward compatibility)
     * @param recipient Address to receive the withdrawn tokens
     */
    function withdrawTokens(address recipient) external whenNotPaused onlyRole(LOCK_MANAGER_ROLE) {
        if (block.timestamp < s_unlockSchedule.secondUnlockTime) revert LPTokenLocker__StillLocked();

        uint256 totalWithdrawn = 0;
        address tokenAddress = address(0);

        // Withdraw all remaining ERC20 assets
        for (uint256 i = 0; i < s_lockedAssets.length; i++) {
            if (s_lockedAssets[i].tokenType == TokenType.ERC20 && !s_lockedAssets[i].isWithdrawn) {
                uint256 amount = s_lockedAssets[i].tokenIdOrAmount;
                tokenAddress = s_lockedAssets[i].tokenAddress;

                // SECURITY FIX: Handle return value from withdrawAsset
                bool success = this.withdrawAsset(i, recipient, false);
                require(success, "Withdrawal failed");
                totalWithdrawn += amount;
            }
        }

        if (totalWithdrawn == 0) revert LPTokenLocker__NoAssetsToWithdraw();

        // Emit legacy event
        emit TokensWithdrawn(tokenAddress, totalWithdrawn, recipient, block.timestamp);
    }

    /**
     * @dev Legacy function: Transfers lock manager role to a new address (for backward compatibility)
     * @param newManager Address of the new lock manager
     */
    function transferLockManager(address newManager) external onlyRole(LOCK_MANAGER_ROLE) {
        if (newManager == address(0)) revert LPTokenLocker__InvalidAddress();

        revokeRole(LOCK_MANAGER_ROLE, _msgSender());
        grantRole(LOCK_MANAGER_ROLE, newManager);

        emit LockManagerTransferred(_msgSender(), newManager);
    }
}
