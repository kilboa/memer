// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";

/**
 * @title MemerFeaturesTradingRules
 * @dev Test suite focusing on trading rules, daily limits, and tier progression
 *
 * Trading Rules Overview:
 * - Each tier has daily transfer limits and cooldown periods
 * - Users can progress to higher tiers based on their balance and activity
 * - Higher tiers get higher limits and shorter cooldowns
 * - System should encourage organic growth while preventing manipulation
 */
contract MemerFeaturesTest is Test {
    // Test Constants
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 constant DAY = 24 hours;

    // Tier Constants
    uint8 constant TIER_RETAIL = 0;
    uint8 constant TIER_VERIFIED = 1;
    uint8 constant TIER_INSTITUTIONAL = 2;
    bytes32 private constant _IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    struct Contracts {
        MemerCore memerCore;
        MemerFeatures memerFeatures; // The proxied instance we interact with
        address featuresImplementation; // Store just theof  address of implementatio
        TransparentUpgradeableProxy featuresProxy;
        MemerController memerController;
        TransparentUpgradeableProxy controllerProxy;
    }

    Contracts private contracts;

    struct TestAddresses {
        address owner;
        address user1;
        address user2;
        address user3;
        address charityVault;
    }

    TestAddresses private addresses;

    struct WalletActivitySnapshot {
        int256 burst;
        uint256 burstTime;
        int256 daily;
        uint256 dailyTime;
        uint8 tier;
        uint256 evalTime;
    }

    // Events to test
    event WalletTierChanged(address indexed wallet, uint8 previousTier, uint8 newTier, string reason);
    event DailyLimitExceeded(address indexed wallet, uint256 attempted, uint256 limit);
    event InitialTokenDistribution(address indexed wallet, uint256 amount, uint256 totalAmount);

    function setUp() public {
        // Create test addresses
        addresses.owner = makeAddr("owner");
        addresses.user1 = makeAddr("owner1");
        addresses.user2 = makeAddr("owner2");
        addresses.user3 = makeAddr("owner3");
        addresses.charityVault = makeAddr("charityVault");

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

        // Add this to setUp() right before the transfers
        console.log("\nPre-transfer state:");
        console.log("Owner balance:", contracts.memerCore.balanceOf(addresses.owner));
        console.log("Owner whitelisted:", contracts.memerFeatures.whitelist(addresses.owner));
        console.log("Trading enabled:", contracts.memerFeatures.isTradingEnabled());
        console.log("Controller initialized:", address(contracts.memerCore.controller()) != address(0));

        // Initial token distribution
        assertTrue(contracts.memerCore.transfer(addresses.user1, 600_000 * 1e18), "Transfer to user1 failed"); // Retail tier
        assertTrue(contracts.memerCore.transfer(addresses.user2, 1_100_000 * 1e18), "Transfer to user2 failed"); // Verified tier
        assertTrue(contracts.memerCore.transfer(addresses.user3, 5_100_000 * 1e18), "Transfer to user3 failed"); // Institutional tier

        // Remove traders from whitelist (keep owner whitelisted)
        _removeFromWhitelist(addresses.user1);
        _removeFromWhitelist(addresses.user2);
        _removeFromWhitelist(addresses.user3);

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

    // Helper function to get activity as a struct
    function _getActivitySnapshot(
        address /* wallet */
    )
        internal
        pure
        returns (WalletActivitySnapshot memory)
    {
        // Return mock data since this test doesn't have USD Tier Manager set up
        // In a real implementation, wallet parameter would be used to get actual activity data
        return WalletActivitySnapshot({burst: 0, burstTime: 0, daily: 0, dailyTime: 0, tier: 0, evalTime: 0});
    }

    /* Trading Tests */
    function testTradingEnabled() public view {
        // Trading is already enabled from setUp()
        assertTrue(contracts.memerFeatures.isTradingEnabled(), "Trading should be enabled");

        // You could test disabling trading here if you add a disableTrading function
    }

    /* Whitelist Tests */
    function testWhitelistManagement() public {
        vm.startPrank(addresses.owner);

        // First verify tier governance is properly initialized
        uint8 maxTiers = contracts.memerFeatures.getMaxTiers();
        assertEq(maxTiers, 3, "Max tiers should be initialized to 3");

        // Test whitelist operations
        address[] memory whitelistAddresses = new address[](1);
        whitelistAddresses[0] = addresses.user1;

        contracts.memerFeatures.whitelistAddresses(whitelistAddresses, true);
        assertTrue(contracts.memerFeatures.whitelist(addresses.user1), "Address should be whitelisted");

        vm.stopPrank();
    }

    function testBatchWhitelistOperations() public {
        address[] memory batchAddresses = new address[](3);
        batchAddresses[0] = makeAddr("batch1");
        batchAddresses[1] = makeAddr("batch2");
        batchAddresses[2] = makeAddr("batch3");

        vm.startPrank(addresses.owner);

        // Note: getUserTier is now in USD Tier Manager, but this test doesn't have it set up
        // For this test, we'll skip the tier checks since they require USD Tier Manager setup

        contracts.memerFeatures.whitelistAddresses(batchAddresses, true);

        // Verify all addresses were whitelisted
        for (uint256 i = 0; i < batchAddresses.length; i++) {
            assertTrue(contracts.memerFeatures.whitelist(batchAddresses[i]));
            // Skip tier check since it requires USD Tier Manager setup
        }
        vm.stopPrank();
    }

    /* Upgrade Tests */
    function testContractUpgrade() public {
        vm.startPrank(addresses.owner);

        // 1. First verify trading is enabled from setup
        assertTrue(contracts.memerFeatures.isTradingEnabled(), "Trading should start enabled");

        // 2. Disable trading before upgrade (safety first)
        contracts.memerFeatures.disableTrading(); // Note: We'd need to add this function
        assertFalse(contracts.memerFeatures.isTradingEnabled(), "Trading should be disabled pre-upgrade");

        // 3. Record important state to verify after upgrade
        uint256 priorTotalConfigured = contracts.memerFeatures.getTotalConfiguredAllocation();
        // Note: getUserTier is now in USD Tier Manager, skip tier check for this test
        MemerFeatures.TransferLimits memory oldLimits = contracts.memerFeatures.transferLimits();

        // 4. Deploy and perform upgrade
        MemerFeatures newImplementation = new MemerFeatures();
        MemerFeatures proxyFeatures = MemerFeatures(payable(address(contracts.featuresProxy)));
        proxyFeatures.upgradeToAndCall(address(newImplementation), "");

        // 5. Verify implementation change
        address currentImplementation =
            address(uint160(uint256(vm.load(address(contracts.featuresProxy), _IMPLEMENTATION_SLOT))));
        assertEq(currentImplementation, address(newImplementation), "Implementation upgrade failed");

        // 6. Verify state preservation
        assertFalse(proxyFeatures.isTradingEnabled(), "Trading should remain disabled after upgrade");
        assertEq(proxyFeatures.getTotalConfiguredAllocation(), priorTotalConfigured, "Configured allocation changed");
        // Skip tier check since it requires USD Tier Manager setup

        // 7. Verify transfer limits maintained
        MemerFeatures.TransferLimits memory newLimits = proxyFeatures.transferLimits();
        assertEq(newLimits.maxTransferAmount, oldLimits.maxTransferAmount, "Max transfer amount changed");
        assertEq(newLimits.maxWalletAmount, oldLimits.maxWalletAmount, "Max wallet amount changed");

        // 8. Re-enable trading and verify functionality
        proxyFeatures.enableTrading();
        assertTrue(proxyFeatures.isTradingEnabled(), "Trading should be re-enabled");

        vm.stopPrank();
    }

    function testProxyStorageInitialization() public {
        vm.startPrank(addresses.owner);

        // Verify core initialization steps
        assertEq(
            contracts.memerFeatures.getMemerCoreAddress(), address(contracts.memerCore), "Core token not set correctly"
        );
        assertEq(
            contracts.memerFeatures.getTotalConfiguredAllocation(), 0, "Initial configured allocation should be zero"
        );

        // Distribution wallet configuration test
        address distributionWallet = makeAddr("distributionWallet");
        bytes32 walletKey = keccak256("DISTRIBUTION_TEST");
        uint256 distributionAmount = 100_000 * 1e18;

        // Direct proxy call to configure wallet
        (bool success,) = address(contracts.featuresProxy)
            .call(
                abi.encodeWithSignature(
                    "configureDistributionWallet(bytes32,address,uint256,bool)",
                    walletKey,
                    distributionWallet,
                    distributionAmount,
                    true
                )
            );
        assertTrue(success, "Distribution wallet configuration should succeed");

        // Verify configuration persisted
        MemerFeatures.DistributionConfig memory distributionConfig =
            contracts.memerFeatures.getDistributionConfig(walletKey);
        assertEq(distributionConfig.wallet, distributionWallet, "Distribution wallet address mismatch");
        assertEq(distributionConfig.allocation, distributionAmount, "Distribution allocation mismatch");
        assertTrue(distributionConfig.configured, "Distribution wallet should be configured");

        vm.stopPrank();
    }

    function testProxyStorageConfiguration() public {
        vm.startPrank(addresses.owner);

        address distributionWallet = makeAddr("distributionWallet");
        bytes32 walletKey = keccak256("DISTRIBUTION_TEST");
        uint256 distributionAmount = 100_000 * 1e18;

        // Log initialization state
        console.log("=== Testing Distribution Configuration ===");
        console.log("Distribution Wallet:", distributionWallet);
        console.log("Distribution Amount:", distributionAmount);

        // Configure the wallet
        contracts.memerFeatures.configureDistributionWallet(walletKey, distributionWallet, distributionAmount, true);

        // Verify configuration
        MemerFeatures.DistributionConfig memory distributionConfig =
            contracts.memerFeatures.getDistributionConfig(walletKey);

        // Log retrieved configuration
        console.log("Retrieved Configuration:");
        console.log("  Wallet:", distributionConfig.wallet);
        console.log("  Allocation:", distributionConfig.allocation);
        console.log("  Configured:", distributionConfig.configured);
        console.log("  Distributed:", distributionConfig.distributed);

        // Assertions
        assertEq(distributionConfig.wallet, distributionWallet, "Wrong wallet address");
        assertEq(distributionConfig.allocation, distributionAmount, "Wrong allocation amount");
        assertTrue(distributionConfig.configured, "Config should be marked as configured");
        assertFalse(distributionConfig.distributed, "Should not be marked as distributed yet");

        vm.stopPrank();
    }

    function testInitialDistributeTokens() public {
        vm.startPrank(addresses.owner);

        address distributionWallet = makeAddr("distributionWallet");
        bytes32 walletKey = keccak256("DISTRIBUTION_TEST");
        uint256 distributionAmount = 100_000 * 1e18;

        // Configure wallet with one-time distribution flag
        contracts.memerFeatures
            .configureDistributionWallet(
                walletKey,
                distributionWallet,
                distributionAmount,
                true // One-time only
            );

        // Approve tokens
        contracts.memerCore.approve(address(contracts.memerFeatures), distributionAmount);

        // First distribution
        vm.expectEmit(true, true, true, true);
        emit InitialTokenDistribution(distributionWallet, distributionAmount, distributionAmount);
        contracts.memerFeatures.initialDistributeTokens(walletKey, distributionAmount);

        // Verify distribution
        assertEq(contracts.memerCore.balanceOf(distributionWallet), distributionAmount);

        // Attempt second distribution should revert with custom error
        vm.expectRevert(MemerFeatures.MemerFeatures__DistributionAlreadyComplete.selector);
        contracts.memerFeatures.initialDistributeTokens(walletKey, distributionAmount);

        vm.stopPrank();
    }

    // Additional test for unauthorized distribution attempts
    function testUnauthorizedDistribution() public {
        address distributionWallet = makeAddr("distributionWallet");
        bytes32 walletKey = keccak256("UNAUTHORIZED_TEST");
        uint256 distributionAmount = 1_000_000 * 1e18;

        // Non-owner tries to configure wallet
        vm.prank(addresses.user1);
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", addresses.user1));
        contracts.memerFeatures.configureDistributionWallet(walletKey, distributionWallet, distributionAmount, true);

        // Non-owner tries to distribute
        vm.prank(addresses.user1);
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", addresses.user1));
        contracts.memerFeatures.initialDistributeTokens(walletKey, distributionAmount);
    }

    function testAirdropTokens() public {
        // Setup recipients and amounts
        address[] memory recipients = new address[](3);
        recipients[0] = makeAddr("recipient1");
        recipients[1] = makeAddr("recipient2");
        recipients[2] = makeAddr("recipient3");

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 * 1e18;
        amounts[1] = 200 * 1e18;
        amounts[2] = 300 * 1e18;

        vm.startPrank(addresses.owner);

        // Calculate total airdrop amount
        uint256 totalAirdropAmount = amounts[0] + amounts[1] + amounts[2];

        // Approve the MemerFeatures contract to spend tokens on behalf of the owner
        contracts.memerCore.approve(address(contracts.memerFeatures), totalAirdropAmount);

        // Perform airdrop
        contracts.memerFeatures.airdrop(recipients, amounts);

        // Verify balances
        assertEq(contracts.memerCore.balanceOf(recipients[0]), amounts[0]);
        assertEq(contracts.memerCore.balanceOf(recipients[1]), amounts[1]);
        assertEq(contracts.memerCore.balanceOf(recipients[2]), amounts[2]);

        vm.stopPrank();
    }

    /* Transfer Limit Management */
    function testMaxTransferAmountProgression() public {
        vm.startPrank(addresses.owner);

        // Set up different initial and final amounts
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: INITIAL_SUPPLY / 200, // Start at 0.5%
            maxWalletAmount: INITIAL_SUPPLY / 100, // Keep at 1%
            maxTransferAmountInitial: INITIAL_SUPPLY / 200, // 0.5%
            maxTransferAmountFinal: INITIAL_SUPPLY / 100, // Grow to 1%
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        contracts.memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Test initial amount at launch
        uint256 initialAmount = contracts.memerFeatures.getCurrentMaxTransferAmount();
        assertEq(initialAmount, testLimits.maxTransferAmountInitial);

        // Since LAUNCH_PHASE_DURATION is 1 second, after any time > 1 second,
        // the amount should immediately jump to the final value
        vm.warp(block.timestamp + 2); // Advance by 2 seconds (> 1 second launch phase)
        uint256 finalAmount = contracts.memerFeatures.getCurrentMaxTransferAmount();
        assertEq(
            finalAmount, testLimits.maxTransferAmountFinal, "Should immediately jump to final amount after launch phase"
        );

        vm.stopPrank();
    }

    function testTransferLimitGrowthOverTime() public {
        vm.startPrank(addresses.owner);

        // First, set up different initial and final amounts
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: INITIAL_SUPPLY / 200, // Start at 0.5%
            maxWalletAmount: INITIAL_SUPPLY / 100, // Keep at 1%
            maxTransferAmountInitial: INITIAL_SUPPLY / 200, // 0.5%
            maxTransferAmountFinal: INITIAL_SUPPLY / 100, // Grow to 1%
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        contracts.memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Get initial max transfer amount using automatic calculation
        uint256 initialAmount = contracts.memerFeatures.getCurrentMaxTransferAmount();

        // Advance time by growth interval
        vm.warp(block.timestamp + contracts.memerFeatures.transferLimits().transferAmountGrowthInterval + 1);

        // Get new amount using automatic calculation (no manual progression needed)
        uint256 newAmount = contracts.memerFeatures.getCurrentMaxTransferAmount();

        // Verify amount increased automatically
        assertTrue(newAmount > initialAmount);
        assertTrue(newAmount <= contracts.memerFeatures.transferLimits().maxTransferAmountFinal);

        vm.stopPrank();
    }

    function testAutomaticTransferLimitProgression() public {
        vm.startPrank(addresses.owner);

        // Set up test limits with different initial and final amounts
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: INITIAL_SUPPLY / 200, // Start at 0.5%
            maxWalletAmount: INITIAL_SUPPLY / 100, // Keep at 1%
            maxTransferAmountInitial: INITIAL_SUPPLY / 200, // 0.5%
            maxTransferAmountFinal: INITIAL_SUPPLY / 100, // Grow to 1%
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        contracts.memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Test that progression works immediately without any manual calls
        uint256 amount1 = contracts.memerFeatures.getCurrentMaxTransferAmount();

        // Advance time slightly and verify smooth progression
        vm.warp(block.timestamp + 30 minutes);
        uint256 amount2 = contracts.memerFeatures.getCurrentMaxTransferAmount();

        // Verify continuous progression
        assertTrue(amount2 > amount1, "Amount should increase automatically over time");

        // Test that legacy function still works (returns current amount)
        uint256 legacyAmount = contracts.memerFeatures.progressMaxTransferAmount();
        assertEq(legacyAmount, amount2, "Legacy function should return current automatic amount");

        vm.stopPrank();
    }

    /* Recovery Mechanisms */
    function testERC20Recovery() public {
        // Deploy a different test token (not MEMER)
        MockERC20 testToken = new MockERC20();

        vm.startPrank(addresses.owner);

        // Mint some test tokens
        testToken.mint(addresses.owner, 1000 * 1e18);

        // Accidentally send them to the features contract
        assertTrue(testToken.transfer(address(contracts.memerFeatures), 1000 * 1e18), "Test token transfer failed");

        // Record balances before recovery
        uint256 preRecoveryBalance = testToken.balanceOf(addresses.owner);

        // Perform recovery of the test token (this should work)
        contracts.memerFeatures.recoverERC20(address(testToken), 1000 * 1e18);

        // Verify recovery
        assertEq(testToken.balanceOf(addresses.owner), preRecoveryBalance + 1000 * 1e18);
        assertEq(testToken.balanceOf(address(contracts.memerFeatures)), 0);

        vm.stopPrank();
    }

    function test_RevertWhen_RecoverMemerToken() public {
        vm.startPrank(addresses.owner);

        vm.expectRevert(MemerFeatures.MemerFeatures__CannotRecoverOwnTokens.selector);
        contracts.memerFeatures.recoverERC20(address(contracts.memerCore), 100 * 1e18);

        vm.stopPrank();
    }

    function testFuzz_RecoveryMechanisms(uint256 amount) public {
        vm.assume(amount > 0 && amount <= INITIAL_SUPPLY);

        vm.startPrank(addresses.owner);

        // Test ETH recovery
        vm.deal(address(contracts.memerFeatures), amount);
        uint256 initialBalance = addresses.owner.balance;

        contracts.memerFeatures.withdrawETH();
        assertEq(address(contracts.memerFeatures).balance, 0, "ETH recovery failed");
        assertEq(addresses.owner.balance, initialBalance + amount, "ETH recovery amount incorrect");

        vm.stopPrank();
    }
}
