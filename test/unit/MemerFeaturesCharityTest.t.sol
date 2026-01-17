// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
// import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";
// import {MockERC20} from "../mocks/MockERC20.sol";
import {MemerController} from "../../src/MemerController.sol";

contract MemerFeaturesTierTest is Test {
    // Test constants
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    // uint256 constant TIER_THRESHOLD_RETAIL = 100_000 * 1e18;
    uint256 constant TIER_THRESHOLD_VERIFIED = 1_000_000 * 1e18;
    uint8 constant TIER_RETAIL = 0;
    uint8 constant TIER_VERIFIED = 1;
    uint8 constant TIER_INSTITUTIONAL = 2;
    bytes32 private constant _IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    struct TestAddresses {
        address owner;
        address user1;
        address user2;
        address user3;
        address charityVault;
        address nonConfiguredWallet;
    }

    struct Contracts {
        MemerCore memerCore;
        MemerFeatures memerFeatures;
        address featuresImplementation;
        TransparentUpgradeableProxy featuresProxy;
        MemerController memerController;
        TransparentUpgradeableProxy controllerProxy;
    }

    struct TokenConfig {
        uint256 initialSupply;
        uint256 tierThreshold;
        uint256 userAmount;
    }

    // Replace individual state variables with structs
    TestAddresses private addresses;
    Contracts private contracts;
    TokenConfig private config;

    // Events to test
    event WalletTierChanged(address indexed wallet, uint8 previousTier, uint8 newTier, string reason);
    event TierParametersUpdated(uint8 tier, uint256 maxTransfer, uint256 maxDaily, uint256 maxBalance);
    event CharityEnabled(bool enabled);
    event CharityVaultSet(address indexed vault);
    event CharityFeeUpdated(uint256 newFee);
    event TradingEnabled();
    event WhitelistUpdated(address indexed account, bool isWhitelisted);

    function setUp() public {
        // Initialize addresses
        addresses = TestAddresses({
            owner: makeAddr("owner"),
            user1: makeAddr("user1"),
            user2: makeAddr("user2"),
            user3: makeAddr("user3"),
            charityVault: makeAddr("charityVault"),
            nonConfiguredWallet: makeAddr("nonConfiguredWallet")
        });

        vm.startPrank(addresses.owner);

        // Deploy core contracts
        contracts.memerCore = new MemerCore(addresses.owner);

        console.log("Controller Address:", address(contracts.memerController));
        console.log("Controller in Core:", address(contracts.memerCore.controller()));

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(contracts.memerCore), addresses.owner);

        contracts.featuresProxy =
            new TransparentUpgradeableProxy(address(featuresImpl), addresses.owner, featuresInitData);

        // Cast features proxy to features
        contracts.memerFeatures = MemerFeatures(payable(address(contracts.featuresProxy)));

        // Deploy controller implementation
        MemerController controllerImpl = new MemerController();

        // Whitelist owner for initial distribution
        contracts.memerFeatures.updateWhitelist(addresses.owner, true);

        // Setup Features proxy with initialization
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector,
            address(contracts.memerCore),
            address(contracts.memerFeatures),
            addresses.owner
        );

        contracts.controllerProxy =
            new TransparentUpgradeableProxy(address(controllerImpl), addresses.owner, controllerInitData);

        // Cast features proxy to features
        contracts.memerController = MemerController(payable(address(contracts.controllerProxy)));

        // After setting up contracts
        contracts.memerCore.setController(address(contracts.memerController));

        // Verify controller is set correctly
        address controllerAddress = address(contracts.memerCore.controller());
        console.log("Controller Address in MemerCore:", controllerAddress);
        console.log("Expected Controller Address:", address(contracts.memerController));
        require(controllerAddress == address(contracts.memerController), "Controller not set correctly");

        // In setUp()
        console.log("MemerFeatures Implementation:", address(featuresImpl));
        console.log("MemerFeatures Proxy:", address(contracts.featuresProxy));
        console.log("MemerFeatures in Controller:", address(contracts.memerController.getMemerFeatures()));

        // Override transfer limits for testing
        uint256 totalSupply = contracts.memerCore.totalSupply();
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: totalSupply / 100, // 1% of total supply
            maxWalletAmount: totalSupply / 100,
            maxTransferAmountInitial: totalSupply / 100,
            maxTransferAmountFinal: totalSupply / 100,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        contracts.memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Enable trading
        contracts.memerFeatures.enableTrading();
        console.log("Trading Enabled:", contracts.memerFeatures.isTradingEnabled());

        // Temporarily whitelist all traders for setup
        _whitelistForTest(addresses.owner);
        _whitelistForTest(addresses.user1);
        _whitelistForTest(addresses.user2);
        _whitelistForTest(addresses.user3);
        _whitelistForTest(addresses.charityVault);
        _whitelistForTest(addresses.nonConfiguredWallet);

        // Add this to setUp() right before the transfers
        console.log("\nPre-transfer state:");
        console.log("Owner balance:", contracts.memerCore.balanceOf(addresses.owner));
        console.log("Owner whitelisted:", contracts.memerFeatures.whitelist(addresses.owner));
        console.log("Trading enabled:", contracts.memerFeatures.isTradingEnabled());
        console.log("Controller initialized:", address(contracts.memerCore.controller()) != address(0));

        // Initial token distribution
        require(contracts.memerCore.transfer(addresses.user1, 600_000 * 1e18), "Transfer to user1 failed"); // Retail tier
        require(contracts.memerCore.transfer(addresses.user2, 1_100_000 * 1e18), "Transfer to user2 failed"); // Verified tier
        require(contracts.memerCore.transfer(addresses.user3, 5_100_000 * 1e18), "Transfer to user3 failed"); // Institutional tier

        // Remove traders from whitelist (keep owner whitelisted)
        _removeFromWhitelist(addresses.user1);
        _removeFromWhitelist(addresses.user2);
        _removeFromWhitelist(addresses.user3);
        _removeFromWhitelist(addresses.nonConfiguredWallet);

        // Evaluate tiers for all traders
        contracts.memerFeatures.evaluateWalletTier(addresses.user1);
        contracts.memerFeatures.evaluateWalletTier(addresses.user2);
        contracts.memerFeatures.evaluateWalletTier(addresses.user3);

        vm.stopPrank();
    }

    function _whitelistForTest(address account) internal {
        address[] memory toWhitelist = new address[](1);
        toWhitelist[0] = account;
        contracts.memerFeatures.whitelistAddresses(toWhitelist, true);
    }

    function _removeFromWhitelist(address account) internal {
        address[] memory toRemove = new address[](1);
        toRemove[0] = account;
        contracts.memerFeatures.whitelistAddresses(toRemove, false);
    }

    /* Charity System Tests */
    function testCharityFeatures() public {
        vm.startPrank(addresses.owner);

        // Enable charity
        contracts.memerFeatures.toggleCharity(true);
        assertTrue(contracts.memerFeatures.isCharityEnabled(), "Charity should be enabled");

        // Set a mock charity vault (required for isCharitySystemActive())
        address mockCharityVault = makeAddr("mockCharityVault");
        vm.mockCall(mockCharityVault, abi.encodeWithSignature("isCharityPaused()"), abi.encode(false));
        contracts.memerFeatures.setCharityVault(mockCharityVault);

        // Set charity fee
        uint256 newFee = 100; // 1%
        contracts.memerFeatures.setCharityFee(newFee);

        // Calculate charity fee
        uint256 transferAmount = 1000 * 1e18;
        uint256 expectedFee = (transferAmount * newFee) / 10000;
        uint256 calculatedFee = contracts.memerFeatures.calculateCharityFee(transferAmount);

        assertEq(calculatedFee, expectedFee, "Incorrect charity fee calculation");

        vm.stopPrank();
    }

    function testCharitySystemFullFlow() public {
        vm.startPrank(addresses.owner);

        // Setup charity system
        contracts.memerFeatures.toggleCharity(true);
        contracts.memerFeatures.setCharityVault(addresses.charityVault);
        contracts.memerFeatures.setCharityFee(500); // 5%

        // Mock charity vault behavior
        vm.mockCall(addresses.charityVault, abi.encodeWithSignature("isCharityPaused()"), abi.encode(false));

        // Test fee calculation with various amounts
        assertEq(contracts.memerFeatures.calculateCharityFee(1000 * 1e18), 50 * 1e18);
        assertEq(contracts.memerFeatures.calculateCharityFee(0), 0);

        // Test with charity system paused
        vm.mockCall(addresses.charityVault, abi.encodeWithSignature("isCharityPaused()"), abi.encode(true));
        assertEq(contracts.memerFeatures.calculateCharityFee(1000 * 1e18), 0);

        vm.stopPrank();
    }

    function testCompleteCharityFlow() public {
        vm.startPrank(addresses.owner);

        // Setup charity system
        address mockVault = makeAddr("charityVault");
        contracts.memerFeatures.toggleCharity(true);
        contracts.memerFeatures.setCharityVault(mockVault);
        contracts.memerFeatures.setCharityFee(500); // 5%

        // Mock vault functions
        vm.mockCall(mockVault, abi.encodeWithSignature("isCharityPaused()"), abi.encode(false));

        // Test fee calculations with various amounts
        uint256 testAmount = 1000 * 1e18;
        uint256 expectedFee = testAmount * 500 / 10000;

        // Test fee calculation
        assertEq(contracts.memerFeatures.calculateCharityFee(testAmount), expectedFee);

        // Test when charity is disabled
        contracts.memerFeatures.toggleCharity(false);
        assertEq(contracts.memerFeatures.calculateCharityFee(testAmount), 0);

        // Test when vault is paused
        contracts.memerFeatures.toggleCharity(true);
        vm.mockCall(mockVault, abi.encodeWithSignature("isCharityPaused()"), abi.encode(true));
        assertEq(contracts.memerFeatures.calculateCharityFee(testAmount), 0);

        vm.stopPrank();
    }
}
