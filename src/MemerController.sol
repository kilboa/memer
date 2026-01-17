// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

// import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@ozupgradeable/contracts/access/OwnableUpgradeable.sol";
import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {IMemerCore} from "./interfaces/IMemerCore.sol";
import {IMemerFeatures} from "./interfaces/IMemerFeatures.sol";
import {IMemerUSDTierManager} from "./interfaces/IMemerUSDTierManager.sol";

contract MemerController is Initializable, UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuard {
    /* Error Codes */
    error MemerController__ExceedsMaxWalletAmount(
        uint256 currentBalance, uint256 attemptedAmount, uint256 maxWalletLimit, string help
    );
    error MemerController__InvalidFeatureContract();
    error MemerController__InvalidCoreContract();
    error MemerController__TradingNotEnabled();
    error MemerController__TransferAmountExceedsLimit(uint256 attemptedAmount, uint256 limit, string help);
    // error MemerController__TransferCooldownNotElapsed(); // Handled by TierManager
    error MemerController__Unauthorized(address caller);
    // error MemerController__DailyLimitExceeded(); // Handled by TierManager
    // error MemerController__TierLimitExceeded(); // Handled by TierManager
    error MemerController__InvalidAddress(address provided);
    error MemerController__InvalidTransferAmount(uint256 amount);
    error MemerController__CharityFeeExceedsAmount(uint256 charityFee, uint256 amount);
    error MemerController__UnauthorizedInitialization();

    /* State Variables */
    IMemerCore s_memerCore;
    IMemerFeatures s_memerFeatures;
    IMemerUSDTierManager s_usdTierManager;
    address private immutable i_deployer;
    // mapping(address => bool) private s_dexPairs;
    mapping(address => bool) private s_knownDexAddresses;
    mapping(address => bool) private s_memerWorldContracts;
    // Storage gap for upgrade safety
    uint256[49] private __gap; // storage gap for upgradeable contracts (reduced by 1 for new state variable)

    /* Enums */
    enum TransactionType {
        EXCHANGE_BUY_MEMER,
        EXCHANGE_SELL_MEMER,
        SEND_TO_MEMER_WORLD,
        RECEIVE_FROM_MEMER_WORLD,
        SEND_PVT_TRANS_MEMER,
        RECEIVE_PVT_TRANS_MEMER
    }

    /* Events */
    event CoreContractUpdated(address indexed newCore);
    event FeaturesContractUpdated(address indexed newFeatures);
    event USDTierManagerUpdated(address indexed newUSDTierManager);
    // Events for tracking address management
    event DexAddressAdded(address indexed dexAddress);
    event DexAddressRemoved(address indexed dexAddress);
    event MemerWorldContractAdded(address indexed _contract);
    event MemerWorldContractRemoved(address indexed _contract);
    event EthReceived(address indexed sender, uint256 amount);

    // TradeExecuted event for successful DEX trades
    event TradeExecuted(
        address indexed trader,
        TransactionType tradeType,
        address indexed pool,
        uint256 memerAmount,
        uint256 usdValue,
        uint256 charityFee,
        uint256 timestamp
    );

    constructor() {
        _disableInitializers();
    }

    function initialize(address _memerCore, address _memerFeatures, address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();

        if (_memerCore == address(0)) revert MemerController__InvalidCoreContract();
        if (_memerFeatures == address(0)) revert MemerController__InvalidFeatureContract();

        s_memerCore = IMemerCore(_memerCore);
        s_memerFeatures = IMemerFeatures(_memerFeatures);
    }

    /**
     * @dev Receive function to allow the contract to receive ETH
     * This is necessary for funding the contract during deployment
     * and for any operations that might require ETH
     */
    receive() external payable {
        emit EthReceived(msg.sender, msg.value);
    }

    /**
     * @dev Fallback function to allow the contract to receive ETH
     * This is a backup in case the receive function is not triggered
     */
    fallback() external payable {
        emit EthReceived(msg.sender, msg.value);
    }

    function validateTransfer(address from, address to, uint256 amount) external nonReentrant returns (uint256) {
        // Authorization check
        if (msg.sender != address(s_memerCore)) {
            revert MemerController__Unauthorized(msg.sender);
        }

        // Validate inputs
        _validateInputs(from, to, amount);

        // Check exemptions FIRST (whitelist + Memer World contracts)
        bool fromWhitelisted = s_memerFeatures.whitelist(from);
        bool toWhitelisted = s_memerFeatures.whitelist(to);
        bool isMemerWorldTransaction = isMemerWorldContract(from) && isMemerWorldContract(to);

        uint256 charityFee = 0;

        // NEW: Only skip ALL validation for special cases (both sides whitelisted OR Memer World)
        bool skipAllValidation = (fromWhitelisted && toWhitelisted) || isMemerWorldTransaction;

        if (!skipAllValidation) {
            // Check if trading is enabled (for non-exempt transactions)
            if (!s_memerFeatures.isTradingEnabled()) {
                revert MemerController__TradingNotEnabled();
            }

            // Determine transaction type for charity fee application
            (, TransactionType fromTxType,,) = _determinePositionChange(from, to, amount);

            // NEW: Granular validation approach - validate each side independently
            _validateTransferCapacityGranular(from, to, amount, fromWhitelisted, toWhitelisted);

            // Calculate and validate charity fee - only apply to sell transactions
            charityFee = _calculateAndValidateCharityFee(amount, fromTxType);

            // EMIT TradeExecuted event for successful DEX trades
            if (fromTxType == TransactionType.EXCHANGE_BUY_MEMER || fromTxType == TransactionType.EXCHANGE_SELL_MEMER) {
                // Determine trader (the user, not DEX)
                address trader = (fromTxType == TransactionType.EXCHANGE_SELL_MEMER) ? from : to;

                // Determine the pool (the DEX contract address)
                address pool = isKnownDexAddress(from) ? from : to;

                // Get USD value for the trade
                uint256 usdValue =
                    address(s_usdTierManager) != address(0) ? s_usdTierManager.convertMEMERToUSD(amount) : 0;

                emit TradeExecuted(trader, fromTxType, pool, amount, usdValue, charityFee, block.timestamp);
            }
        }

        // Post-validation burst monitoring (happens for ALL successful transactions)
        _monitorBurstActivity(from, to, amount);

        return charityFee;
    }

    // Additional Helper Functions
    function _validateInputs(address from, address to, uint256 amount) private pure {
        // Validate addresses are not zero
        if (from == address(0)) {
            revert MemerController__InvalidAddress(from);
        }
        if (to == address(0)) {
            revert MemerController__InvalidAddress(to);
        }

        // Validate transfer amount
        if (amount == 0) {
            revert MemerController__InvalidTransferAmount(amount);
        }
    }

    function _validateTransferCapacityGranular(
        address from,
        address to,
        uint256 amount,
        bool fromWhitelisted,
        bool toWhitelisted
    ) private {
        // 1. Always check global limits (affects both sides)
        _checkGlobalLimits(amount);

        // 2. Always check balance limits (affects both sides)
        _checkBalanceLimits(from, to, amount);

        // 3. Validate sender independently
        if (!fromWhitelisted && !isMemerWorldContract(from)) {
            _validateSenderLimits(from, amount);
        }

        // 4. Validate recipient independently
        if (!toWhitelisted && !isMemerWorldContract(to)) {
            _validateRecipientLimits(to, amount);
        }
    }

    // Updated _determinePositionChange method
    function _determinePositionChange(address from, address to, uint256 amount)
        internal
        view
        returns (
            int256 fromPositionChange,
            TransactionType fromTxType,
            int256 toPositionChange,
            TransactionType toTxType
        )
    {
        // Predefined special addresses
        bool isDexAddress = isKnownDexAddress(from) || isKnownDexAddress(to);
        bool memerWorldContractStatus = isMemerWorldContract(to) || isMemerWorldContract(from);

        // Predefined special addresses checks
        if (isDexAddress) {
            if (isKnownDexAddress(to)) {
                // Selling to DEX
                fromPositionChange = -int256(amount);
                fromTxType = TransactionType.EXCHANGE_SELL_MEMER;
                toPositionChange = int256(amount);
                toTxType = TransactionType.EXCHANGE_BUY_MEMER;
            } else {
                // Buying from DEX
                fromPositionChange = int256(amount);
                fromTxType = TransactionType.EXCHANGE_BUY_MEMER;
                toPositionChange = -int256(amount);
                toTxType = TransactionType.EXCHANGE_SELL_MEMER;
            }
        } else if (memerWorldContractStatus) {
            if (isMemerWorldContract(to)) {
                // Sending to Memer World
                fromPositionChange = -int256(amount);
                fromTxType = TransactionType.SEND_TO_MEMER_WORLD;
                toPositionChange = int256(amount);
                toTxType = TransactionType.RECEIVE_FROM_MEMER_WORLD;
            } else {
                // Receiving from Memer World
                fromPositionChange = int256(amount);
                fromTxType = TransactionType.RECEIVE_FROM_MEMER_WORLD;
                toPositionChange = -int256(amount);
                toTxType = TransactionType.SEND_TO_MEMER_WORLD;
            }
        } else {
            // Catchall for all other transfers (private transfers)
            // Includes transfers between whitelisted addresses that aren't DEX or Memer World
            fromPositionChange = -int256(amount);
            fromTxType = TransactionType.SEND_PVT_TRANS_MEMER;
            toPositionChange = int256(amount);
            toTxType = TransactionType.RECEIVE_PVT_TRANS_MEMER;
        }
    }

    function _checkGlobalLimits(uint256 amount) private view {
        IMemerFeatures.TransferLimits memory limits = s_memerFeatures.transferLimits();
        if (amount > limits.maxTransferAmount) {
            revert MemerController__TransferAmountExceedsLimit(
                amount, limits.maxTransferAmount, "Global transfer percent limit exceeded. Visit app.memer.world"
            );
        }
    }

    function _checkBalanceLimits(
        address,
        /*from*/
        address to,
        uint256 amount
    )
        private
        view
    {
        // Skip wallet limit check for whitelisted recipients and Memer World contracts
        if (s_memerFeatures.whitelist(to) || isMemerWorldContract(to)) {
            return;
        }

        uint256 maxWalletAmount = s_memerFeatures.transferLimits().maxWalletAmount;

        // Only check recipient won't exceed max wallet amount
        uint256 currentBalance = s_memerCore.balanceOf(to);
        uint256 recipientNewBalance = currentBalance + amount;
        if (recipientNewBalance > maxWalletAmount) {
            revert MemerController__ExceedsMaxWalletAmount(
                currentBalance, amount, maxWalletAmount, "Max wallet MEMER limit exceeded. Visit app.memer.world"
            );
        }

        // ERC20 will handle insufficient balance automatically - no need to duplicate that logic
    }

    function _validateSenderLimits(address from, uint256 amount) private {
        // Skip validation if USD Tier Manager is not set
        if (address(s_usdTierManager) == address(0)) {
            return;
        }

        // Convert MEMER amount to USD for validation
        uint256 amountUSD = s_usdTierManager.convertMEMERToUSD(amount);
        int256 positionChange = -int256(amountUSD); // Selling/sending

        // Delegate ALL validation to USD Tier Manager
        s_usdTierManager.validateAndUpdateTransferLimits(from, amountUSD, positionChange);
    }

    function _validateRecipientLimits(address to, uint256 amount) private {
        // Skip validation if USD Tier Manager is not set
        if (address(s_usdTierManager) == address(0)) {
            return;
        }

        // Convert MEMER amount to USD for validation
        uint256 amountUSD = s_usdTierManager.convertMEMERToUSD(amount);
        int256 positionChange = int256(amountUSD); // Buying/receiving

        // Delegate ALL validation to USD Tier Manager
        s_usdTierManager.validateAndUpdateTransferLimits(to, amountUSD, positionChange);
    }

    /*
    function _isKnownDexPair(address account) internal view returns (bool) {
        // We should maintain a list of known DEX pair addresses
        // This could be managed through admin functions
        return s_dexPairs[account];
    }
    */

    function _calculateAndValidateCharityFee(uint256 amount, TransactionType txType) private view returns (uint256) {
        // Only apply charity fee for sell transactions
        if (txType != TransactionType.EXCHANGE_SELL_MEMER) {
            return 0;
        }

        uint256 charityFee = s_memerFeatures.calculateCharityFee(amount);

        // Additional fee validation
        if (charityFee > amount) {
            revert MemerController__CharityFeeExceedsAmount(charityFee, amount);
        }

        return charityFee;
    }

    /**
     * @dev Monitor burst activity for user wallets after successful validation
     * Only monitors actual user wallets, not DEX or ecosystem contracts
     */
    function _monitorBurstActivity(address from, address to, uint256 amount) private {
        // Skip monitoring if USD Tier Manager is not set
        if (address(s_usdTierManager) == address(0)) {
            return;
        }

        uint256 amountUSD = s_usdTierManager.convertMEMERToUSD(amount);

        // Monitor 'from' address if it's a user wallet (not infrastructure)
        if (_isUserWallet(from)) {
            s_usdTierManager.updateBurstTracking(from, amountUSD);
        }

        // Monitor 'to' address if it's a user wallet (not infrastructure)
        if (_isUserWallet(to)) {
            s_usdTierManager.updateBurstTracking(to, amountUSD);
        }
    }

    /**
     * @dev Determine if an address is a user wallet that should be monitored
     * Returns false for DEX addresses, MEMER ecosystem contracts, and other infrastructure
     */
    function _isUserWallet(address wallet) private view returns (bool) {
        // Don't monitor DEX addresses - they're supposed to have high transaction volume
        if (isKnownDexAddress(wallet)) {
            return false;
        }

        // Don't monitor MEMER World contracts - they're our ecosystem contracts
        if (isMemerWorldContract(wallet)) {
            return false;
        }

        // Don't monitor the core contracts themselves
        if (wallet == address(s_memerCore) || wallet == address(s_memerFeatures)) {
            return false;
        }

        // Don't monitor this controller contract
        if (wallet == address(this)) {
            return false;
        }

        // All other addresses are considered user wallets and should be monitored
        return true;
    }

    // DEX Address Management
    function addKnownDexAddress(address _dexAddress) external onlyOwner {
        s_knownDexAddresses[_dexAddress] = true;
        emit DexAddressAdded(_dexAddress);
    }

    function removeKnownDexAddress(address _dexAddress) external onlyOwner {
        s_knownDexAddresses[_dexAddress] = false;
        emit DexAddressRemoved(_dexAddress);
    }

    function isKnownDexAddress(address _address) public view returns (bool) {
        return s_knownDexAddresses[_address];
    }

    // Memer World Contract Management
    function addMemerWorldContract(address _contract) external onlyOwner {
        s_memerWorldContracts[_contract] = true;
        emit MemerWorldContractAdded(_contract);
    }

    function removeMemerWorldContract(address _contract) external onlyOwner {
        s_memerWorldContracts[_contract] = false;
        emit MemerWorldContractRemoved(_contract);
    }

    function isMemerWorldContract(address _contract) public view returns (bool) {
        return s_memerWorldContracts[_contract];
    }

    // Governance functions
    function updateCoreContract(address _newCore) external onlyOwner {
        if (_newCore == address(0)) revert MemerController__InvalidCoreContract();
        s_memerCore = IMemerCore(_newCore);
        emit CoreContractUpdated(_newCore);
    }

    function updateFeaturesContract(address _newFeatures) external onlyOwner {
        if (_newFeatures == address(0)) revert MemerController__InvalidFeatureContract();
        s_memerFeatures = IMemerFeatures(_newFeatures);
        emit FeaturesContractUpdated(_newFeatures);
    }

    function setUSDTierManager(address _usdTierManager) external onlyOwner {
        if (_usdTierManager == address(0)) revert MemerController__InvalidAddress(_usdTierManager);
        s_usdTierManager = IMemerUSDTierManager(_usdTierManager);
        emit USDTierManagerUpdated(_usdTierManager);
    }

    // Required for UUPS
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    // View functions
    function getMemerCore() external view returns (address) {
        return address(s_memerCore);
    }

    function getMemerFeatures() external view returns (address) {
        return address(s_memerFeatures);
    }

    function getUSDTierManager() external view returns (address) {
        return address(s_usdTierManager);
    }
}
