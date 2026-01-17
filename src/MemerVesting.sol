// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {IMultiSigTimelockController} from "./interfaces/IMultiSigTimelockController.sol";

/**
 * @title MemerVesting
 * @dev Advanced token vesting contract with MultiSig Timelock governance
 */
contract MemerVesting is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /* Custom Errors */
    error MemerVesting__InvalidAddress();
    error MemerVesting__InvalidAmount();
    error MemerVesting__NoTokensDue();
    error MemerVesting__ScheduleAlreadyRevoked();
    error MemerVesting__NonRevocableSchedule();
    error MemerVesting__UnauthorizedCaller();
    error MemerVesting__ScheduleNotFound();

    /* Role Constants */
    bytes32 public constant VESTING_MANAGER_ROLE = keccak256("VESTING_MANAGER_ROLE");
    bytes32 public constant TIMELOCK_ROLE = keccak256("TIMELOCK_ROLE");

    /* State Variables */
    IERC20 private immutable _memerToken;
    IMultiSigTimelockController private immutable _timelockController;

    // Mapping of beneficiary to their vesting schedules
    mapping(address => VestingSchedule[]) private _vestingSchedules;

    // Mapping of all queued operations (for auditing)
    mapping(bytes32 => bool) private _queuedOperations;

    // Track all beneficiaries for global queries
    address[] private _allBeneficiaries;
    mapping(address => bool) private _isBeneficiary;

    /* Structs */
    struct VestingSchedule {
        uint256 start; // Start time of vesting
        uint256 cliff; // Cliff period end time
        uint256 duration; // Total vesting duration
        uint256 amount; // Total tokens to vest
        uint256 released; // Tokens already released
        bool revoked; // Whether schedule is revoked
        bool revocable; // Whether schedule can be revoked
        address beneficiary; // Beneficiary address
    }

    /* Events */
    event VestingScheduleCreated(
        address indexed beneficiary,
        uint256 indexed scheduleId,
        uint256 start,
        uint256 cliff,
        uint256 duration,
        uint256 amount,
        bool revocable
    );
    event VestingScheduleRevoked(address indexed beneficiary, uint256 indexed scheduleId);
    event TokensReleased(address indexed beneficiary, uint256 indexed scheduleId, uint256 amount);
    event VestingScheduleOwnershipTransferred(
        address indexed previousBeneficiary, address indexed newBeneficiary, uint256 indexed scheduleId
    );
    event OwnershipTransferQueued(
        address indexed currentBeneficiary,
        address indexed newBeneficiary,
        uint256 indexed scheduleId,
        bytes32 operationHash,
        uint256 delay
    );

    /**
     * @dev Constructor initializes the vesting contract
     * @param memerToken Address of the MEMER token
     * @param timelockController Address of the MultiSig Timelock Controller
     * @param initialAdmin Initial admin who can manage vesting
     */
    constructor(address memerToken, address timelockController, address initialAdmin) {
        if (memerToken == address(0) || timelockController == address(0)) {
            revert MemerVesting__InvalidAddress();
        }

        _memerToken = IERC20(memerToken);
        _timelockController = IMultiSigTimelockController(timelockController);

        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
        _grantRole(VESTING_MANAGER_ROLE, initialAdmin);
        _grantRole(TIMELOCK_ROLE, timelockController);
    }

    /**
     * @dev Creates a new vesting schedule
     * @param beneficiary Address receiving vested tokens
     * @param start Start timestamp of vesting
     * @param cliff Cliff duration in seconds
     * @param duration Total vesting duration
     * @param amount Total tokens to vest
     * @param revocable Whether schedule can be revoked
     */
    function createVestingSchedule(
        address beneficiary,
        uint256 start,
        uint256 cliff,
        uint256 duration,
        uint256 amount,
        bool revocable
    ) external onlyRole(VESTING_MANAGER_ROLE) {
        if (beneficiary == address(0)) revert MemerVesting__InvalidAddress();
        if (amount == 0) revert MemerVesting__InvalidAmount();

        // Track new beneficiaries
        if (!_isBeneficiary[beneficiary]) {
            _allBeneficiaries.push(beneficiary);
            _isBeneficiary[beneficiary] = true;
        }

        VestingSchedule memory schedule = VestingSchedule({
            start: start,
            cliff: start + cliff,
            duration: duration,
            amount: amount,
            released: 0,
            revoked: false,
            revocable: revocable,
            beneficiary: beneficiary
        });

        _vestingSchedules[beneficiary].push(schedule);
        uint256 scheduleId = _vestingSchedules[beneficiary].length - 1;

        emit VestingScheduleCreated(beneficiary, scheduleId, start, cliff, duration, amount, revocable);
    }

    /**
     * @dev Releases vested tokens for a specific schedule
     * @param beneficiary Beneficiary address
     * @param scheduleId Specific schedule to release tokens from
     */
    function releaseTokens(address beneficiary, uint256 scheduleId) external nonReentrant {
        VestingSchedule storage schedule = _getVestingSchedule(beneficiary, scheduleId);

        if (block.timestamp < schedule.cliff || schedule.revoked) {
            revert MemerVesting__NoTokensDue();
        }

        uint256 vestedAmount = _calculateVestedAmount(schedule);
        uint256 releasable = vestedAmount - schedule.released;

        // More robust check
        if (releasable <= 0) revert MemerVesting__NoTokensDue();

        schedule.released += releasable;
        _memerToken.safeTransfer(beneficiary, releasable);

        emit TokensReleased(beneficiary, scheduleId, releasable);
    }

    /**
     * @dev Revokes a vesting schedule through timelock
     * @param beneficiary Beneficiary address
     * @param scheduleId Schedule to revoke
     */
    function revokeVestingSchedule(address beneficiary, uint256 scheduleId) external onlyRole(TIMELOCK_ROLE) {
        VestingSchedule storage schedule = _getVestingSchedule(beneficiary, scheduleId);

        if (!schedule.revocable) revert MemerVesting__NonRevocableSchedule();
        if (schedule.revoked) revert MemerVesting__ScheduleAlreadyRevoked();

        schedule.revoked = true;

        emit VestingScheduleRevoked(beneficiary, scheduleId);
    }

    /**
     * @dev Queues a vesting schedule ownership transfer via timelock
     * @param currentBeneficiary Current beneficiary
     * @param newBeneficiary New beneficiary
     * @param scheduleId Schedule to transfer
     * @param delay Timelock delay for the operation
     */
    function queueOwnershipTransfer(
        address currentBeneficiary,
        address newBeneficiary,
        uint256 scheduleId,
        uint256 delay
    ) external onlyRole(VESTING_MANAGER_ROLE) {
        if (newBeneficiary == address(0)) revert MemerVesting__InvalidAddress();

        bytes memory transferData = abi.encodeWithSignature(
            "executeOwnershipTransfer(address,address,uint256)", currentBeneficiary, newBeneficiary, scheduleId
        );

        bytes32 salt = keccak256(abi.encodePacked(currentBeneficiary, newBeneficiary, scheduleId, block.timestamp));

        // Hash the operation
        bytes32 operationHash = _timelockController.hashOperation(address(this), 0, transferData, bytes32(0), salt);

        // Log or track the operationHash if necessary
        emit OwnershipTransferQueued(currentBeneficiary, newBeneficiary, scheduleId, operationHash, delay);

        // Schedule the operation
        _timelockController.schedule(address(this), 0, transferData, bytes32(0), salt, delay);

        // Mark the operation as queued
        _queuedOperations[operationHash] = true;
    }

    /**
     * @dev Executes a vesting schedule ownership transfer
     * @param previousBeneficiary Previous beneficiary
     * @param newBeneficiary New beneficiary
     * @param scheduleId Schedule to transfer
     */
    function executeOwnershipTransfer(address previousBeneficiary, address newBeneficiary, uint256 scheduleId)
        external
        onlyRole(TIMELOCK_ROLE)
    {
        bytes memory transferData = abi.encodeWithSignature(
            "executeOwnershipTransfer(address,address,uint256)", previousBeneficiary, newBeneficiary, scheduleId
        );

        bytes32 salt = keccak256(abi.encodePacked(previousBeneficiary, newBeneficiary, scheduleId, block.timestamp));

        // Hash the operation
        bytes32 operationHash = _timelockController.hashOperation(address(this), 0, transferData, bytes32(0), salt);

        // Ensure the operation is queued
        require(_queuedOperations[operationHash], "Operation not queued");

        // Execute the operation (already implemented logic)
        VestingSchedule memory schedule = _getVestingSchedule(previousBeneficiary, scheduleId);

        // Remove the operation from the queue
        _queuedOperations[operationHash] = false;

        // Remove from previous beneficiary
        _vestingSchedules[previousBeneficiary][scheduleId] =
            _vestingSchedules[previousBeneficiary][_vestingSchedules[previousBeneficiary].length - 1];
        _vestingSchedules[previousBeneficiary].pop();

        // Add to new beneficiary
        schedule.beneficiary = newBeneficiary;
        _vestingSchedules[newBeneficiary].push(schedule);

        emit VestingScheduleOwnershipTransferred(previousBeneficiary, newBeneficiary, scheduleId);
    }

    /**
     * @dev Internal method to retrieve a vesting schedule
     * @param beneficiary Beneficiary address
     * @param scheduleId Schedule ID
     * @return VestingSchedule storage reference
     */
    function _getVestingSchedule(address beneficiary, uint256 scheduleId)
        internal
        view
        returns (VestingSchedule storage)
    {
        if (scheduleId >= _vestingSchedules[beneficiary].length) {
            revert MemerVesting__ScheduleNotFound();
        }
        return _vestingSchedules[beneficiary][scheduleId];
    }

    /**
     * @dev Calculates vested amount for a schedule
     * @param schedule Vesting schedule
     * @return Vested token amount
     */
    function _calculateVestedAmount(VestingSchedule memory schedule) private view returns (uint256) {
        if (block.timestamp < schedule.cliff) {
            return 0;
        } else if (block.timestamp >= schedule.start + schedule.duration || schedule.revoked) {
            return schedule.amount;
        } else {
            uint256 elapsed = block.timestamp - schedule.start;
            return (schedule.amount * elapsed) / schedule.duration;
        }
    }

    /* Getter Functions */

    /**
     * @dev Returns vesting schedules count for a beneficiary
     * @param beneficiary Beneficiary address
     * @return Number of vesting schedules
     */
    function getVestingSchedulesCount(address beneficiary) external view returns (uint256) {
        return _vestingSchedules[beneficiary].length;
    }

    /**
     * @dev Returns a specific vesting schedule
     * @param beneficiary Beneficiary address
     * @param scheduleId Schedule ID
     * @return Vesting schedule details
     */
    function getVestingSchedule(address beneficiary, uint256 scheduleId)
        external
        view
        returns (VestingSchedule memory)
    {
        return _getVestingSchedule(beneficiary, scheduleId);
    }

    function isOperationQueued(bytes32 operationHash) external view returns (bool) {
        return _queuedOperations[operationHash];
    }

    /**
     * @dev Returns all beneficiary addresses
     * @return Array of all beneficiary addresses
     */
    function getAllBeneficiaries() external view returns (address[] memory) {
        return _allBeneficiaries;
    }

    /**
     * @dev Returns total count of all vesting schedules across all beneficiaries
     * @return Total number of vesting schedules
     */
    function getTotalSchedulesCount() external view returns (uint256) {
        uint256 total = 0;
        for (uint256 i = 0; i < _allBeneficiaries.length; i++) {
            total += _vestingSchedules[_allBeneficiaries[i]].length;
        }
        return total;
    }

    /**
     * @dev Returns total token amounts across all schedules
     * @return totalVesting Total tokens being vested
     * @return totalReleased Total tokens already released
     * @return totalRemaining Total tokens still locked
     */
    function getTotalVestingAmounts()
        external
        view
        returns (uint256 totalVesting, uint256 totalReleased, uint256 totalRemaining)
    {
        for (uint256 i = 0; i < _allBeneficiaries.length; i++) {
            address beneficiary = _allBeneficiaries[i];
            for (uint256 j = 0; j < _vestingSchedules[beneficiary].length; j++) {
                VestingSchedule storage schedule = _vestingSchedules[beneficiary][j];
                if (!schedule.revoked) {
                    totalVesting += schedule.amount;
                    totalReleased += schedule.released;
                }
            }
        }
        totalRemaining = totalVesting - totalReleased;
    }
}
