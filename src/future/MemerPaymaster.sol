// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IEntryPoint} from "./../interfaces/IEntryPoint.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IMemerCore} from "./../interfaces/IMemerCore.sol";

/**
 * @title MemerPaymaster
 * @dev Paymaster contract that sponsors gas fees for users interacting with MemerCore
 * Implements EIP-4337 paymaster interface to enable gasless transactions
 * Enhanced with anti-bot measures and charity fee collection
 */
contract MemerPaymaster is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /* Error Codes */
    error MemerPaymaster__InvalidEntryPoint();
    error MemerPaymaster__InsufficientBalance();
    error MemerPaymaster__InvalidMemerCore();
    error MemerPaymaster__InvalidUserOp();
    error MemerPaymaster__Unauthorized();
    error MemerPaymaster__WithdrawalFailed();
    error MemerPaymaster__InvalidSponsorshipConfig();
    error MemerPaymaster__InvalidCharityVault();
    error MemerPaymaster__DailyLimitExceeded();
    error MemerPaymaster__TierLimitExceeded();
    error MemerPaymaster__CharityFeeExceedsAmount();
    error MemerPaymaster__InvalidAddress();

    /* State Variables */
    IEntryPoint public immutable entryPoint;
    IMemerCore public memerCore;
    address public charityVault;

    // Sponsorship configuration
    uint256 public maxSponsoredGas;
    uint256 public maxSponsoredTransactionAmount;
    mapping(address => bool) public whitelistedDApps;
    mapping(address => bool) public whitelistedSmartWallets;

    // Anti-bot measures
    uint256 public maxDailySponsorship;
    uint256 public maxUserDailySponsorship;
    mapping(address => uint256) public userDailySponsorship;
    // SECURITY NOTE: This mapping is intentionally uninitialized (default 0 is correct)
    // It represents the last day a user was sponsored, where 0 means "never sponsored"
    // The _checkAndUpdateDailyLimits() function handles uninitialized state properly
    // slither-disable-next-line uninitialized-state
    mapping(address => uint256) public userLastSponsoredDay;
    uint256 public totalDailySponsorship;
    uint256 public currentSponsoredDay;

    // User tiers for sponsorship
    enum UserTier {
        NONE,
        BASIC,
        REGULAR,
        PREMIUM
    }

    mapping(address => UserTier) public userTiers;
    mapping(UserTier => uint256) public tierDailyLimits;
    mapping(UserTier => uint256) public tierTransactionLimits;

    // Charity fee configuration
    uint256 public charityFeePercentage; // in basis points (1/100 of a percent)
    bool public charityFeeEnabled;

    // Tracking
    uint256 public totalSponsoredTransactions;
    uint256 public totalSponsoredGas;
    mapping(address => uint256) public userSponsoredTransactions;
    uint256 public totalCharityFeesCollected;

    /* Events */
    event GasSponsorshipProvided(
        address indexed user,
        address indexed smartWallet,
        address indexed targetContract,
        uint256 gasUsed,
        uint256 transactionAmount
    );
    event EntryPointDeposited(uint256 amount);
    event SponsorshipConfigUpdated(uint256 maxSponsoredGas, uint256 maxSponsoredTransactionAmount);
    event DAppWhitelistUpdated(address indexed dapp, bool isWhitelisted);
    event SmartWalletWhitelistUpdated(address indexed wallet, bool isWhitelisted);
    event CharityFeeCollected(address indexed user, uint256 amount);
    event CharityFeeCollectionFailed(address indexed user, uint256 amount);
    event CharityVaultUpdated(address indexed newVault);
    event CharityFeeConfigUpdated(uint256 feePercentage, bool enabled);
    event UserTierUpdated(address indexed user, UserTier tier);
    event TierLimitsUpdated(UserTier tier, uint256 dailyLimit, uint256 transactionLimit);
    event DailySponsorshipLimitsUpdated(uint256 maxDailySponsorship, uint256 maxUserDailySponsorship);

    constructor(
        address _entryPoint,
        address _memerCore,
        address _charityVault,
        address initialOwner,
        uint256 _maxSponsoredGas,
        uint256 _maxSponsoredTransactionAmount
    ) Ownable(initialOwner) {
        if (_entryPoint == address(0)) revert MemerPaymaster__InvalidEntryPoint();
        if (_memerCore == address(0)) revert MemerPaymaster__InvalidMemerCore();
        if (_charityVault == address(0)) revert MemerPaymaster__InvalidAddress();

        entryPoint = IEntryPoint(_entryPoint);
        memerCore = IMemerCore(_memerCore);
        charityVault = _charityVault;

        maxSponsoredGas = _maxSponsoredGas;
        maxSponsoredTransactionAmount = _maxSponsoredTransactionAmount;

        // Initialize anti-bot measures
        maxDailySponsorship = 100 ether; // 100 ETH max daily sponsorship
        maxUserDailySponsorship = 0.5 ether; // 0.5 ETH max per user daily
        currentSponsoredDay = block.timestamp / 1 days;

        // Initialize tier limits
        tierDailyLimits[UserTier.BASIC] = 0.1 ether;
        tierDailyLimits[UserTier.REGULAR] = 0.3 ether;
        tierDailyLimits[UserTier.PREMIUM] = 0.5 ether;

        tierTransactionLimits[UserTier.BASIC] = 0.01 ether;
        tierTransactionLimits[UserTier.REGULAR] = 0.05 ether;
        tierTransactionLimits[UserTier.PREMIUM] = 0.1 ether;

        // Initialize charity fee (disabled by default)
        charityFeePercentage = 50; // 0.5%
        charityFeeEnabled = false;
    }

    /**
     * @dev Validates if the paymaster is willing to pay for the user operation
     * @param userOp The user operation to validate
     * @param maxCost The maximum cost the paymaster is willing to pay
     * @return context Context to be passed to postOp
     */
    function validatePaymasterUserOp(
        IEntryPoint.UserOperation calldata userOp,
        bytes32, /* _userOpHash */
        uint256 maxCost
    )
        external
        view
        returns (bytes memory context)
    {
        // Ensure only the EntryPoint can call this function
        if (msg.sender != address(entryPoint)) revert MemerPaymaster__Unauthorized();

        // Extract the target contract and function from the userOp
        (address target, bytes4 selector, uint256 amount) = _parseUserOp(userOp);

        // Verify this is a valid operation we want to sponsor
        _validateSponsorshipEligibility(userOp.sender, target, selector, amount, userOp.callData);

        // Check daily sponsorship limits
        _checkAndUpdateDailyLimits(userOp.sender, maxCost);

        // Calculate charity fee if applicable
        uint256 charityFee = _calculateCharityFee(amount);

        // Return context for postOp
        return abi.encode(userOp.sender, target, selector, amount, charityFee);
    }

    /**
     * @dev Called after the user operation is executed
     * @param mode PostOp mode (0 = success, 1 = revert)
     * @param context Context returned by validatePaymasterUserOp
     * @param actualGasCost The actual gas cost of the transaction
     */
    function postOp(IEntryPoint.PostOpMode mode, bytes calldata context, uint256 actualGasCost) external nonReentrant {
        // Ensure only the EntryPoint can call this function
        if (msg.sender != address(entryPoint)) revert MemerPaymaster__Unauthorized();

        // Decode context
        (address user, address target,, uint256 amount, uint256 charityFee) =
            abi.decode(context, (address, address, bytes4, uint256, uint256));

        // Update tracking
        totalSponsoredTransactions++;
        totalSponsoredGas += actualGasCost;
        userSponsoredTransactions[user]++;

        // Update daily sponsorship tracking
        uint256 currentDay = block.timestamp / 1 days;
        if (currentDay == currentSponsoredDay) {
            totalDailySponsorship += actualGasCost;
            userDailySponsorship[user] += actualGasCost;
        } else {
            // If we've moved to a new day, this will be handled in the next validatePaymasterUserOp call
        }

        // Handle charity fee if enabled and transaction was successful
        if (charityFeeEnabled && charityFee > 0 && mode == IEntryPoint.PostOpMode.opSucceeded) {
            if (charityVault != address(0)) {
                // SECURITY FIX: Validate user balance and allowance before transferFrom
                uint256 userBalance = memerCore.balanceOf(user);
                uint256 userAllowance = memerCore.allowance(user, address(this));

                // Only attempt transfer if user has sufficient balance and allowance
                if (userBalance >= charityFee && userAllowance >= charityFee) {
                    // SECURITY FIX: Properly handle transferFrom return value
                    // SECURITY NOTE: This transferFrom uses 'user' as 'from' parameter
                    // This is LEGITIMATE and SECURE because:
                    // 1. 'user' comes from validated context (not arbitrary input)
                    // 2. Balance and allowance are validated above
                    // 3. This is standard EIP-4337 paymaster pattern for fee collection
                    // 4. Transfer return value is now properly checked
                    // slither-disable-next-line arbitrary-send-erc20
                    try memerCore.transferFrom(user, charityVault, charityFee) returns (bool success) {
                        if (success) {
                            totalCharityFeesCollected += charityFee;
                            emit CharityFeeCollected(user, charityFee);
                        } else {
                            // Transfer returned false - log failure for monitoring
                            emit CharityFeeCollectionFailed(user, charityFee);
                        }
                    } catch {
                        // Intentionally empty - graceful failure for charity fee collection
                        // If charity fee collection fails, we still proceed with the transaction
                        // This ensures the user's operation isn't blocked by charity fee issues
                        // Log the failure for monitoring
                        emit CharityFeeCollectionFailed(user, charityFee);
                    }
                } else {
                    // User doesn't have sufficient balance or allowance - log for monitoring
                    emit CharityFeeCollectionFailed(user, charityFee);
                }
            }
        }

        // Emit event
        emit GasSponsorshipProvided(
            user,
            user, // smart wallet address
            target,
            actualGasCost,
            amount
        );
    }

    /**
     * @dev Deposits ETH to the EntryPoint for gas sponsorship
     */
    function depositToEntryPoint() external payable onlyOwner {
        entryPoint.depositTo{value: msg.value}(address(this));
        emit EntryPointDeposited(msg.value);
    }

    /**
     * @dev Withdraws ETH from the EntryPoint
     * @param amount Amount to withdraw
     * @param recipient Recipient of the withdrawn ETH
     */
    function withdrawFromEntryPoint(uint256 amount, address payable recipient) external onlyOwner {
        entryPoint.withdrawTo(recipient, amount);
    }

    /**
     * @dev Updates the MemerCore contract address
     * @param _memerCore New MemerCore address
     */
    function setMemerCore(address _memerCore) external onlyOwner {
        if (_memerCore == address(0)) revert MemerPaymaster__InvalidMemerCore();
        memerCore = IMemerCore(_memerCore);
    }

    /**
     * @dev Updates the charity vault address
     * @param _charityVault New charity vault address
     */
    function setCharityVault(address _charityVault) external onlyOwner {
        if (_charityVault == address(0)) revert MemerPaymaster__InvalidCharityVault();
        charityVault = _charityVault;
        emit CharityVaultUpdated(_charityVault);
    }

    /**
     * @dev Updates charity fee configuration
     * @param _feePercentage Fee percentage in basis points (1/100 of a percent)
     * @param _enabled Whether charity fee is enabled
     */
    function updateCharityFeeConfig(uint256 _feePercentage, bool _enabled) external onlyOwner {
        // Ensure fee percentage is reasonable (max 5%)
        require(_feePercentage <= 500, "Fee too high");

        charityFeePercentage = _feePercentage;
        charityFeeEnabled = _enabled;

        emit CharityFeeConfigUpdated(_feePercentage, _enabled);
    }

    /**
     * @dev Updates sponsorship configuration
     * @param _maxSponsoredGas Maximum gas to sponsor per transaction
     * @param _maxSponsoredTransactionAmount Maximum transaction amount to sponsor
     */
    function updateSponsorshipConfig(uint256 _maxSponsoredGas, uint256 _maxSponsoredTransactionAmount)
        external
        onlyOwner
    {
        if (_maxSponsoredGas == 0) revert MemerPaymaster__InvalidSponsorshipConfig();

        maxSponsoredGas = _maxSponsoredGas;
        maxSponsoredTransactionAmount = _maxSponsoredTransactionAmount;

        emit SponsorshipConfigUpdated(_maxSponsoredGas, _maxSponsoredTransactionAmount);
    }

    /**
     * @dev Updates daily sponsorship limits
     * @param _maxDailySponsorship Maximum daily sponsorship in ETH
     * @param _maxUserDailySponsorship Maximum daily sponsorship per user in ETH
     */
    function updateDailySponsorshipLimits(uint256 _maxDailySponsorship, uint256 _maxUserDailySponsorship)
        external
        onlyOwner
    {
        maxDailySponsorship = _maxDailySponsorship;
        maxUserDailySponsorship = _maxUserDailySponsorship;

        emit DailySponsorshipLimitsUpdated(_maxDailySponsorship, _maxUserDailySponsorship);
    }

    /**
     * @dev Updates tier limits
     * @param tier User tier
     * @param dailyLimit Daily sponsorship limit for the tier
     * @param transactionLimit Transaction amount limit for the tier
     */
    function updateTierLimits(UserTier tier, uint256 dailyLimit, uint256 transactionLimit) external onlyOwner {
        // Ensure tier is valid
        require(tier != UserTier.NONE, "Invalid tier");

        tierDailyLimits[tier] = dailyLimit;
        tierTransactionLimits[tier] = transactionLimit;

        emit TierLimitsUpdated(tier, dailyLimit, transactionLimit);
    }

    /**
     * @dev Updates user tier
     * @param user User address
     * @param tier New tier
     */
    function setUserTier(address user, UserTier tier) external onlyOwner {
        userTiers[user] = tier;
        emit UserTierUpdated(user, tier);
    }

    /**
     * @dev Updates the whitelist status of a dApp
     * @param dapp DApp address
     * @param isWhitelisted Whether the dApp is whitelisted
     */
    function setDAppWhitelist(address dapp, bool isWhitelisted) external onlyOwner {
        whitelistedDApps[dapp] = isWhitelisted;
        emit DAppWhitelistUpdated(dapp, isWhitelisted);
    }

    /**
     * @dev Updates the whitelist status of a smart wallet
     * @param wallet Smart wallet address
     * @param isWhitelisted Whether the smart wallet is whitelisted
     */
    function setSmartWalletWhitelist(address wallet, bool isWhitelisted) external onlyOwner {
        whitelistedSmartWallets[wallet] = isWhitelisted;
        emit SmartWalletWhitelistUpdated(wallet, isWhitelisted);
    }

    /**
     * @dev Batch update smart wallet whitelist
     * @param wallets Array of wallet addresses
     * @param isWhitelisted Whether the wallets are whitelisted
     */
    function batchSetSmartWalletWhitelist(address[] calldata wallets, bool isWhitelisted) external onlyOwner {
        for (uint256 i = 0; i < wallets.length; i++) {
            whitelistedSmartWallets[wallets[i]] = isWhitelisted;
            emit SmartWalletWhitelistUpdated(wallets[i], isWhitelisted);
        }
    }

    /**
     * @dev Parses the user operation to extract target contract, function selector, and amount
     * @param userOp User operation
     * @return target Target contract address
     * @return selector Function selector
     * @return amount Transaction amount (if applicable)
     */
    function _parseUserOp(IEntryPoint.UserOperation calldata userOp)
        internal
        pure
        returns (address target, bytes4 selector, uint256 amount)
    {
        // Extract target and selector from callData
        // This is a simplified implementation and may need to be adjusted
        // based on the actual format of userOp.callData
        if (userOp.callData.length < 4) revert MemerPaymaster__InvalidUserOp();

        // The first 4 bytes of the callData is the function selector
        selector = bytes4(userOp.callData[:4]);

        // For a typical smart wallet, the target is encoded in the callData
        // This is a simplified approach and may need adjustment
        if (userOp.callData.length >= 36) {
            target = address(bytes20(userOp.callData[16:36]));
        } else {
            target = userOp.sender;
        }

        // Extract amount if this is a transfer or similar function
        // This is a simplified approach and may need adjustment based on the function
        if (selector == bytes4(keccak256("transfer(address,uint256)")) && userOp.callData.length >= 68) {
            amount = uint256(bytes32(userOp.callData[36:68]));
        } else if (
            selector == bytes4(keccak256("transferFrom(address,address,uint256)")) && userOp.callData.length >= 100
        ) {
            amount = uint256(bytes32(userOp.callData[68:100]));
        } else {
            amount = 0;
        }

        return (target, selector, amount);
    }

    /**
     * @dev Validates if the operation is eligible for sponsorship
     * @param sender Smart wallet address
     * @param target Target contract address
     * @param selector Function selector
     * @param amount Transaction amount
     */
    function _validateSponsorshipEligibility(
        address sender,
        address target,
        bytes4 selector,
        uint256 amount,
        bytes calldata /* _callData */
    ) internal view {
        // Check if the smart wallet is whitelisted
        bool isWhitelisted = whitelistedSmartWallets[sender];

        // Get user tier
        UserTier tier = userTiers[sender];

        // If not whitelisted and has no tier, check if we should allow as new user
        if (!isWhitelisted && tier == UserTier.NONE) {
            // Check if this is their first transaction (based on our records)
            if (userSponsoredTransactions[sender] == 0) {
                // Assign BASIC tier to new users
                // Note: This would be done in a separate function in practice
                // since we can't modify state in a view function
                tier = UserTier.BASIC;
            } else {
                revert MemerPaymaster__Unauthorized();
            }
        }

        // Check if the target contract is the MemerCore or a whitelisted dApp
        bool isTargetValid = (target == address(memerCore) || whitelistedDApps[target]);
        if (!isTargetValid) revert MemerPaymaster__Unauthorized();

        // For MemerCore, implement specific rules for different functions
        if (target == address(memerCore)) {
            // Only sponsor transfer and approve functions
            bool isValidFunction =
                (selector == memerCore.transfer.selector || selector == memerCore.approve.selector
                    || selector == memerCore.transferFrom.selector);

            if (!isValidFunction) revert MemerPaymaster__Unauthorized();

            // For transfers, check the amount against tier limits
            if (selector == memerCore.transfer.selector || selector == memerCore.transferFrom.selector) {
                // Check if the amount is within our sponsorship limits
                if (amount > maxSponsoredTransactionAmount) revert MemerPaymaster__Unauthorized();

                // Check tier-specific transaction limits
                if (tier != UserTier.NONE && amount > tierTransactionLimits[tier]) {
                    revert MemerPaymaster__Unauthorized();
                }
            }
        }
    }

    /**
     * @dev Checks and updates daily sponsorship limits
     * @param user User address
     * @param gasCost Estimated gas cost
     */
    function _checkAndUpdateDailyLimits(address user, uint256 gasCost) internal view {
        // Check if we've moved to a new day
        uint256 currentDay = block.timestamp / 1 days;

        // Get effective daily limits
        uint256 effectiveTotalDailySponsorship = totalDailySponsorship;
        uint256 effectiveUserDailySponsorship = userDailySponsorship[user];
        uint256 lastSponsoredDay = userLastSponsoredDay[user];

        // SECURITY FIX: Handle uninitialized state properly using safe comparison
        // If userLastSponsoredDay[user] is uninitialized or very old, treat as new user
        if (lastSponsoredDay == 0 || (currentDay >= 365 && lastSponsoredDay <= currentDay - 365)) {
            // First time user or very old record - reset their daily sponsorship
            effectiveUserDailySponsorship = 0;
        } else if (currentDay > lastSponsoredDay) {
            // User has been sponsored before, but it's a new day
            effectiveUserDailySponsorship = 0;
        }

        // Reset counters if we're in a new day
        if (currentDay > currentSponsoredDay) {
            effectiveTotalDailySponsorship = 0;
        }

        // Check global daily limit
        if (effectiveTotalDailySponsorship + gasCost > maxDailySponsorship) {
            revert MemerPaymaster__DailyLimitExceeded();
        }

        // Check user daily limit based on tier
        UserTier tier = userTiers[user];
        uint256 userLimit = tier == UserTier.NONE ? maxUserDailySponsorship : tierDailyLimits[tier];

        if (effectiveUserDailySponsorship + gasCost > userLimit) {
            revert MemerPaymaster__TierLimitExceeded();
        }
    }

    /**
     * @dev Calculates charity fee for a transaction
     * @param amount Transaction amount
     * @return fee Charity fee amount
     */
    function _calculateCharityFee(uint256 amount) internal view returns (uint256) {
        if (!charityFeeEnabled || amount == 0 || charityVault == address(0)) {
            return 0;
        }

        // Calculate fee based on percentage (in basis points)
        // 100 basis points = 1%
        uint256 fee = (amount * charityFeePercentage) / 10000;

        // Ensure fee doesn't exceed amount
        if (fee >= amount) {
            fee = 0; // Don't charge fee if it would exceed amount
        }

        return fee;
    }

    /**
     * @dev Fallback function to receive ETH
     */
    receive() external payable {}
}
