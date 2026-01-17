// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerController} from "../../src/MemerController.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";

contract MemerEcosystemIntegrationTest is Test {
    /* Test Contracts */
    MultiSigFactory public multiSigFactory;
    MultiSigWallet public deploymentMultiSig;
    MultiSigWallet public treasuryMultiSig;
    MultiSigTimelockController public timelockController;
    MemerCore public memerCore;
    MemerFeatures public memerFeatures;
    MemerFeatures public memerFeaturesImpl;
    MemerController public memerController;
    MemerController public memerControllerImpl;
    TransparentUpgradeableProxy public featuresProxy;
    TransparentUpgradeableProxy public controllerProxy;

    /* Test Addresses */
    address public owner1;
    address public owner2;
    address public owner3;
    address public deployer;
    address public user1;
    address public user2;

    /* Deployment Constants */
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 constant TIMELOCK_DELAY = 4 hours;

    /* Setup Function */
    function setUp() public {
        // Setup test addresses
        (owner1, owner2, owner3) = _setupOwners();
        deployer = makeAddr("deployer");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        // Fund addresses
        vm.deal(owner1, 100 ether);
        vm.deal(owner2, 100 ether);
        vm.deal(owner3, 100 ether);
        vm.deal(deployer, 100 ether);

        // Deploy MultiSig Factory
        vm.startPrank(deployer);
        multiSigFactory = new MultiSigFactory();

        // Create MultiSig Wallets
        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;

        // Deploy Deployment MultiSig Wallet
        address deploymentMultiSigAddress = multiSigFactory.createWallet(
            owners,
            2, // 2-of-3 threshold
            type(uint256).max, // Daily limit
            0 // No timelock
        );
        deploymentMultiSig = MultiSigWallet(payable(deploymentMultiSigAddress));

        // Deploy Treasury MultiSig Wallet
        address treasuryMultiSigAddress = multiSigFactory.createWallet(
            owners,
            2, // 2-of-3 threshold
            type(uint256).max, // Daily limit
            0 // No timelock
        );
        treasuryMultiSig = MultiSigWallet(payable(treasuryMultiSigAddress));

        // Prepare proposers and executors for Timelock
        address[] memory proposers = new address[](1);
        proposers[0] = address(deploymentMultiSig);
        address[] memory executors = new address[](1);
        executors[0] = address(deploymentMultiSig);

        // Deploy Timelock Controller
        timelockController =
            new MultiSigTimelockController(TIMELOCK_DELAY, proposers, executors, address(deploymentMultiSig));

        // Deploy MemerCore with Timelock as owner
        memerCore = new MemerCore(address(timelockController));

        vm.stopPrank();
    }

    /* Deployment Workflow Integration Tests */

    function test_MultiSigWalletCreation() public view {
        // Verify MultiSig Wallet creation
        assertEq(multiSigFactory.getWalletCount(), 2, "Incorrect number of wallets created");

        // Check owner configurations
        address[] memory deploymentOwners = _getWalletOwners(address(deploymentMultiSig));
        assertEq(deploymentOwners.length, 3, "Incorrect number of owners for deployment MultiSig");

        assertTrue(_addressInArray(owner1, deploymentOwners), "Owner1 not in MultiSig");
        assertTrue(_addressInArray(owner2, deploymentOwners), "Owner2 not in MultiSig");
        assertTrue(_addressInArray(owner3, deploymentOwners), "Owner3 not in MultiSig");
    }

    function test_TimelockControllerSetup() public view {
        // Verify Timelock Controller configuration
        assertEq(timelockController.getMinDelay(), TIMELOCK_DELAY, "Incorrect timelock delay");

        // Check proposer and executor roles
        assertTrue(
            timelockController.hasRole(timelockController.PROPOSER_ROLE(), address(deploymentMultiSig)),
            "Deployment MultiSig not set as proposer"
        );
        assertTrue(
            timelockController.hasRole(timelockController.EXECUTOR_ROLE(), address(deploymentMultiSig)),
            "Deployment MultiSig not set as executor"
        );
    }

    function test_MemerCoreOwnership() public view {
        // Verify MemerCore ownership
        assertEq(memerCore.owner(), address(timelockController), "Incorrect MemerCore ownership");

        // Verify initial supply
        assertEq(memerCore.totalSupply(), INITIAL_SUPPLY, "Incorrect initial supply");
    }

    function test_ProxyDeploymentAndInitialization() public {
        vm.startPrank(deployer);

        // Deploy MemerFeatures Implementation
        memerFeaturesImpl = new MemerFeatures();

        // Prepare Features Initialization Data
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), address(deploymentMultiSig));

        // Deploy Features Proxy
        featuresProxy =
            new TransparentUpgradeableProxy(address(memerFeaturesImpl), address(timelockController), featuresInitData);
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy MemerController Implementation
        memerControllerImpl = new MemerController();

        // Prepare Controller Initialization Data
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerCore), address(memerFeatures), address(deploymentMultiSig)
        );

        // Deploy Controller Proxy
        controllerProxy = new TransparentUpgradeableProxy(
            address(memerControllerImpl), address(timelockController), controllerInitData
        );
        memerController = MemerController(payable(address(controllerProxy)));

        vm.stopPrank();

        // Verify Proxy Deployments
        assertNotEq(
            address(memerFeatures), address(memerFeaturesImpl), "Features proxy not distinct from implementation"
        );
        assertNotEq(
            address(memerController), address(memerControllerImpl), "Controller proxy not distinct from implementation"
        );
    }

    /* Helper Functions */
    function _setupOwners() internal returns (address, address, address) {
        address localOwner1 = makeAddr("owner1");
        address localOwner2 = makeAddr("owner2");
        address localOwner3 = makeAddr("owner3");
        return (localOwner1, localOwner2, localOwner3);
    }

    function _getWalletOwners(address walletAddress) internal view returns (address[] memory) {
        MultiSigWallet wallet = MultiSigWallet(payable(walletAddress));
        address[] memory owners = new address[](3);

        for (uint256 i = 0; i < 3; i++) {
            owners[i] = wallet.getOwners()[i];
        }

        return owners;
    }

    function _addressInArray(address _address, address[] memory _array) internal pure returns (bool) {
        for (uint256 i = 0; i < _array.length; i++) {
            if (_array[i] == _address) {
                return true;
            }
        }
        return false;
    }
}
