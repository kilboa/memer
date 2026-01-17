// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";
import {SafeERC20, IERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@ozupgradeable/contracts/access/OwnableUpgradeable.sol";
import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";
import {ReentrancyGuardUpgradeable} from "@ozupgradeable/contracts/utils/ReentrancyGuardUpgradeable.sol";
import {PausableUpgradeable} from "@ozupgradeable/contracts/utils/PausableUpgradeable.sol";
import {IMemerCharityVault} from "./interfaces/IMemerCharityVault.sol";
import {IMemerFeatures} from "./interfaces/IMemerFeatures.sol";
import {IMemerCore} from "./interfaces/IMemerCore.sol";

interface IMultiSigWallet {
    function executeTransactionWithChecks(
        address to,
        uint256 value,
        bytes calldata data,
        uint8 operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver,
        bytes memory signatures
    ) external payable returns (bool success);
}

/**
 * @title MemerDonationMatcher
 * @author smnepa1
 * @notice Handles matching of user donations and forwards them to the charity vault
 * @dev Integrates with MemerCharityVault for automated donation processing
 */
contract MemerDonationMatcher is
    Initializable,
    UUPSUpgradeable,
    OwnableUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    using SafeERC20 for IERC20;

    /* Errors */
    error MemerDonationMatcher__InvalidDonationAmount();
    error MemerDonationMatcher__InvalidCharityMultiSigWallet();
    error MemerDonationMatcher__InvalidCharityVault();
    error MemerDonationMatcher__InvalidMatchingCap();
    error MemerDonationMatcher__InvalidResetPeriod();
    error MemerDonationMatcher__CharitySystemInactive();
    error MemerDonationMatcher__FeatureContractNotSet();
    error MemerDonationMatcher__CharityVaultPaused();
    error MemerDonationMatcher__TransferFailed();
    error MemerDonationMatcher__MatchingFailed();
    error MemerDonationMatcher__InvalidDonorAddress();
    error MemerDonationMatcher__DonorNotWhitelisted();
    error MemerDonationMatcher__InsufficientMatchingFunds();
    error MemerDonationMatcher__InsufficientAllowance();

    /* State Variables */
    IMemerCore private s_memerToken;
    IMemerFeatures private s_memerFeatures;
    IMemerCharityVault private s_charityVault;
    address private s_charityMultiSig;

    // Donation tracking
    mapping(address => bool) public s_whitelistedDonors;
    mapping(address => uint256) private s_userDonations;
    uint256 private s_totalDonationsForwarded;
    uint256 private s_pendingDonations;

    /* Type declarations */
    struct MatchingConfig {
        uint256 matchingCap;
        uint256 totalMatched;
        uint256 resetPeriod;
        uint256 lastResetTime;
        uint256 matchPercentage;
        bool autoForwardToVault;
    }

    MatchingConfig private s_matchingConfig;

    // Storage gap for upgrade safety
    uint256[50] private __gap; // storage gap for upgradeable contracts

    /* Events */
    event DonationReceived(address indexed donor, uint256 donationAmount, uint256 matchedAmount, uint256 timestamp);
    event DonationForwarded(uint256 amount, uint256 matchedAmount, uint256 timestamp);
    event MatchingConfigUpdated(uint256 newCap, uint256 newResetPeriod, address newTreasuryWallet, bool autoForward);
    event MatchingCapReset(uint256 newTotalMatched, uint256 timestamp);
    event DonationProcessed(
        address indexed donor, uint256 originalAmount, uint256 matchedAmount, uint256 totalForwarded, uint256 timestamp
    );
    event DonationMatched(address indexed donor, uint256 donationAmount, uint256 matchedAmount);
    event MatchingFundsTransferred(address indexed charityVault, uint256 amount);

    /*
     * @dev Initialize donation matcher with required parameters
     * @param _memerToken Address of the MEMER token contract
     * @param _memerFeatures Address of the MemerFeatures contract
     * @param _charityVault Address of the MemerCharityVault contract
     * @param _charityMultisig Address holding matching funds
     * @param _initialMatchingCap Initial cap for matched donations
     * @param _resetPeriod Period after which matching cap resets
     * @param initialOwner Address of the contract owner
     */
    function initialize(
        address _memerToken,
        address _memerFeatures,
        address _charityVault,
        address _charityMultiSig,
        uint256 _initialMatchingCap,
        uint256 _resetPeriod
    ) external initializer {
        // Initialize parent contracts
        __Ownable_init(msg.sender);
        __ReentrancyGuard_init();
        __Pausable_init();

        // TODO: Re-enable charity system check after charity activation via governance
        // Check charity system status
        // if (!IMemerFeatures(_memerFeatures).isCharitySystemActive()) {
        //     revert MemerDonationMatcher__CharitySystemInactive();
        // }

        // Validate addresses
        if (_charityMultiSig == address(0)) revert MemerDonationMatcher__InvalidCharityMultiSigWallet();

        // Initialize state variables
        s_memerToken = IMemerCore(_memerToken);
        s_memerFeatures = IMemerFeatures(_memerFeatures);
        s_charityVault = IMemerCharityVault(_charityVault);
        s_charityMultiSig = _charityMultiSig;

        s_matchingConfig = MatchingConfig({
            matchingCap: _initialMatchingCap,
            totalMatched: 0,
            resetPeriod: _resetPeriod,
            lastResetTime: block.timestamp,
            matchPercentage: 100,
            autoForwardToVault: true
        });
    }

    /* External Functions */
    /**
     * @notice Allows users to make donations that will be matched
     * @param amount Amount of MEMER tokens to donate
     */
    function donate(uint256 amount) external nonReentrant whenNotPaused {
        // Checks
        // Validate input and check charity system status
        if (amount == 0) revert MemerDonationMatcher__InvalidDonationAmount();
        if (s_charityVault.isCharityPaused()) revert MemerDonationMatcher__CharityVaultPaused();
        if (!s_memerFeatures.isCharitySystemActive()) revert MemerDonationMatcher__CharitySystemInactive();

        // Effects
        // Process the donation
        uint256 matchAmount = _processIncomingDonation(msg.sender, amount);

        // Ineteractions
        // Forward to vault if auto-forwarding is enabled
        if (s_matchingConfig.autoForwardToVault) {
            _forwardToCharityVault(amount, matchAmount);
        } else {
            s_pendingDonations += (amount + matchAmount);
        }

        emit DonationProcessed(msg.sender, amount, matchAmount, amount + matchAmount, block.timestamp);
    }

    /**
     * @notice Manually forwards pending donations to the charity vault
     * @dev Can be called by anyone, but only processes if there are pending donations
     */
    function forwardPendingDonations() external nonReentrant whenNotPaused {
        if (s_pendingDonations == 0) return;

        uint256 amountToForward = s_pendingDonations;
        s_pendingDonations = 0;

        _forwardToCharityVault(amountToForward, 0);
    }

    /**
     * @notice Updates the matching configuration parameters
     * @param newCap New matching cap amount
     * @param newResetPeriod New reset period duration
     * @param newCharityMultiSig New charityMultiSig wallet address
     * @param autoForward Whether to automatically forward donations to vault
     */
    function updateMatchingConfig(uint256 newCap, uint256 newResetPeriod, address newCharityMultiSig, bool autoForward)
        external
        onlyOwner
    {
        if (newCap == 0) revert MemerDonationMatcher__InvalidMatchingCap();
        if (newResetPeriod == 0) revert MemerDonationMatcher__InvalidResetPeriod();
        if (newCharityMultiSig == address(0)) revert MemerDonationMatcher__InvalidCharityMultiSigWallet();

        s_matchingConfig.matchingCap = newCap;
        s_matchingConfig.resetPeriod = newResetPeriod;
        s_matchingConfig.autoForwardToVault = autoForward;
        s_charityMultiSig = newCharityMultiSig;

        emit MatchingConfigUpdated(newCap, newResetPeriod, newCharityMultiSig, autoForward);
    }

    /* Public Functions */
    /**
     * @notice Resets matching cap if reset period has elapsed
     */
    function resetMatchingCapIfNeeded() public {
        if (block.timestamp >= s_matchingConfig.lastResetTime + s_matchingConfig.resetPeriod) {
            s_matchingConfig.totalMatched = 0;
            s_matchingConfig.lastResetTime = block.timestamp;
            emit MatchingCapReset(0, block.timestamp);
        }
    }

    /**
     * @notice Emergency pause functionality
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @notice Unpause functionality
     */
    function unpause() external onlyOwner {
        _unpause();
    }

    /* Internal Functions */
    /**
     * @dev Processes an incoming donation and calculates matching amount
     * @param donor Address of the donor
     * @param amount Amount being donated
     * @return matchAmount Amount that will be matched
     */
    function _processIncomingDonation(address donor, uint256 amount) internal returns (uint256) {
        // Validate inputs
        if (donor == address(0)) revert MemerDonationMatcher__InvalidDonorAddress();
        if (amount == 0) revert MemerDonationMatcher__InvalidDonationAmount();

        // Calculate matching amount
        uint256 matchAmount = _calculateMatch(amount);

        // Update state variables
        s_userDonations[donor] += amount;
        if (matchAmount > 0) {
            s_matchingConfig.totalMatched += matchAmount;
        }

        // Transfer donor funds
        bool donationSuccess = s_memerToken.transferFrom(donor, address(this), amount);
        if (!donationSuccess) revert MemerDonationMatcher__TransferFailed();

        // Request matching funds from charityMultiSig with validation
        if (matchAmount > 0) {
            // SECURITY FIX: Validate balance and allowance before transferFrom
            uint256 charityBalance = s_memerToken.balanceOf(s_charityMultiSig);
            if (charityBalance < matchAmount) {
                revert MemerDonationMatcher__InsufficientMatchingFunds();
            }

            uint256 allowance = s_memerToken.allowance(s_charityMultiSig, address(this));
            if (allowance < matchAmount) {
                revert MemerDonationMatcher__InsufficientAllowance();
            }

            // SECURITY NOTE: This transferFrom uses s_charityMultiSig as 'from' parameter
            // This is LEGITIMATE and SECURE because:
            // 1. s_charityMultiSig is controlled by contract owner (not arbitrary)
            // 2. Balance and allowance are validated above
            // 3. This is the intended design for donation matching
            // slither-disable-next-line arbitrary-send-erc20
            bool success = s_memerToken.transferFrom(s_charityMultiSig, address(this), matchAmount);
            if (!success) {
                // Re-check balance to provide more specific error
                uint256 currentBalance = s_memerToken.balanceOf(s_charityMultiSig);
                if (currentBalance < matchAmount) {
                    revert MemerDonationMatcher__InsufficientMatchingFunds();
                }
                revert MemerDonationMatcher__MatchingFailed();
            }

            // Emit event for tracking
            emit MatchingFundsTransferred(address(s_charityVault), matchAmount);
        }

        // Emit event for donation matching
        emit DonationMatched(donor, amount, matchAmount);

        return matchAmount;
    }

    /**
     * @dev Forwards donations to the charity vault
     * @param originalAmount Original donation amount
     * @param matchedAmount Matched amount
     */
    function _forwardToCharityVault(uint256 originalAmount, uint256 matchedAmount) internal {
        uint256 totalAmount = originalAmount + matchedAmount;

        // Update tracking
        s_totalDonationsForwarded += totalAmount;

        // Approve vault to spend tokens
        bool success = s_memerToken.approve(address(s_charityVault), totalAmount);
        if (!success) revert MemerDonationMatcher__TransferFailed();

        // Forward to vault
        s_charityVault.donateAccumulatedFunds();

        emit DonationForwarded(originalAmount, matchedAmount, block.timestamp);
    }

    /**
     * @dev Calculates matching amount for a donation
     * @param amount Donation amount
     * @return Match amount
     */
    function _calculateMatch(uint256 amount) internal view returns (uint256) {
        uint256 matchAmount = (amount * s_matchingConfig.matchPercentage) / 100;
        return matchAmount > s_matchingConfig.matchingCap ? s_matchingConfig.matchingCap : matchAmount;
    }

    /**
     * @dev Authorization function for UUPS upgrades
     * @param newImplementation Address of the new implementation contract
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    /* View Functions */
    /**
     * @notice Gets total donations by a user
     * @param user User address
     * @return Total donation amount
     */
    function getUserDonations(address user) external view returns (uint256) {
        return s_userDonations[user];
    }

    /**
     * @notice Gets current matching configuration
     * @return Current MatchingConfig struct
     */
    function getMatchingConfig() external view returns (MatchingConfig memory) {
        return s_matchingConfig;
    }

    /**
     * @notice Gets current treasury wallet address
     * @return Treasury wallet address
     */
    function getCharityMultiSigWallet() external view returns (address) {
        return s_charityMultiSig;
    }

    /**
     * @notice Gets total amount of donations forwarded to charity vault
     * @return Total amount forwarded
     */
    function getTotalDonationsForwarded() external view returns (uint256) {
        return s_totalDonationsForwarded;
    }

    /**
     * @notice Gets amount of pending donations not yet forwarded
     * @return Pending donation amount
     */
    function getPendingDonations() external view returns (uint256) {
        return s_pendingDonations;
    }
}
