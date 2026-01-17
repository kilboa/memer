// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {SwapHelper} from "../src/SwapHelper.sol";
import {console} from "forge-std/console.sol";

/**
 * @title DeploySwapHelper
 * @notice Simple deployment script for SwapHelper test contract
 * @dev Used for testing tier system with Uniswap V3 on Anvil fork
 */
contract DeploySwapHelper is Script {
    /* Errors */
    error DeploySwapHelper__InvalidAddress();

    function run() external {
        // Uniswap V3 SwapRouter02 on Base
        address uniswapRouter = 0x2626664c2603336E57B271c5C0b26F421741e481;

        // WETH on Base
        address weth = 0x4200000000000000000000000000000000000006;

        // Validate addresses
        if (uniswapRouter == address(0) || weth == address(0)) {
            revert DeploySwapHelper__InvalidAddress();
        }

        console.log("=================================");
        console.log("SWAPHELPER DEPLOYMENT");
        console.log("=================================");
        console.log("Uniswap Router:", uniswapRouter);
        console.log("WETH:", weth);
        console.log("Deployer:", msg.sender);
        console.log("");

        vm.startBroadcast();

        SwapHelper helper = new SwapHelper(uniswapRouter, weth);

        vm.stopBroadcast();

        console.log("=================================");
        console.log("DEPLOYMENT SUCCESSFUL");
        console.log("=================================");
        console.log("SwapHelper deployed to:", address(helper));
        console.log("=================================");
    }
}
