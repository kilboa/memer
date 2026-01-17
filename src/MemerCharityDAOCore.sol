// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20VotesUpgradeable} from "@ozupgradeable/contracts/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {OwnableUpgradeable} from "@ozupgradeable/contracts/access/OwnableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@ozupgradeable/contracts/utils/ReentrancyGuardUpgradeable.sol";
import {PausableUpgradeable} from "@ozupgradeable/contracts/utils/PausableUpgradeable.sol";
import {UUPSUpgradeable} from "@ozupgradeable/contracts/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@ozupgradeable/contracts/proxy/utils/Initializable.sol";
import {AccessControlUpgradeable} from "@ozupgradeable/contracts/access/AccessControlUpgradeable.sol";

import {IMemerCharityDAO} from "./interfaces/IMemerCharityDAO.sol";
import {IMemerCharityDAOCore} from "./interfaces/IMemerCharityDAOCore.sol";
import {IHumanVerifier} from "./interfaces/IHumanVerifier.sol";
import {ICharityRegistry} from "./interfaces/ICharityRegistry.sol";
import {VotingPowerLibrary} from "./libraries/VotingPowerLibrary.sol";
import {IMultiSigTimelockController} from "./interfaces/IMultiSigTimelockController.sol";

/**
 * @title MemerCharityDAOCore
 * @notice Core Charity Operations for Memer DAO (Upgradeable Version)
 * @dev Handles charity management, token locking, and core operations without heavy governance
 */
contract MemerCharityDAOCore is
    Initializable,
    OwnableUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable,
    AccessControlUpgradeable,
    UUPSUpgradeable,
    IMemerCharityDAOCore
{
    /* === Error Codes === */
    error MemerCharityDAOCore__InsufficientTokensToLock();
    error MemerCharityDAOCore__TokensStillLocked();
    error MemerCharityDAOCore__InvalidCharityAddress();
    error MemerCharityDAOCore__DonationAmountTooLow();
    error MemerCharityDAOCore__CharityNotApproved();
    error MemerCharityDAOCore__IpfsHashAlreadyUsed();
    error MemerCharityDAOCore__LockupPeriodNotElapsed();
    error MemerCharityDAOCore__HumanVerificationRequired();
    error MemerCharityDAOCore__TransferFailed();
    error MemerCharityDAOCore__InvalidTimelockController();
    error MemerCharityDAOCore__OnlyTimelock();
    error MemerCharityDAOCore__InvalidRegistry();
    error MemerCharityDAOCore__InvalidVotingConfig();
    error MemerCharityDAOCore__OnlyGovernance();
    error MemerCharityDAOCore__InvalidGovernanceContract();
    error MemerCharityDAOCore__InvalidExtendedContract();

    /* === Constants === */
    uint256 private constant MIN_PROPOSAL_AMOUNT = 1000 * 1e18;
    bytes32 public constant CHARITY_MANAGER_ROLE = keccak256("CHARITY_MANAGER_ROLE");
    bytes32 public constant GOVERNANCE_ADMIN_ROLE = keccak256("GOVERNANCE_ADMIN_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    /* === State Variables === */
    // Core Token and Governance Configurations
    IERC20 private s_memerToken;

    // Voting Power Configuration
    VotingPowerLibrary.VotingConfig private s_votingConfig;

    // External Contract References
    IMultiSigTimelockController private s_timelock;
    ICharityRegistry private s_charityRegistry;
    IHumanVerifier private s_humanVerifier;
    address public governanceContract;
    address public extendedContract;

    // Wallet-based tracking
    mapping(address => VotingPowerLibrary.WalletHolding) private s_walletHoldings;
    mapping(bytes32 => bool) private s_usedIpfsHashes;
    mapping(address => IMemerCharityDAO.DonationRecord[]) private s_charityDonations;

    // User tracking for voting power distribution
    address[] private s_users;
    mapping(address => bool) private s_isUser;

    /* === Events === */
    event VotingConfigUpdated(
        uint256 balanceWeight,
        uint256 humanWeight,
        uint256 maxHoldingBonus,
        uint256 projectLaunchTime,
        uint256 flashLoanGuardPeriod
    );
    event TimelockControllerUpdated(address indexed oldTimelock, address indexed newTimelock);
    event CharityRegistryUpdated(address indexed oldRegistry, address indexed newRegistry);
    event GovernanceContractUpdated(address indexed oldGovernance, address indexed newGovernance);
    event ExtendedContractUpdated(address indexed oldExtended, address indexed newExtended);
    event WalletHoldingRegistered(
        address indexed user, uint256 firstAcquisitionTime, uint256 totalAcquired, uint256 totalSold
    );

    /* === Modifiers === */
    /**
     * @dev Modifier to restrict voting to verified humans
     */
    modifier onlyVerifiedHuman() {
        if (!s_humanVerifier.isHumanVerified(msg.sender)) {
            revert MemerCharityDAOCore__HumanVerificationRequired();
        }
        _;
    }

    /**
     * @dev Modifier to restrict certain functions to the timelock controller
     */
    modifier onlyTimelock() {
        if (msg.sender != address(s_timelock)) {
            revert MemerCharityDAOCore__OnlyTimelock();
        }
        _;
    }

    /**
     * @dev Modifier to restrict certain functions to the governance contract
     */
    modifier onlyGovernance() {
        if (msg.sender != governanceContract) {
            revert MemerCharityDAOCore__OnlyGovernance();
        }
        _;
    }

    /* === Initializer === */
    /**
     * @dev Initializes the contract with required parameters
     * @param tokenAddress Address of the ERC20Votes token
     * @param minimumBalance Minimum balance required for voting
     * @param initialOwner Address of the initial owner
     * @param humanVerifierAddress Address of the human verification service
     * @param timelockController Address of the timelock controller
     * @param charityRegistry Address of the charity registry
     */
    function initialize(
        ERC20VotesUpgradeable tokenAddress,
        uint256 minimumBalance,
        address initialOwner,
        address humanVerifierAddress,
        address timelockController,
        address charityRegistry
    ) public initializer {
        _initializeParents(initialOwner);
        _validateInputs(address(tokenAddress), humanVerifierAddress, timelockController, charityRegistry);
        _setStateVariables(tokenAddress, minimumBalance, humanVerifierAddress, timelockController, charityRegistry);
        _setupRoles(initialOwner, timelockController);
        _initializeVotingConfig(minimumBalance);
    }

    function _initializeParents(address initialOwner) private {
        __Ownable_init(initialOwner);
        __ReentrancyGuard_init();
        __Pausable_init();
        __AccessControl_init();
        __UUPSUpgradeable_init();
    }

    function _validateInputs(
        address tokenAddress,
        address humanVerifierAddress,
        address timelockController,
        address charityRegistry
    ) private pure {
        if (tokenAddress == address(0)) revert MemerCharityDAOCore__InvalidCharityAddress();
        if (humanVerifierAddress == address(0)) revert MemerCharityDAOCore__InvalidCharityAddress();
        if (timelockController == address(0)) revert MemerCharityDAOCore__InvalidTimelockController();
        if (charityRegistry == address(0)) revert MemerCharityDAOCore__InvalidRegistry();
    }

    function _setStateVariables(
        ERC20VotesUpgradeable tokenAddress,
        uint256, /* minimumBalance */
        address humanVerifierAddress,
        address timelockController,
        address charityRegistry
    ) private {
        s_memerToken = IERC20(address(tokenAddress));
        s_humanVerifier = IHumanVerifier(humanVerifierAddress);
        s_timelock = IMultiSigTimelockController(timelockController);
        s_charityRegistry = ICharityRegistry(charityRegistry);
    }

    function _setupRoles(address initialOwner, address timelockController) private {
        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _grantRole(CHARITY_MANAGER_ROLE, initialOwner);
        _grantRole(GOVERNANCE_ADMIN_ROLE, initialOwner);
        _grantRole(EMERGENCY_ROLE, initialOwner);
        _grantRole(CHARITY_MANAGER_ROLE, timelockController);
        _grantRole(GOVERNANCE_ADMIN_ROLE, timelockController);
    }

    function _initializeVotingConfig(uint256 minimumBalance) private {
        s_votingConfig = VotingPowerLibrary.VotingConfig({
            balanceWeight: 50000,
            humanWeight: 500,
            maxHoldingBonus: 20,
            projectLaunchTime: block.timestamp,
            flashLoanGuardPeriod: 1 days,
            minimumBalance: minimumBalance
        });
    }

    /* === Wallet-Based Voting Power === */
    /**
     * @notice Registers wallet holding information for voting power calculation
     * @param firstAcquisitionTime When wallet first acquired MEMER tokens
     * @param totalAcquired Total MEMER ever acquired (for LIFO accounting)
     * @param totalSold Total MEMER ever sold (for LIFO accounting)
     */
    function registerWalletHolding(uint256 firstAcquisitionTime, uint256 totalAcquired, uint256 totalSold)
        external
        override
        nonReentrant
        whenNotPaused
    {
        // Update wallet holding information
        s_walletHoldings[msg.sender] = VotingPowerLibrary.WalletHolding({
            currentBalance: s_memerToken.balanceOf(msg.sender),
            firstAcquisitionTime: firstAcquisitionTime,
            totalAcquired: totalAcquired,
            totalSold: totalSold
        });

        // Add user to tracking if not already tracked
        if (!s_isUser[msg.sender]) {
            s_users.push(msg.sender);
            s_isUser[msg.sender] = true;
        }

        emit WalletHoldingRegistered(msg.sender, firstAcquisitionTime, totalAcquired, totalSold);
    }

    /**
     * @notice Verifies a human using the configured human verification service
     * @param user Address of the user
     * @param verificationData Provider-specific verification data
     */
    function verifyHuman(address user, bytes calldata verificationData)
        external
        override
        whenNotPaused
        onlyRole(GOVERNANCE_ADMIN_ROLE)
    {
        // Use the human verifier to verify the user
        bool success = s_humanVerifier.verifyHuman(user, verificationData);
        require(success, "Verification failed");
    }

    /* === Voting Power Calculation === */
    /**
     * @notice Calculates voting power with sophisticated multi-factor approach
     * @param account Address to calculate voting power for
     * @return Calculated voting power
     */
    function getVotingPower(address account) public view override returns (uint256) {
        // Get or create wallet holding with current balance
        VotingPowerLibrary.WalletHolding memory holding = s_walletHoldings[account];

        // SECURITY FIX: Use safe comparison for uninitialized timestamp
        // If no holding registered, create a basic one with current balance
        if (holding.firstAcquisitionTime == 0) {
            // Uninitialized timestamp - create new holding
            holding = VotingPowerLibrary.WalletHolding({
                currentBalance: s_memerToken.balanceOf(account),
                firstAcquisitionTime: block.timestamp, // Default to current time
                totalAcquired: s_memerToken.balanceOf(account),
                totalSold: 0
            });
        } else {
            // Update current balance from token contract
            holding.currentBalance = s_memerToken.balanceOf(account);
        }

        // Cache human verification to reduce stack depth
        bool isVerified = s_humanVerifier.isHumanVerified(account);
        return VotingPowerLibrary.calculateVotingPower(
            holding, s_votingConfig, s_memerToken.totalSupply(), block.timestamp, isVerified
        );
    }

    /**
     * @notice Calculates projected voting power for wallet-based system
     * @param account Address to calculate projected voting power for
     * @param projectedBalance Projected token balance
     * @param projectedTime Projected future timestamp
     * @return Projected voting power
     */
    function calculateProjectedVotingPower(address account, uint256 projectedBalance, uint256 projectedTime)
        external
        view
        override
        returns (uint256)
    {
        // Get existing holding or create default
        VotingPowerLibrary.WalletHolding memory holding = s_walletHoldings[account];
        // SECURITY FIX: Use safe comparison for uninitialized timestamp
        if (holding.firstAcquisitionTime == 0) {
            // Uninitialized timestamp - create new holding
            holding.firstAcquisitionTime = block.timestamp;
            holding.totalAcquired = projectedBalance;
            holding.totalSold = 0;
        }

        // Update with projected balance
        holding.currentBalance = projectedBalance;

        return VotingPowerLibrary.calculateProjectedVotingPower(
            holding, s_votingConfig, s_memerToken.totalSupply(), projectedTime, s_humanVerifier.isHumanVerified(account)
        );
    }

    /* === Charity Verification === */
    /**
     * @notice Approves a charity with verification details
     * @param charityAddress Address of the charity
     * @param ipfsHash Verification document hash
     */
    function approveCharity(address charityAddress, bytes32 ipfsHash)
        external
        override
        whenNotPaused
        onlyRole(CHARITY_MANAGER_ROLE)
    {
        if (charityAddress == address(0)) {
            revert MemerCharityDAOCore__InvalidCharityAddress();
        }
        if (s_usedIpfsHashes[ipfsHash]) {
            revert MemerCharityDAOCore__IpfsHashAlreadyUsed();
        }

        // Mark IPFS hash as used
        s_usedIpfsHashes[ipfsHash] = true;

        // Delegate to charity registry
        s_charityRegistry.approveCharity(charityAddress, ipfsHash, "General", 50);
    }

    /**
     * @notice Checks if a charity is approved
     * @param charityAddress Address to verify
     * @return Whether charity is approved
     */
    function isCharityApproved(address charityAddress) external view override returns (bool) {
        return s_charityRegistry.isCharityApproved(charityAddress);
    }

    /**
     * @notice Checks if an IPFS hash has been used
     * @param ipfsHash Hash to check
     * @return Boolean indicating if the hash has been used
     */
    function isIpfsHashUsed(bytes32 ipfsHash) external view override returns (bool) {
        return s_usedIpfsHashes[ipfsHash];
    }

    /**
     * @notice Marks an IPFS hash as used (called by governance)
     * @param ipfsHash Hash to mark as used
     */
    function markIpfsHashAsUsed(bytes32 ipfsHash) external override onlyGovernance {
        s_usedIpfsHashes[ipfsHash] = true;
    }

    /**
     * @notice Executes a charity donation (called by governance)
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     */
    function executeCharityDonation(address charityAddress, uint256 donationAmount)
        external
        override
        whenNotPaused
        onlyGovernance
    {
        // Validate charity
        if (!s_charityRegistry.isCharityApproved(charityAddress)) {
            revert MemerCharityDAOCore__CharityNotApproved();
        }

        // Transfer tokens to charity
        bool success = s_memerToken.transfer(charityAddress, donationAmount);
        if (!success) revert MemerCharityDAOCore__TransferFailed();

        // Record donation
        s_charityDonations[charityAddress].push(
            IMemerCharityDAO.DonationRecord({
                amount: donationAmount,
                timestamp: block.timestamp,
                proposalId: 0 // Direct donation, not from a proposal
            })
        );

        // Record donation in registry
        s_charityRegistry.recordDonation(charityAddress, donationAmount);

        emit DonationMade(charityAddress, donationAmount, 0);
    }

    /* === Admin Functions === */
    /**
     * @notice Updates the voting configuration
     * @param balanceWeight Weight given to token balance (scaled for precision)
     * @param humanWeight Weight given to verified human (fixed base power)
     * @param maxHoldingBonus Maximum bonus for long-term holding (percentage)
     * @param projectLaunchTime When the MEMER project launched (for relative time bonus)
     * @param flashLoanGuardPeriod Period to prevent flash loan attacks
     */
    function updateVotingConfig(
        uint256 balanceWeight,
        uint256 humanWeight,
        uint256 maxHoldingBonus,
        uint256 projectLaunchTime,
        uint256 flashLoanGuardPeriod
    ) external onlyRole(GOVERNANCE_ADMIN_ROLE) {
        // Validate inputs
        if (maxHoldingBonus > 100) {
            revert MemerCharityDAOCore__InvalidVotingConfig();
        }
        if (humanWeight == 0 || flashLoanGuardPeriod == 0) {
            revert MemerCharityDAOCore__InvalidVotingConfig();
        }
        if (projectLaunchTime > block.timestamp) {
            revert MemerCharityDAOCore__InvalidVotingConfig();
        }

        // Update config
        s_votingConfig = VotingPowerLibrary.VotingConfig({
            balanceWeight: balanceWeight,
            humanWeight: humanWeight,
            maxHoldingBonus: maxHoldingBonus,
            projectLaunchTime: projectLaunchTime,
            flashLoanGuardPeriod: flashLoanGuardPeriod,
            minimumBalance: s_votingConfig.minimumBalance // Preserve existing minimum balance
        });

        emit VotingConfigUpdated(balanceWeight, humanWeight, maxHoldingBonus, projectLaunchTime, flashLoanGuardPeriod);
    }

    /**
     * @notice Updates the governance contract address
     * @param newGovernanceContract Address of the new governance contract
     */
    function updateGovernanceContract(address newGovernanceContract) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newGovernanceContract == address(0)) {
            revert MemerCharityDAOCore__InvalidGovernanceContract();
        }

        address oldGovernance = governanceContract;
        governanceContract = newGovernanceContract;

        emit GovernanceContractUpdated(oldGovernance, newGovernanceContract);
    }

    /**
     * @notice Updates the extended contract address
     * @param newExtendedContract Address of the new extended contract
     */
    function updateExtendedContract(address newExtendedContract) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newExtendedContract == address(0)) {
            revert MemerCharityDAOCore__InvalidExtendedContract();
        }

        address oldExtended = extendedContract;
        extendedContract = newExtendedContract;

        emit ExtendedContractUpdated(oldExtended, newExtendedContract);
    }

    /**
     * @notice Updates the timelock controller
     * @param newTimelock Address of the new timelock controller
     */
    function updateTimelockController(address newTimelock) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newTimelock == address(0)) {
            revert MemerCharityDAOCore__InvalidTimelockController();
        }

        address oldTimelock = address(s_timelock);
        s_timelock = IMultiSigTimelockController(newTimelock);

        // Update roles
        _revokeRole(CHARITY_MANAGER_ROLE, oldTimelock);
        _revokeRole(GOVERNANCE_ADMIN_ROLE, oldTimelock);
        _grantRole(CHARITY_MANAGER_ROLE, newTimelock);
        _grantRole(GOVERNANCE_ADMIN_ROLE, newTimelock);

        emit TimelockControllerUpdated(oldTimelock, newTimelock);
    }

    /**
     * @notice Updates the charity registry
     * @param newRegistry Address of the new charity registry
     */
    function updateCharityRegistry(address newRegistry) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newRegistry == address(0)) {
            revert MemerCharityDAOCore__InvalidRegistry();
        }

        address oldRegistry = address(s_charityRegistry);
        s_charityRegistry = ICharityRegistry(newRegistry);

        emit CharityRegistryUpdated(oldRegistry, newRegistry);
    }

    /**
     * @notice Pauses the contract
     */
    function pause() external onlyRole(EMERGENCY_ROLE) {
        _pause();
    }

    /**
     * @notice Unpauses the contract
     */
    function unpause() external onlyRole(EMERGENCY_ROLE) {
        _unpause();
    }

    /**
     * @dev Function that should revert when `msg.sender` is not authorized to upgrade the contract.
     */
    function _authorizeUpgrade(
        address /* newImplementation */
    )
        internal
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
    {}

    /* === Getter Functions === */
    /**
     * @notice Gets the minimum balance required for voting
     * @return Minimum balance to vote
     */
    function getMinimumBalance() external view override returns (uint256) {
        return s_votingConfig.minimumBalance;
    }

    /**
     * @notice Gets a user's wallet holding details
     * @param user Address of the user
     * @return WalletHolding struct with holding details
     */
    function getWalletHolding(address user) external view override returns (VotingPowerLibrary.WalletHolding memory) {
        return s_walletHoldings[user];
    }

    /**
     * @notice Gets charity verification details
     * @param charityAddress Address of the charity
     * @return CharityVerification struct
     */
    function getCharityVerification(address charityAddress)
        external
        view
        override
        returns (IMemerCharityDAO.CharityVerification memory)
    {
        ICharityRegistry.CharityVerification memory registryVerification =
            s_charityRegistry.getCharityVerification(charityAddress);

        return IMemerCharityDAO.CharityVerification({
            isApproved: registryVerification.isApproved,
            approvalTimestamp: registryVerification.approvalTimestamp,
            totalDonationsReceived: registryVerification.totalDonationsReceived,
            verificationHash: registryVerification.verificationHash
        });
    }

    /**
     * @notice Gets the current voting configuration
     * @return VotingConfig struct
     */
    function getVotingConfig() external view override returns (VotingPowerLibrary.VotingConfig memory) {
        return s_votingConfig;
    }

    /**
     * @notice Gets the timelock controller address
     * @return Address of the timelock controller
     */
    function getTimelockController() external view returns (address) {
        return address(s_timelock);
    }

    /**
     * @notice Gets the charity registry address
     * @return Address of the charity registry
     */
    function getCharityRegistry() external view returns (address) {
        return address(s_charityRegistry);
    }

    /**
     * @notice Gets the human verifier address
     * @return Address of the human verifier contract
     */
    function getHumanVerifier() external view returns (address) {
        return address(s_humanVerifier);
    }

    /**
     * @notice Gets the total number of registered wallet holders
     * @return Number of wallet holders
     */
    function getUserCount() external view override returns (uint256) {
        return s_users.length;
    }

    /* === Events === */
    event DonationMade(address indexed charity, uint256 amount, uint256 indexed proposalId);
}
