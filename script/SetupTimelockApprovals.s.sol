// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title SetupTimelockApprovals
 * @notice Script to generate approval transactions for multisig wallets to approve the timelockController
 * @dev Run this script after deployment to generate the transaction data for each multisig wallet
 */
contract SetupTimelockApprovals is Script {
    // Replace these with your deployed contract addresses
    address public TIMELOCK_CONTROLLER;
    address public MEMER_CORE;

    // MultiSig wallet addresses
    address[] public multiSigWallets;

    function run() external {
        // Load deployment details from JSON file
        string memory deploymentJson = vm.readFile(_getDeploymentFilePath());

        // Parse JSON to get contract addresses
        TIMELOCK_CONTROLLER = stdJson.readAddress(deploymentJson, ".core.timelockController.addressForUI");
        MEMER_CORE = stdJson.readAddress(deploymentJson, ".core.memerCore.addressForUI");

        // Load multisig wallet addresses
        multiSigWallets = new address[](6);
        multiSigWallets[0] = stdJson.readAddress(deploymentJson, ".multisigs.treasuryMultiSig.addressForUI");
        multiSigWallets[1] = stdJson.readAddress(deploymentJson, ".multisigs.founderMultiSig.addressForUI");
        multiSigWallets[2] = stdJson.readAddress(deploymentJson, ".multisigs.earlyContributorMultiSig.addressForUI");
        multiSigWallets[3] = stdJson.readAddress(deploymentJson, ".multisigs.charityMultiSig.addressForUI");
        multiSigWallets[4] = stdJson.readAddress(deploymentJson, ".multisigs.marketingMultiSig.addressForUI");
        multiSigWallets[5] = stdJson.readAddress(deploymentJson, ".multisigs.communityRewardsMultiSig.addressForUI");

        console.log("\n===== TIMELOCK APPROVAL SETUP =====");
        console.log("TimelockController Address:", TIMELOCK_CONTROLLER);
        console.log("MemerCore Token Address:", MEMER_CORE);

        // Create approval transaction data
        bytes memory approvalData =
            abi.encodeWithSignature("approve(address,uint256)", TIMELOCK_CONTROLLER, type(uint256).max);

        console.log("\nApproval Transaction Data:");
        console.logBytes(approvalData);

        // Generate transaction data for each multisig wallet
        for (uint256 i = 0; i < multiSigWallets.length; i++) {
            address multiSigWallet = multiSigWallets[i];

            console.log("\n===== Transaction for MultiSig Wallet =====");
            console.log("MultiSig Address:", multiSigWallet);
            console.log("Target (Token Contract):", MEMER_CORE);
            console.log("Value: 0");
            console.log("Data:", toHexString(approvalData));
            console.log("This will approve the TimelockController to spend tokens on behalf of this MultiSig");

            // Check current allowance
            uint256 currentAllowance = IERC20(MEMER_CORE).allowance(multiSigWallet, TIMELOCK_CONTROLLER);
            console.log("Current Allowance:", currentAllowance);

            if (currentAllowance == type(uint256).max) {
                console.log("Allowance already set to maximum");
            } else {
                console.log("Allowance needs to be updated");
            }
        }
    }

    /**
     * @notice Gets the deployment file path based on current chain ID
     * @dev Uses explicit chain ID mapping for clarity and maintainability
     * @return The deployment file path for the current chain
     */
    function _getDeploymentFilePath() private view returns (string memory) {
        if (block.chainid == 8453) {
            return "deployments/deployment-details-8453.json";
        } else if (block.chainid == 84532) {
            return "deployments/deployment-details-84532.json";
        } else if (block.chainid == 31337) {
            return "deployments/deployment-details-31337.json";
        } else {
            revert("Unsupported chain ID for deployment file path");
        }
    }

    // Helper function to convert bytes to hex string
    function toHexString(bytes memory data) internal pure returns (string memory) {
        bytes memory alphabet = "0123456789abcdef";
        bytes memory str = new bytes(2 + data.length * 2);
        str[0] = "0";
        str[1] = "x";
        for (uint256 i = 0; i < data.length; i++) {
            str[2 + i * 2] = alphabet[uint8(data[i] >> 4)];
            str[3 + i * 2] = alphabet[uint8(data[i] & 0x0f)];
        }
        return string(str);
    }
}
