// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@ozupgradeable/contracts/access/OwnableUpgradeable.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {IMemerCharityVault} from "./interfaces/IMemerCharityVault.sol";
import {IMemerUSDTierManager} from "./interfaces/IMemerUSDTierManager.sol";

/**
 * @title MemerFeatures
 * @dev Upgradeable contract containing all non-core Memer token features
 */
contract MemerFeatures is UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /* Error Codes */
    error MemerFeatures__InvalidCharityVault();
    error MemerFeatures__FeeExceedsLimit();
    error MemerFeatures__CannotRecoverOwnTokens();
    error MemerFeatures__InsufficientBalanceToRecover();
    error MemerFeatures__TooManyRecipients();
    error MemerFeatures__ArraysLengthMismatch();
    error MemerFeatures__MaxTransferAmountMustBeGreaterThanZero();
    error MemerFeatures__MaxWalletAmountMustBeGreaterThanZero();
    error MemerFeatures__GrowthIntervalNotElapsed();
    error MemerFeatures__ContractAddressCannotBeZero();
    error MemerFeatures__InvalidMemerCoreAddress();
    error MemerFeatures__InvalidOwnerAddress();
    error MemerFeatures__TransferFailed();
    error MemerFeatures__DailyTransferLimitExceeded(uint256 currentAmount, uint256 limit);
    error MemerFeatures__TierExceedsMax();
    error MemerFeatures__CooldownPeriodNotElapsed();
    error MemerFeatures__InvalidAddress();
    error MemerFeatures__ExceedsWalletDistributionLimit(
        uint256 currentDistribution, uint256 requestedAmount, uint256 maxAllowed
    );
    error MemerFeatures__DistributionTransferFailed(address sender, address recipient, uint256 amount);
    error MemerFeatures__WalletNotConfiguredForDistribution();
    error MemerFeatures__WouldExceedTotalSupply();
    error MemerFeatures__AllocationMustBePositive();
    error MemerFeatures__DistributionAlreadyComplete();
    error MemerFeatures__AmountMustMatchAllocation();
    error MemerFeatures__TotalSupplyMustBeGreaterThanZero();
    error MemerFeatures__BatchTooLarge();
    error MemerFeatures__ChainlinkPriceFeedFailed();
    error MemerFeatures__InvalidPriceFeedAddress();
    error MemerFeatures__PoolAddressNotSet();
    error MemerFeatures__InvalidPoolAddress();
    error MemerFeatures__InvalidTierForConfiguration();
    error MemerFeatures__InvalidUSDTierParameters();
    error MemerFeatures__GraduationScoreCannotDecrease();
    error MemerFeatures__PoolDoesNotContainMemerToken();
    error MemerFeatures__PoolHasNoReserves();

    /* Constants */
    // Airdrop Constants
    uint256 public constant MAX_BATCH_SIZE = 1000; // Adjust based on testing with Base gas limits

    // Time Constants
    uint256 public constant LAUNCH_PHASE_DURATION = 1; // 1 second - effectively disables controlled launch
    // uint256 public constant BASE_TRANSFER_COOLDOWN = 1 minutes;

    // Tier Constants
    uint8 private constant TIER_RETAIL = 0;
    uint8 private constant TIER_VERIFIED = 1;
    uint8 private constant TIER_INSTITUTIONAL = 2;

    // Trading Constants
    uint8 private constant TRADING_ENABLED_FLAG = 2;

    // Charity Constants
    uint8 private constant CHARITY_ENABLED_FLAG = 1;

    // Supply Variables
    uint256 private s_totalConfiguredAllocation;
    uint256 private s_totalDistributed;

    // Mapping to track core distribution wallets
    mapping(bytes32 => DistributionConfig) private s_distributionConfigs;

    /* State Variables */
    // Transfer Limits
    TransferLimits public s_transferLimits;

    // Track overall distribution state
    bool private s_initialDistributionComplete;

    // Struct reference variables
    CoreConfig private s_core;
    TransferConfig private s_transfer;
    DistributionTracking private s_distribution;

    // USD Tier Manager reference
    IMemerUSDTierManager private s_usdTierManager;

    /* Structs */
    /* Internal Storage Structs */
    struct CoreConfig {
        // Contract references
        IERC20 memerCore;
        IMemerCharityVault charityVault;
        // Trading and charity flags
        uint8 flags;
        // Charity reference variables
        uint256 charityFeePercentage;
        // Token distribution tracking
        bool initialDistributionComplete;
        bool isOneTimeOnly;
    }

    // Immutable configuration for distribution wallets
    struct DistributionConfig {
        address wallet;
        uint256 allocation;
        bool configured;
        bool distributed;
        bool isOneTimeOnly; // Add this new field
    }

    struct TransferConfig {
        // Whitelists
        mapping(address => bool) largeTraderWhitelist;
        mapping(address => bool) whitelist;
        // Transfer variables
        mapping(address => uint256) lastTransferTime;
    }

    struct DistributionTracking {
        mapping(address => uint256) distributedAmounts;
        uint256 totalDistributed;
    }

    // Transfer Limits
    struct TransferLimits {
        uint256 maxTransferAmount;
        uint256 maxWalletAmount;
        uint256 maxTransferAmountInitial;
        uint256 maxTransferAmountFinal;
        uint256 transferAmountGrowthInterval;
        uint256 lastTransferAmountGrowthTime;
    }

    // Storage gap for upgrade safety
    uint256[50] private __gap; // storage gap for upgradeable contracts

    /* Events */
    event CharityEnabled(bool enabled);
    event CharityVaultSet(address indexed vault);
    event CharityFeeUpdated(uint256 newFee);

    event TradingEnabled();
    event TradingDisabled();

    event WhitelistUpdated(address indexed account, bool isWhitelisted);
    event LargeTraderWhitelistUpdated(address indexed trader, bool isWhitelisted);

    event MaxWalletAmountSet(uint256 amount);
    event MaxTransferAmountSet(uint256 amount);
    event MaxTransferAmountProgressed(uint256 newMaxTransferAmount);

    event TokensRecovered(address indexed token, uint256 amount);
    event EthWithdrawn(uint256 amount);

    event Airdropped(address[] recipients, uint256[] amounts);
    event BulkAirdropped(uint256 indexed batchId, address[] recipients, uint256[] amounts);

    event WalletTierChanged(address indexed wallet, uint8 previousTier, uint8 newTier, string reason);
    event TierParametersUpdated(uint8 tier, uint256 maxTransfer, uint256 maxDaily, uint256 maxBalance);

    event DistributionWalletConfigured(bytes32 indexed walletKey, address indexed wallet, uint256 allocation);
    event InitialTokenDistribution(address indexed distributionWallet, uint256 amount, uint256 totalDistributed);

    event DefaultTiersInitialized();

    // Event to help track position changes
    event PositionChange(address indexed wallet, int256 burstPosition, int256 dailyPosition, uint256 timestamp);

    // USD Tier System Governance Events
    event ETHUSDPriceFeedUpdated(address indexed oldPriceFeed, address indexed newPriceFeed);
    event USDTierConfigUpdated(
        uint8 indexed tier, uint256 maxTradeUSD, uint256 maxDailyUSD, uint256 cooldownPeriod, uint256 graduationScore
    );
    event PoolAddressUpdated(address indexed oldPool, address indexed newPool);

    /* Functions */
    // Constructor
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
        if (address(this) == address(0)) {
            revert MemerFeatures__ContractAddressCannotBeZero();
        }
    }

    /**
     * @dev Initializes the contract
     * @param _memerCore Address of the MemerCore contract
     * @param initialOwner Initial owner of the contract
     */
    function initialize(address _memerCore, address initialOwner) public initializer {
        // Existing initialization
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();

        if (_memerCore == address(0)) revert MemerFeatures__InvalidMemerCoreAddress();
        if (initialOwner == address(0)) revert MemerFeatures__InvalidOwnerAddress();

        // Initialize core config
        s_core.memerCore = IERC20(_memerCore);

        // Initialize transfer limits
        _initializeTransferLimits();

        // Initialize distribution tracking
        s_distribution.totalDistributed = 0;
        // Note: Mappings like distributedAmounts will be zero by default

        // Initialize distribution state
        s_initialDistributionComplete = false;

        // Initialize USD-based tier system (Step 2)
        _initializeUSDTierSystem();
    }

    /**
     * @dev Initialize USD Tier Manager reference
     * @dev This will be called during contract initialization
     */
    function _initializeUSDTierSystem() private {
        // USD Tier Manager will be set separately via setUSDTierManager
        // This function is kept for compatibility but no longer initializes the old system
    }

    /* Internal Helper Functions */
    function _initializeTransferLimits() private {
        uint256 totalSupply = s_core.memerCore.totalSupply();
        if (totalSupply <= 0) {
            revert MemerFeatures__TotalSupplyMustBeGreaterThanZero();
        }

        s_transferLimits = TransferLimits({
            maxTransferAmount: totalSupply / 100, // This is the current active limit (updatedby progression)
            maxWalletAmount: totalSupply / 100, // global wallet holding limit (1% of total supply)
            maxTransferAmountInitial: totalSupply / 100, // Starting point for progression
            maxTransferAmountFinal: totalSupply / 100, // Final limit after progression
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });
    }

    // Add this method to MemerFeatures.sol
    function overrideTransferLimitsForTesting(TransferLimits memory newLimits) external onlyOwner {
        // This method allows dynamic modification of transfer limits
        // IMPORTANT: ONLY to be used in testing environments
        s_transferLimits = newLimits;
    }

    // Automated tier evaluation - permanent tiers (only upgrades, no downgrades)
    function evaluateWalletTier(address wallet) public {
        // Delegate to USD-based graduation system (handles all balance checking and tier updates)
        if (address(s_usdTierManager) != address(0)) {
            s_usdTierManager.evaluateAndUpgradeTier(wallet);
        }
        // All tracking handled by USD Tier Manager
    }

    // Whitelist Critical Addresses
    function whitelistAddresses(address[] calldata addresses, bool isWhitelisted) external onlyOwner {
        for (uint256 i = 0; i < addresses.length; i++) {
            // Only manage whitelist status - don't modify tier assignments
            s_transfer.whitelist[addresses[i]] = isWhitelisted;
        }
    }

    function updateSingleWhitelist(address account, bool isWhitelisted) external onlyOwner {
        // Only manage whitelist status - don't modify tier assignments
        s_transfer.whitelist[account] = isWhitelisted;
        emit WhitelistUpdated(account, isWhitelisted);
    }

    // Charity Management Functions
    function toggleCharity(bool enabled) external onlyOwner {
        if (enabled) {
            s_core.flags |= CHARITY_ENABLED_FLAG;
        } else {
            s_core.flags &= ~CHARITY_ENABLED_FLAG;
        }
        emit CharityEnabled(enabled);
    }

    function setCharityVault(address _charityVault) external onlyOwner {
        if (_charityVault == address(0)) revert MemerFeatures__InvalidCharityVault();
        s_core.charityVault = IMemerCharityVault(_charityVault);
        emit CharityVaultSet(_charityVault);
    }

    function setCharityFee(uint256 _newFee) external onlyOwner {
        if (_newFee > 1000) revert MemerFeatures__FeeExceedsLimit(); // Max 10%
        s_core.charityFeePercentage = _newFee;
        emit CharityFeeUpdated(_newFee);
    }

    // Trading Management Functions
    function enableTrading() external onlyOwner {
        s_core.flags |= TRADING_ENABLED_FLAG;
        emit TradingEnabled();
    }

    function disableTrading() external onlyOwner {
        s_core.flags &= ~TRADING_ENABLED_FLAG; // Clear the trading bit
        emit TradingDisabled();
    }

    // Whitelist Management Functions
    function updateWhitelist(address account, bool isWhitelisted) external onlyOwner {
        s_transfer.whitelist[account] = isWhitelisted;
        emit WhitelistUpdated(account, isWhitelisted);
    }

    function updateLargeTraderWhitelist(address trader, bool isWhitelisted) external onlyOwner {
        s_transfer.largeTraderWhitelist[trader] = isWhitelisted;
        emit LargeTraderWhitelistUpdated(trader, isWhitelisted);
    }

    // Recovery Functions
    function recoverERC20(address tokenAddress, uint256 tokenAmount) external onlyOwner nonReentrant {
        if (tokenAddress == address(s_core.memerCore)) {
            revert MemerFeatures__CannotRecoverOwnTokens();
        }
        if (IERC20(tokenAddress).balanceOf(address(this)) < tokenAmount) {
            revert MemerFeatures__InsufficientBalanceToRecover();
        }
        IERC20(tokenAddress).safeTransfer(owner(), tokenAmount);
        emit TokensRecovered(tokenAddress, tokenAmount);
    }

    function withdrawETH() external onlyOwner nonReentrant {
        uint256 balance = address(this).balance;
        payable(owner()).transfer(balance);
        emit EthWithdrawn(balance);
    }

    // One-time configuration of distribution wallets
    function configureDistributionWallet(bytes32 walletKey, address wallet, uint256 allocation, bool isOneTimeOnly)
        external
        onlyOwner
    {
        if (wallet == address(0)) revert MemerFeatures__InvalidAddress();
        if (allocation == 0) revert MemerFeatures__AllocationMustBePositive();

        // Use existing storage mapping directly
        s_distributionConfigs[walletKey] = DistributionConfig({
            wallet: wallet, allocation: allocation, configured: true, distributed: false, isOneTimeOnly: isOneTimeOnly
        });

        s_totalConfiguredAllocation += allocation;

        emit DistributionWalletConfigured(walletKey, wallet, allocation);
    }

    // Optional: Add a function to reset or adjust total configured allocation
    // This could be useful in edge cases or for contract management
    function resetTotalConfiguredAllocation() external onlyOwner {
        s_totalConfiguredAllocation = 0;
    }

    function initialDistributeTokens(bytes32 walletKey, uint256 amount) external onlyOwner nonReentrant {
        // Retrieve the distribution configuration
        DistributionConfig storage config = s_distributionConfigs[walletKey];

        // CHECKS: Enhanced validation
        if (!config.configured) {
            revert MemerFeatures__WalletNotConfiguredForDistribution();
        }

        // Check distribution eligibility
        if (config.distributed && config.isOneTimeOnly) {
            revert MemerFeatures__DistributionAlreadyComplete();
        }

        // Verify amount matches allocated amount
        if (amount != config.allocation) {
            revert MemerFeatures__AmountMustMatchAllocation();
        }

        // Get total supply and check distribution limits
        uint256 totalSupply = getTotalSupply();
        if (s_totalDistributed + amount > totalSupply) {
            revert MemerFeatures__WouldExceedTotalSupply();
        }

        // EFFECTS: Update state BEFORE external calls (reentrancy protection)
        s_totalDistributed += amount;
        config.distributed = true;

        // INTERACTIONS: External calls LAST
        bool success = s_core.memerCore.transferFrom(msg.sender, config.wallet, amount);
        if (!success) {
            revert MemerFeatures__DistributionTransferFailed(msg.sender, config.wallet, amount);
        }

        emit InitialTokenDistribution(config.wallet, amount, s_totalDistributed);
    }

    // Getter for total distributed
    function getTotalDistributed() external view returns (uint256) {
        return s_totalDistributed;
    }

    // Getter to check if initial distribution is complete
    function isInitialDistributionComplete() external view returns (bool) {
        return s_initialDistributionComplete;
    }

    function airdrop(address[] memory recipients, uint256[] memory amounts) external onlyOwner nonReentrant {
        if (recipients.length != amounts.length) {
            revert MemerFeatures__ArraysLengthMismatch();
        }
        if (recipients.length > 100) {
            revert MemerFeatures__TooManyRecipients();
        }

        for (uint256 i = 0; i < recipients.length; i++) {
            bool success = s_core.memerCore.transferFrom(msg.sender, recipients[i], amounts[i]);
            if (!success) revert MemerFeatures__TransferFailed();
        }
        emit Airdropped(recipients, amounts);
    }

    function airdropBulk(uint256 batchId, address[] calldata recipients, uint256[] calldata amounts)
        external
        onlyOwner
        nonReentrant
    {
        if (recipients.length != amounts.length) {
            revert MemerFeatures__ArraysLengthMismatch();
        }
        if (recipients.length > MAX_BATCH_SIZE) {
            revert MemerFeatures__BatchTooLarge();
        }

        for (uint256 i = 0; i < recipients.length; i++) {
            bool success = s_core.memerCore.transferFrom(msg.sender, recipients[i], amounts[i]);
            if (!success) revert MemerFeatures__TransferFailed();
        }
        emit BulkAirdropped(batchId, recipients, amounts);
    }

    // Transfer Limit Management Functions
    function setMaxTransferAmount(uint256 amount) external onlyOwner {
        if (amount == 0) {
            revert MemerFeatures__MaxTransferAmountMustBeGreaterThanZero();
        }
        s_transferLimits.maxTransferAmount = amount;
        emit MaxTransferAmountSet(amount);
    }

    function setMaxWalletAmount(uint256 amount) external onlyOwner {
        if (amount == 0) {
            revert MemerFeatures__MaxWalletAmountMustBeGreaterThanZero();
        }
        s_transferLimits.maxWalletAmount = amount;
        emit MaxWalletAmountSet(amount);
    }

    /**
     * @notice Gets the current maximum transfer amount based on elapsed time since launch
     * @dev Automatically calculates the current limit without requiring manual updates
     * @return The current maximum transfer amount that grows from 100K to 10M over 7 days
     */
    function getCurrentMaxTransferAmount() public view returns (uint256) {
        // If launch phase is complete, return final amount
        if (block.timestamp >= s_transferLimits.lastTransferAmountGrowthTime + LAUNCH_PHASE_DURATION) {
            return s_transferLimits.maxTransferAmountFinal; // 10M MEMER
        }

        // Calculate smooth progression based on elapsed time
        uint256 elapsedTime = block.timestamp - s_transferLimits.lastTransferAmountGrowthTime;
        uint256 amountToIncrease = s_transferLimits.maxTransferAmountFinal - s_transferLimits.maxTransferAmountInitial;
        uint256 progressAmount = (amountToIncrease * elapsedTime) / LAUNCH_PHASE_DURATION;

        return s_transferLimits.maxTransferAmountInitial + progressAmount; // 100K + smooth progression
    }

    /**
     * @notice Legacy function for manual progression - now just returns current automatic amount
     * @dev Kept for backward compatibility but no longer updates storage
     */
    function progressMaxTransferAmount() external view returns (uint256) {
        return getCurrentMaxTransferAmount();
    }

    // View Functions
    function isCharityEnabled() public view returns (bool) {
        return (s_core.flags & CHARITY_ENABLED_FLAG) != 0;
    }

    function isTradingEnabled() public view returns (bool) {
        return (s_core.flags & TRADING_ENABLED_FLAG) != 0;
    }

    function isCharitySystemActive() public view returns (bool) {
        return
            isCharityEnabled() && address(s_core.charityVault) != address(0) && !s_core.charityVault.isCharityPaused();
    }

    function calculateCharityFee(uint256 amount) public view returns (uint256) {
        if (!isCharitySystemActive()) {
            return 0;
        }
        uint256 fee = (amount * s_core.charityFeePercentage) / 10000;
        return fee;
    }

    /* Accessor Functions */
    // Core accessors
    function s_memerCore() public view returns (IERC20) {
        return s_core.memerCore;
    }

    function s_charityVault() public view returns (IMemerCharityVault) {
        return s_core.charityVault;
    }

    // Transfer accessors
    function largeTraderWhitelist(address trader) public view returns (bool) {
        return s_transfer.largeTraderWhitelist[trader];
    }

    function whitelist(address account) public view returns (bool) {
        return s_transfer.whitelist[account];
    }

    function lastTransferTime(address account) public view returns (uint256) {
        if (address(s_usdTierManager) == address(0)) return 0;
        return s_usdTierManager.getLastTransactionTime(account);
    }

    /**
     * @notice Validate if a wallet can make a transaction based on cooldown period
     * @param wallet Address to check cooldown for
     * @return true if wallet can transact, false if still in cooldown
     */
    function validateCooldown(address wallet) external view returns (bool) {
        if (address(s_usdTierManager) == address(0)) return true;
        return s_usdTierManager.validateCooldown(wallet);
    }

    /**
     * @notice Update the last transaction time for a wallet
     * @param wallet Address to update transaction time for
     */
    function updateLastTransactionTime(address wallet) external {
        if (address(s_usdTierManager) == address(0)) return;
        s_usdTierManager.updateLastTransactionTime(wallet);
    }

    /**
     * @notice Get remaining cooldown time for a wallet
     * @param wallet Address to check cooldown remaining for
     * @return Remaining cooldown time in seconds, 0 if no cooldown
     */
    function getCooldownRemaining(address wallet) external view returns (uint256) {
        if (address(s_usdTierManager) == address(0)) return 0;
        return s_usdTierManager.getCooldownRemaining(wallet);
    }

    function transferLimits() public view returns (TransferLimits memory) {
        return s_transferLimits;
    }

    // Distribution accessors
    function distributedAmounts(address account) public view returns (uint256) {
        return s_distribution.distributedAmounts[account];
    }

    function totalDistributed() public view returns (uint256) {
        return s_distribution.totalDistributed;
    }

    /* Internal Storage Access */
    function _getCore() internal view returns (CoreConfig storage) {
        return s_core;
    }

    function _getTransfer() internal view returns (TransferConfig storage) {
        return s_transfer;
    }

    function _getDistribution() internal view returns (DistributionTracking storage) {
        return s_distribution;
    }

    /* Getter Functions */
    function getTotalSupply() public view returns (uint256) {
        return s_core.memerCore.totalSupply();
    }

    function getTotalConfiguredAllocation() external view returns (uint256) {
        return s_totalConfiguredAllocation;
    }

    /**
     * @notice Retrieves the distribution configuration for a given wallet key
     * @dev This function returns the full DistributionConfig struct from storage
     * @param walletKey The unique identifier for the distribution configuration
     * @return DistributionConfig struct containing the wallet's distribution settings
     */
    function getDistributionConfig(bytes32 walletKey) external view returns (DistributionConfig memory) {
        // Retrieve and return the configuration directly from our storage mapping
        return s_distributionConfigs[walletKey];
    }

    function getMemerCoreAddress() external view returns (address) {
        return address(s_core.memerCore);
    }

    function getMaxTiers() external pure returns (uint8) {
        return 3; // Retail, Verified, Institutional
    }

    function getTransferLimits() external view returns (TransferLimits memory) {
        // Return updated limits with current automatic transfer amount
        TransferLimits memory currentLimits = s_transferLimits;
        currentLimits.maxTransferAmount = getCurrentMaxTransferAmount();
        return currentLimits;
    }

    // View function to check remaining tokens for distribution
    function getRemainingDistribution() public view returns (uint256) {
        uint256 totalSupply = s_core.memerCore.totalSupply();
        return totalSupply - s_distribution.totalDistributed;
    }

    // View function to check specific wallet's received distribution
    function getWalletDistribution(address wallet) public view returns (uint256) {
        return s_distribution.distributedAmounts[wallet];
    }

    /* USD-Based Graduation Logic (Step 4) */

    /**
     * @notice Public function to manually trigger tier evaluation
     * @dev Can be called by anyone to update a wallet's tier
     * @param wallet Address to evaluate
     */
    function evaluateWalletTierUSD(address wallet) external {
        if (address(s_usdTierManager) == address(0)) return;
        s_usdTierManager.evaluateAndUpgradeTier(wallet);
    }

    /**
     * @notice Get tier name as string
     * @param tier Tier number
     * @return Tier name
     */
    function _getTierName(uint8 tier) internal pure returns (string memory) {
        if (tier == TIER_RETAIL) return "Retail";
        if (tier == TIER_VERIFIED) return "Verified";
        if (tier == TIER_INSTITUTIONAL) return "Institutional";
        return "Unknown";
    }

    /* USD Tier Manager Management */

    /**
     * @notice Set the USD Tier Manager contract address
     * @dev Only callable by owner
     * @param _usdTierManager Address of the USD Tier Manager contract
     */
    function setUSDTierManager(address _usdTierManager) external onlyOwner {
        s_usdTierManager = IMemerUSDTierManager(_usdTierManager);
    }

    /**
     * @notice Get the current USD Tier Manager address
     * @return Address of the USD Tier Manager contract
     */
    function getUSDTierManager() external view returns (address) {
        return address(s_usdTierManager);
    }

    /* Upgrade Control */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
    receive() external payable {}
}

// Simple interface for DEX pair interaction
interface IUniswapV2Pair {
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
}
