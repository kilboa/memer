// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {MultiSigWallet} from "./MultiSigWallet.sol";

contract MultiSigFactory {
    // Error codes for better error handling
    error MultiSigFactory__InvalidIndex(uint256 providedIndex, uint256 maxIndex);
    error MultiSigWallet__InvalidThreshold(uint256 threshold, uint256 ownerCount);

    // Array to track all deployed wallets
    address[] private deployedWallets;

    // Owner of the factory - can be set to a timelock controller
    address private s_owner;

    // Event emitted when a new wallet is created
    event WalletCreated(address indexed walletAddress, address[] owners, uint256 threshold, uint256 dailyLimit);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event ETHReceived(address indexed sender, uint256 amount);

    constructor() {
        s_owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /**
     * @dev Receive function to allow the contract to receive ETH
     * This is only needed for direct ETH transfers to the factory
     * Most ETH will be passed through to newly created wallets
     */
    receive() external payable {
        emit ETHReceived(msg.sender, msg.value);
    }

    /**
     * @dev Creates a new MultiSigWallet instance
     * @param _owners Array of initial wallet owners
     * @param _threshold Number of required signatures (e.g., 2 for 2-of-3)
     * @param _dailyLimit Maximum daily spending limit
     * @param _timelockDuration Waiting period for sensitive operations
     * @return Address of the newly created wallet
     */
    function createWallet(address[] memory _owners, uint256 _threshold, uint256 _dailyLimit, uint256 _timelockDuration)
        public
        payable
        returns (address)
    {
        // Checks - validate the threshold
        if (_threshold <= 0 || _threshold > _owners.length) {
            revert MultiSigWallet__InvalidThreshold(_threshold, _owners.length);
        }

        // Effects
        // Deploy new wallet - factory becomes the deployer
        address payable newWalletAddress = payable(address(new MultiSigWallet{value: msg.value}()));

        // Interactions
        // Initialize the new wallet
        MultiSigWallet(newWalletAddress).initialize(_owners, _threshold, _dailyLimit, _timelockDuration);

        // Record the deployment
        deployedWallets.push(newWalletAddress);

        // Emit creation event
        emit WalletCreated(newWalletAddress, _owners, _threshold, _dailyLimit);

        return newWalletAddress;
    }

    // Getter View Functions
    // Function to get a specific wallet by index
    function getWalletAtIndex(uint256 index) external view returns (address) {
        // Check if the index is valid
        if (index >= deployedWallets.length) {
            revert MultiSigFactory__InvalidIndex(index, deployedWallets.length - 1);
        }
        return deployedWallets[index];
    }

    // Function to get the total number of wallets
    function getWalletCount() external view returns (uint256) {
        return deployedWallets.length;
    }

    // Function to get all wallets created by this factory
    function getDeployedWallets() external view returns (address[] memory) {
        return deployedWallets;
    }

    /**
     * @dev Returns the current owner of the factory
     */
    function owner() external view returns (address) {
        return s_owner;
    }

    /**
     * @dev Modifier to restrict function access to the owner
     */
    modifier onlyOwner() {
        require(msg.sender == s_owner, "MultiSigFactory: caller is not the owner");
        _;
    }

    /**
     * @dev Transfers ownership of the factory to a new address
     * @param newOwner The address to transfer ownership to
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "MultiSigFactory: new owner is the zero address");
        address oldOwner = s_owner;
        s_owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}
