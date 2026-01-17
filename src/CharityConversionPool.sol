// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {SafeERC20, IERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Pausable} from "openzeppelin-contracts/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

// import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title CharityConversionPool
 * @notice Manages the conversion of MEMER tokens to stablecoins for charity donations
 * @dev Implements a controlled conversion process to minimize market impact
 */
contract CharityConversionPool is Pausable, AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /* === Error Codes === */
    error CharityConversionPool__InvalidAmount();
    error CharityConversionPool__InvalidAddress();
    error CharityConversionPool__InsufficientBalance();
    error CharityConversionPool__ConversionFailed();
    error CharityConversionPool__TransferFailed();
    error CharityConversionPool__NoActiveConversion();
    error CharityConversionPool__ConversionAlreadyActive();
    error CharityConversionPool__InvalidConversionPeriod();
    error CharityConversionPool__InvalidConversionRate();
    error CharityConversionPool__NotAuthorized();
    error CharityConversionPool__InvalidStablecoin();

    /* === Constants === */
    bytes32 public constant CONVERTER_ROLE = keccak256("CONVERTER_ROLE");
    bytes32 public constant CHARITY_MANAGER_ROLE = keccak256("CHARITY_MANAGER_ROLE");

    uint256 public constant MIN_CONVERSION_PERIOD = 1 days;
    uint256 public constant MAX_CONVERSION_PERIOD = 30 days;
    uint256 public constant MAX_DAILY_CONVERSION_PERCENTAGE = 1000; // 10% of total amount

    /* === State Variables === */
    IERC20 private immutable s_memerToken;
    mapping(address => bool) private s_supportedStablecoins;
    address[] private s_stablecoinList;

    // Conversion tracking
    struct ConversionSchedule {
        address charity;
        uint256 totalMemerAmount;
        uint256 convertedAmount;
        uint256 startTime;
        uint256 endTime;
        address targetStablecoin;
        uint256 stablecoinReceived;
        bool completed;
    }

    ConversionSchedule[] private s_conversionSchedules;
    mapping(address => uint256[]) private s_charityConversions;

    /* === Events === */
    event ConversionScheduled(
        uint256 indexed conversionId,
        address indexed charity,
        uint256 memerAmount,
        address targetStablecoin,
        uint256 startTime,
        uint256 endTime
    );
    event ConversionExecuted(
        uint256 indexed conversionId, uint256 memerConverted, uint256 stablecoinReceived, uint256 timestamp
    );
    event ConversionCompleted(
        uint256 indexed conversionId,
        address indexed charity,
        uint256 totalMemerConverted,
        uint256 totalStablecoinReceived
    );
    event StablecoinDelivered(address indexed charity, address indexed stablecoin, uint256 amount, uint256 timestamp);
    event StablecoinAdded(address indexed stablecoin, uint256 timestamp);
    event StablecoinRemoved(address indexed stablecoin, uint256 timestamp);

    /* === Constructor === */
    constructor(
        address _memerToken,
        address initialAdmin,
        address converter,
        address charityManager,
        address[] memory initialStablecoins
    ) {
        // Validate inputs
        if (
            _memerToken == address(0) || initialAdmin == address(0) || converter == address(0)
                || charityManager == address(0)
        ) {
            revert CharityConversionPool__InvalidAddress();
        }

        // Set token
        s_memerToken = IERC20(_memerToken);

        // Setup access control
        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
        _grantRole(CONVERTER_ROLE, converter);
        _grantRole(CHARITY_MANAGER_ROLE, charityManager);

        // Add initial stablecoins
        for (uint256 i = 0; i < initialStablecoins.length; i++) {
            if (initialStablecoins[i] != address(0)) {
                s_supportedStablecoins[initialStablecoins[i]] = true;
                s_stablecoinList.push(initialStablecoins[i]);
                emit StablecoinAdded(initialStablecoins[i], block.timestamp);
            }
        }
    }

    /* === Conversion Management Functions === */

    /**
     * @notice Schedules a new conversion of MEMER to stablecoin for a charity
     * @param charity Address of the charity
     * @param memerAmount Amount of MEMER to convert
     * @param targetStablecoin Address of the target stablecoin
     * @param conversionPeriod Period over which to spread the conversion
     */
    function scheduleConversion(
        address charity,
        uint256 memerAmount,
        address targetStablecoin,
        uint256 conversionPeriod
    ) external onlyRole(CHARITY_MANAGER_ROLE) whenNotPaused nonReentrant {
        // Validate inputs
        if (charity == address(0)) revert CharityConversionPool__InvalidAddress();
        if (memerAmount == 0) revert CharityConversionPool__InvalidAmount();
        if (!s_supportedStablecoins[targetStablecoin]) revert CharityConversionPool__InvalidStablecoin();
        if (conversionPeriod < MIN_CONVERSION_PERIOD || conversionPeriod > MAX_CONVERSION_PERIOD) {
            revert CharityConversionPool__InvalidConversionPeriod();
        }

        // Check MEMER balance
        uint256 memerBalance = s_memerToken.balanceOf(address(this));
        if (memerBalance < memerAmount) revert CharityConversionPool__InsufficientBalance();

        // Create conversion schedule
        uint256 startTime = block.timestamp;
        uint256 endTime = startTime + conversionPeriod;

        uint256 conversionId = s_conversionSchedules.length;
        s_conversionSchedules.push(
            ConversionSchedule({
                charity: charity,
                totalMemerAmount: memerAmount,
                convertedAmount: 0,
                startTime: startTime,
                endTime: endTime,
                targetStablecoin: targetStablecoin,
                stablecoinReceived: 0,
                completed: false
            })
        );

        // Track charity conversions
        s_charityConversions[charity].push(conversionId);

        emit ConversionScheduled(conversionId, charity, memerAmount, targetStablecoin, startTime, endTime);
    }

    /**
     * @notice Executes a scheduled conversion batch
     * @param conversionId ID of the conversion to execute
     * @param memerAmount Amount of MEMER to convert in this batch
     * @param minStablecoinAmount Minimum amount of stablecoin to receive
     */
    function executeConversion(uint256 conversionId, uint256 memerAmount, uint256 minStablecoinAmount)
        external
        onlyRole(CONVERTER_ROLE)
        whenNotPaused
        nonReentrant
    {
        // Validate conversion exists and is not completed
        if (conversionId >= s_conversionSchedules.length) revert CharityConversionPool__NoActiveConversion();

        ConversionSchedule storage conversion = s_conversionSchedules[conversionId];
        if (conversion.completed) revert CharityConversionPool__NoActiveConversion();

        // Check if conversion is active
        if (block.timestamp < conversion.startTime || block.timestamp > conversion.endTime) {
            revert CharityConversionPool__NoActiveConversion();
        }

        // Calculate max daily conversion amount
        uint256 elapsedTime = block.timestamp - conversion.startTime;
        uint256 totalPeriod = conversion.endTime - conversion.startTime;
        // SECURITY FIX: Combine operations to preserve mathematical precision
        // Instead of: maxProgress = (elapsedTime * 10000) / totalPeriod; maxConvertible = (amount * maxProgress) / 10000;
        // Use direct calculation to avoid precision loss from intermediate division
        uint256 maxConvertible = (conversion.totalMemerAmount * elapsedTime) / totalPeriod;
        uint256 alreadyConverted = conversion.convertedAmount;
        uint256 maxBatchAmount = maxConvertible > alreadyConverted ? maxConvertible - alreadyConverted : 0;

        // Limit batch size
        uint256 dailyLimit = (conversion.totalMemerAmount * MAX_DAILY_CONVERSION_PERCENTAGE) / 10000;
        maxBatchAmount = maxBatchAmount > dailyLimit ? dailyLimit : maxBatchAmount;

        // Validate batch amount
        if (memerAmount == 0 || memerAmount > maxBatchAmount) {
            revert CharityConversionPool__InvalidAmount();
        }

        // Execute conversion (in a real implementation, this would interact with a DEX)
        // For this example, we'll simulate a conversion at a fixed rate
        uint256 stablecoinAmount = simulateConversion(memerAmount, conversion.targetStablecoin);

        // Ensure minimum received
        if (stablecoinAmount < minStablecoinAmount) {
            revert CharityConversionPool__ConversionFailed();
        }

        // Update conversion state
        conversion.convertedAmount += memerAmount;
        conversion.stablecoinReceived += stablecoinAmount;

        // Check if conversion is complete
        if (conversion.convertedAmount >= conversion.totalMemerAmount) {
            conversion.completed = true;
            emit ConversionCompleted(
                conversionId, conversion.charity, conversion.convertedAmount, conversion.stablecoinReceived
            );
        }

        emit ConversionExecuted(conversionId, memerAmount, stablecoinAmount, block.timestamp);
    }

    /**
     * @notice Delivers converted stablecoins to a charity
     * @param conversionId ID of the completed conversion
     */
    function deliverToCharity(uint256 conversionId) external onlyRole(CHARITY_MANAGER_ROLE) nonReentrant {
        // Validate conversion exists and is completed
        if (conversionId >= s_conversionSchedules.length) revert CharityConversionPool__NoActiveConversion();

        ConversionSchedule storage conversion = s_conversionSchedules[conversionId];
        if (!conversion.completed) revert CharityConversionPool__NoActiveConversion();

        // Get stablecoin details
        address stablecoin = conversion.targetStablecoin;
        // uint256 amount = conversion.stablecoinReceived;
        address charity = conversion.charity;

        // Reset stablecoin received to prevent re-delivery
        uint256 amountToDeliver = conversion.stablecoinReceived;
        conversion.stablecoinReceived = 0;

        // Transfer stablecoin to charity
        IERC20(stablecoin).safeTransfer(charity, amountToDeliver);

        emit StablecoinDelivered(charity, stablecoin, amountToDeliver, block.timestamp);
    }

    /* === Stablecoin Management === */

    /**
     * @notice Adds a new supported stablecoin
     * @param stablecoin Address of the stablecoin to add
     */
    function addStablecoin(address stablecoin) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (stablecoin == address(0)) revert CharityConversionPool__InvalidAddress();
        if (s_supportedStablecoins[stablecoin]) return; // Already supported

        s_supportedStablecoins[stablecoin] = true;
        s_stablecoinList.push(stablecoin);

        emit StablecoinAdded(stablecoin, block.timestamp);
    }

    /**
     * @notice Removes a supported stablecoin
     * @param stablecoin Address of the stablecoin to remove
     */
    function removeStablecoin(address stablecoin) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (!s_supportedStablecoins[stablecoin]) return; // Not supported

        s_supportedStablecoins[stablecoin] = false;

        // Remove from list (find and replace with last element)
        for (uint256 i = 0; i < s_stablecoinList.length; i++) {
            if (s_stablecoinList[i] == stablecoin) {
                s_stablecoinList[i] = s_stablecoinList[s_stablecoinList.length - 1];
                s_stablecoinList.pop();
                break;
            }
        }

        emit StablecoinRemoved(stablecoin, block.timestamp);
    }

    /* === Utility Functions === */

    /**
     * @notice Pauses all conversion operations
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice Unpauses conversion operations
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /**
     * @notice Simulates a conversion from MEMER to stablecoin
     * @dev In a real implementation, this would interact with a DEX
     * @param memerAmount Amount of MEMER to convert
     * @return Amount of stablecoin received
     */
    function simulateConversion(
        uint256 memerAmount,
        address /*stablecoin*/
    )
        internal
        pure
        returns (uint256)
    {
        // This is a simplified simulation with a fixed rate
        // In a real implementation, this would query a price oracle or DEX

        // Assume 1 MEMER = 0.01 USD for this example
        uint256 usdValue = (memerAmount * 1) / 100;

        // Assume all stablecoins have 6 decimals (like USDC)
        // MEMER has 18 decimals, so adjust accordingly
        return usdValue / 1e12;
    }

    /* === View Functions === */

    /**
     * @notice Gets details of a conversion schedule
     * @param conversionId ID of the conversion
     * @return Conversion schedule details
     */
    function getConversionSchedule(uint256 conversionId) external view returns (ConversionSchedule memory) {
        if (conversionId >= s_conversionSchedules.length) revert CharityConversionPool__NoActiveConversion();
        return s_conversionSchedules[conversionId];
    }

    /**
     * @notice Gets all conversion IDs for a charity
     * @param charity Address of the charity
     * @return Array of conversion IDs
     */
    function getCharityConversions(address charity) external view returns (uint256[] memory) {
        return s_charityConversions[charity];
    }

    /**
     * @notice Gets the list of supported stablecoins
     * @return Array of stablecoin addresses
     */
    function getSupportedStablecoins() external view returns (address[] memory) {
        return s_stablecoinList;
    }

    /**
     * @notice Checks if a stablecoin is supported
     * @param stablecoin Address of the stablecoin
     * @return Whether the stablecoin is supported
     */
    function isStablecoinSupported(address stablecoin) external view returns (bool) {
        return s_supportedStablecoins[stablecoin];
    }

    /**
     * @notice Gets the total number of conversion schedules
     * @return Number of conversion schedules
     */
    function getConversionCount() external view returns (uint256) {
        return s_conversionSchedules.length;
    }

    /**
     * @notice Gets the maximum daily conversion percentage
     * @return Maximum daily conversion percentage (basis points)
     */
    function getMaxDailyConversionPercentage() external pure returns (uint256) {
        return MAX_DAILY_CONVERSION_PERCENTAGE;
    }
}
