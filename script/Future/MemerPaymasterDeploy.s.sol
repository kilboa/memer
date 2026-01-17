// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {MemerPaymaster} from "../../src/future/MemerPaymaster.sol";
import {MemerDeployConfig} from "./../MemerDeployConfig.s.sol";

/**
 * @title MemerPaymasterDeploy
 * @dev Deployment script for the MemerPaymaster contract
 * This enables gasless transactions for users interacting with MemerCore
 */
contract MemerPaymasterDeploy is Script {
    /* Error Codes */
    error MemerPaymasterDeploy__InvalidMemerAddress();
    error MemerPaymasterDeploy__InvalidEntryPointAddress();
    error MemerPaymasterDeploy__InvalidOwnerAddress();
    error MemerPaymasterDeploy__DeploymentFailed();

    /* State Variables */
    MemerDeployConfig public deployConfig;
    address public immutable i_memerCore;
    address public immutable i_entryPoint;
    address public immutable i_charityVault;
    address public immutable i_owner;
    uint256 public immutable i_maxSponsoredGas;
    uint256 public immutable i_maxSponsoredTransactionAmount;

    /* Events */
    event PaymasterDeployed(address indexed paymaster, address indexed memerCore, address indexed entryPoint);
    event EntryPointFunded(address indexed entryPoint, uint256 amount);

    constructor(
        address memerCore,
        address entryPoint,
        address charityVault,
        address owner,
        uint256 maxSponsoredGas,
        uint256 maxSponsoredTransactionAmount
    ) {
        if (memerCore == address(0)) revert MemerPaymasterDeploy__InvalidMemerAddress();
        if (entryPoint == address(0)) revert MemerPaymasterDeploy__InvalidEntryPointAddress();
        if (owner == address(0)) revert MemerPaymasterDeploy__InvalidOwnerAddress();

        deployConfig = new MemerDeployConfig();
        i_memerCore = memerCore;
        i_entryPoint = entryPoint;
        i_charityVault = charityVault;
        i_owner = owner;
        i_maxSponsoredGas = maxSponsoredGas;
        i_maxSponsoredTransactionAmount = maxSponsoredTransactionAmount;
    }

    function run() external returns (address) {
        // Get deployment wallet
        address deployer = _getDeployer();

        vm.startBroadcast(deployer);

        // Deploy MemerPaymaster
        MemerPaymaster paymaster = new MemerPaymaster(
            i_entryPoint, i_memerCore, i_charityVault, i_owner, i_maxSponsoredGas, i_maxSponsoredTransactionAmount
        );

        // Fund the paymaster with ETH for gas sponsorship
        uint256 initialFunding = vm.envUint("PAYMASTER_INITIAL_FUNDING");
        if (initialFunding > 0) {
            paymaster.depositToEntryPoint{value: initialFunding}();
            emit EntryPointFunded(i_entryPoint, initialFunding);
        }

        vm.stopBroadcast();

        // Verify deployment
        if (address(paymaster) == address(0)) {
            revert MemerPaymasterDeploy__DeploymentFailed();
        }

        emit PaymasterDeployed(address(paymaster), i_memerCore, i_entryPoint);

        console.log("MemerPaymaster deployed at:", address(paymaster));
        console.log("Owner:", i_owner);
        console.log("MemerCore:", i_memerCore);
        console.log("EntryPoint:", i_entryPoint);
        console.log("Max Sponsored Gas:", i_maxSponsoredGas);
        console.log("Max Sponsored Transaction Amount:", i_maxSponsoredTransactionAmount);

        return address(paymaster);
    }

    function _getDeployer() private view returns (address) {
        if (vm.envBool("USE_HARDWARE_WALLET")) {
            return vm.envAddress(vm.envString("ACTIVE_WALLET"));
        } else {
            return vm.addr(vm.envUint("DEPLOYER_PRIVATE_KEY"));
        }
    }
}
