// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IMemerCharityDAO} from "./IMemerCharityDAO.sol";
import {VotingPowerLibrary} from "../libraries/VotingPowerLibrary.sol";

/**
 * @title IMemerCharityDAOCore
 * @notice Interface for the MemerCharityDAOCore contract
 * @dev Defines the interface for core charity operations with wallet-based voting power
 */
interface IMemerCharityDAOCore {
    /* === Core Functions === */

    /**
     * @notice Calculates voting power for an account based on wallet holdings
     * @param account Address to calculate voting power for
     * @return Calculated voting power
     */
    function getVotingPower(address account) external view returns (uint256);

    /**
     * @notice Registers wallet holding information for voting power calculation
     * @param firstAcquisitionTime When wallet first acquired MEMER tokens
     * @param totalAcquired Total MEMER ever acquired (for LIFO accounting)
     * @param totalSold Total MEMER ever sold (for LIFO accounting)
     */
    function registerWalletHolding(uint256 firstAcquisitionTime, uint256 totalAcquired, uint256 totalSold) external;

    /**
     * @notice Approves a charity with verification details
     * @param charityAddress Address of the charity
     * @param ipfsHash Verification document hash
     */
    function approveCharity(address charityAddress, bytes32 ipfsHash) external;

    /**
     * @notice Checks if a charity is approved
     * @param charityAddress Address to verify
     * @return Whether charity is approved
     */
    function isCharityApproved(address charityAddress) external view returns (bool);

    /**
     * @notice Checks if an IPFS hash has been used
     * @param ipfsHash Hash to check
     * @return Boolean indicating if the hash has been used
     */
    function isIpfsHashUsed(bytes32 ipfsHash) external view returns (bool);

    /**
     * @notice Marks an IPFS hash as used
     * @param ipfsHash Hash to mark as used
     */
    function markIpfsHashAsUsed(bytes32 ipfsHash) external;

    /**
     * @notice Executes a charity donation (called by governance)
     * @param charityAddress Address of the charity
     * @param donationAmount Amount to donate
     */
    function executeCharityDonation(address charityAddress, uint256 donationAmount) external;

    /**
     * @notice Verifies a human using the configured human verification service
     * @param user Address of the user
     * @param verificationData Provider-specific verification data
     */
    function verifyHuman(address user, bytes calldata verificationData) external;

    /* === Getter Functions === */

    /**
     * @notice Gets the minimum balance required for voting
     * @return Minimum balance to vote
     */
    function getMinimumBalance() external view returns (uint256);

    /**
     * @notice Gets a user's wallet holding details
     * @param user Address of the user
     * @return WalletHolding struct with holding details
     */
    function getWalletHolding(address user) external view returns (VotingPowerLibrary.WalletHolding memory);

    /**
     * @notice Gets charity verification details
     * @param charityAddress Address of the charity
     * @return CharityVerification struct
     */
    function getCharityVerification(address charityAddress)
        external
        view
        returns (IMemerCharityDAO.CharityVerification memory);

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
        returns (uint256);

    /* === Admin Functions === */

    /**
     * @notice Updates the governance contract address
     * @param newGovernanceContract Address of the new governance contract
     */
    function updateGovernanceContract(address newGovernanceContract) external;

    /**
     * @notice Updates the extended contract address
     * @param newExtendedContract Address of the new extended contract
     */
    function updateExtendedContract(address newExtendedContract) external;

    /**
     * @notice Gets the total number of registered wallet holders
     * @return Number of wallet holders
     */
    function getUserCount() external view returns (uint256);

    /**
     * @notice Gets the current voting configuration
     * @return VotingConfig struct
     */
    function getVotingConfig() external view returns (VotingPowerLibrary.VotingConfig memory);
}
