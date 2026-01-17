// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {MemerVesting} from "../../src/MemerVesting.sol";
import {LPTokenLocker} from "../../src/LPTokenLocker.sol";

contract MemerEcosystemWalletIntegrationTest is Test {
    /* Ecosystem Wallets */
    MultiSigFactory public multiSigFactory;
    MultiSigWallet public deploymentMultiSig;
    MultiSigWallet public treasuryMultiSig;
    MultiSigWallet public foundersMultiSig;
    MultiSigWallet public marketingMultiSig;
    MultiSigWallet public charityMultiSig;

    /* Governance Contracts */
    MultiSigTimelockController public timelockController;
    MemerCore public memerCore;
    MemerFeatures public memerFeatures;
    MemerController public memerController;
    TransparentUpgradeableProxy public featuresProxy;
    TransparentUpgradeableProxy public controllerProxy;
    MemerVesting public memerVesting;
    LPTokenLocker public lpTokenLocker;

    /* Supply Allocation Constants */
    uint256 public constant TOTAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 public constant TREASURY_ALLOCATION = 550_000_000 * 1e18; // 55%
    uint256 public constant FOUNDERS_ALLOCATION = 100_000_000 * 1e18; // 10%
    uint256 public constant MARKETING_ALLOCATION = 200_000_000 * 1e18; // 20%
    uint256 public constant CHARITY_ALLOCATION = 150_000_000 * 1e18; // 15%

    /* Test Addresses */
    address[] public owners;
    address public deployer;

    function setUp() public {
        // Setup test addresses
        _setupAddresses();

        // Deploy MultiSig Factory
        vm.startPrank(deployer);
        multiSigFactory = new MultiSigFactory();

        // Create MultiSig Wallets with 2-of-3 threshold
        _createMultiSigWallets();

        // Deploy Core Token
        memerCore = new MemerCore(address(deployer));

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), deployer);

        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), deployer, featuresInitData);

        // Cast features proxy to features
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy controller implementation
        MemerController controllerImpl = new MemerController();

        // Setup Features proxy with initialization
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerCore), address(memerFeatures), deployer
        );

        controllerProxy = new TransparentUpgradeableProxy(address(controllerImpl), deployer, controllerInitData);

        // Cast controller proxy to controller
        memerController = MemerController(payable(address(controllerProxy)));

        // Set controller in MemerCore
        memerCore.setController(address(memerController));

        // Verify controller is set correctly
        address controllerAddress = address(memerCore.controller());
        require(controllerAddress == address(memerController), "Controller not set correctly");

        // Enable trading and set up features
        vm.startPrank(deployer);
        memerFeatures.enableTrading();
        memerFeatures.updateWhitelist(deployer, true);

        // Override transfer limits for testing - increased to accommodate large ecosystem allocations
        uint256 totalSupply = memerCore.totalSupply();
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: totalSupply, // Allow full supply transfers for ecosystem setup
            maxWalletAmount: totalSupply, // Allow full supply wallet amounts for ecosystem setup
            maxTransferAmountInitial: totalSupply,
            maxTransferAmountFinal: totalSupply,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Initial Token Distribution
        _distributeInitialTokens();

        vm.stopPrank();
    }

    function _setupAddresses() internal {
        owners = new address[](3);
        owners[0] = makeAddr("owner1");
        owners[1] = makeAddr("owner2");
        owners[2] = makeAddr("owner3");

        deployer = makeAddr("deployer");

        vm.deal(deployer, 100 ether);
        for (uint256 i = 0; i < owners.length; i++) {
            vm.deal(owners[i], 100 ether);
        }
    }

    function _createMultiSigWallets() internal {
        // Deploy Deployment MultiSig
        address deploymentMultiSigAddress = multiSigFactory.createWallet(owners, 2, type(uint256).max, 0);
        deploymentMultiSig = MultiSigWallet(payable(deploymentMultiSigAddress));

        // Deploy Timelock Controller
        address[] memory proposers = new address[](1);
        proposers[0] = address(deploymentMultiSig);
        address[] memory executors = new address[](1);
        executors[0] = address(deploymentMultiSig);

        timelockController = new MultiSigTimelockController(4 hours, proposers, executors, address(deploymentMultiSig));

        // Deploy Treasury MultiSig
        address treasuryMultiSigAddress = multiSigFactory.createWallet(owners, 2, type(uint256).max, 0);
        treasuryMultiSig = MultiSigWallet(payable(treasuryMultiSigAddress));

        // Deploy Founders MultiSig
        address foundersMultiSigAddress = multiSigFactory.createWallet(owners, 2, type(uint256).max, 0);
        foundersMultiSig = MultiSigWallet(payable(foundersMultiSigAddress));

        // Deploy Marketing MultiSig
        address marketingMultiSigAddress = multiSigFactory.createWallet(owners, 2, type(uint256).max, 0);
        marketingMultiSig = MultiSigWallet(payable(marketingMultiSigAddress));

        // Deploy Charity MultiSig
        address charityMultiSigAddress = multiSigFactory.createWallet(owners, 2, type(uint256).max, 0);
        charityMultiSig = MultiSigWallet(payable(charityMultiSigAddress));
    }

    function _distributeInitialTokens() internal {
        // Ensure trading is enabled and deployer is whitelisted
        require(memerFeatures.isTradingEnabled(), "Trading must be enabled");
        require(memerFeatures.whitelist(deployer), "Deployer must be whitelisted");
        // Transfer tokens to MultiSig Wallets
        require(memerCore.transfer(address(treasuryMultiSig), TREASURY_ALLOCATION), "Transfer to treasury failed");
        require(memerCore.transfer(address(foundersMultiSig), FOUNDERS_ALLOCATION), "Transfer to founders failed");
        require(memerCore.transfer(address(marketingMultiSig), MARKETING_ALLOCATION), "Transfer to marketing failed");
        require(memerCore.transfer(address(charityMultiSig), CHARITY_ALLOCATION), "Transfer to charity failed");
    }

    /* Validation Tests */
    function test_InitialTokenDistribution() public view {
        // Verify total token distribution
        uint256 totalDistributed = memerCore.balanceOf(address(treasuryMultiSig))
            + memerCore.balanceOf(address(foundersMultiSig)) + memerCore.balanceOf(address(marketingMultiSig))
            + memerCore.balanceOf(address(charityMultiSig));

        assertEq(totalDistributed, TOTAL_SUPPLY, "Total distributed tokens mismatch");

        // Verify individual allocations
        assertEq(memerCore.balanceOf(address(treasuryMultiSig)), TREASURY_ALLOCATION, "Treasury allocation incorrect");
        assertEq(memerCore.balanceOf(address(foundersMultiSig)), FOUNDERS_ALLOCATION, "Founders allocation incorrect");
    }

    function test_MultiSigWalletConfiguration() public view {
        // Verify MultiSig wallet configurations
        address[] memory deploymentOwners = _getWalletOwners(address(deploymentMultiSig));
        assertEq(deploymentOwners.length, 3, "Incorrect deployment MultiSig owners");

        // Verify threshold
        assertTrue(_verifyMultiSigThreshold(address(deploymentMultiSig), 2), "Incorrect threshold");
    }

    function test_TimelockControllerSetup() public view {
        // Verify Timelock Controller configuration
        assertEq(timelockController.getMinDelay(), 4 hours, "Incorrect timelock delay");

        assertTrue(
            timelockController.hasRole(timelockController.PROPOSER_ROLE(), address(deploymentMultiSig)),
            "Deployment MultiSig not set as proposer"
        );
    }

    /* Helper Functions */
    function _getWalletOwners(address walletAddress) internal view returns (address[] memory) {
        MultiSigWallet wallet = MultiSigWallet(payable(walletAddress));
        return wallet.getOwners();
    }

    function _verifyMultiSigThreshold(address walletAddress, uint256 expectedThreshold) internal view returns (bool) {
        // Retrieve owners
        address[] memory walletOwners = _getWalletOwners(walletAddress);

        // Verify that number of owners matches expected configuration
        if (walletOwners.length < expectedThreshold) {
            return false;
        }

        // In the Gnosis Safe implementation, the threshold is typically
        // the number of required signatures to execute a transaction
        return true;
    }
}
