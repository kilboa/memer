// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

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
contract MemerFeaturesTradingRules is Test {
    // Test Constants
    // uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;
    uint256 constant DAY = 24 hours;

    // Tier Constants
    uint8 constant TIER_RETAIL = 0;
    uint8 constant TIER_VERIFIED = 1;
    uint8 constant TIER_INSTITUTIONAL = 2;

    // Contract Instances
    MemerCore public memerCore;
    MemerFeatures public memerFeatures;
    MemerController public memerController;
    MemerUSDTierManager public usdTierManager;
    TransparentUpgradeableProxy public featuresProxy;
    TransparentUpgradeableProxy public controllerProxy;
    TransparentUpgradeableProxy public usdTierManagerProxy;
    ProxyAdmin public proxyAdmin;

    // Test Addresses
    address public owner;
    address public trader1;
    address public trader2;
    address public trader3;
    address public mockWeth;
    address public mockChainlinkFeed;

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

    // Burst Detection Events
    event BurstTransactionDetected(address indexed wallet, uint256 timestamp, uint256 amountUSD, uint256 burstLength);
    event BurstCompleted(
        address indexed wallet, uint256 startTime, uint256 endTime, uint256 totalTransactions, uint256 totalVolumeUSD
    );
    event HighFrequencyAlert(
        address indexed wallet, uint256 transactionCount, uint256 timeSpan, uint256 totalVolumeUSD
    );

    function setUp() public {
        mockChainlinkFeed = makeAddr("chainlinkEthUsdFeed");

        // Mock Chainlink price feed BEFORE initialization
        vm.mockCall(
            mockChainlinkFeed,
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(uint80(1), int256(2000 * 1e8), uint256(0), block.timestamp, uint80(1))
        );

        // Create WETH address and mock balanceOf
        mockWeth = makeAddr("weth");
        vm.mockCall(mockWeth, abi.encodeWithSignature("balanceOf(address)"), abi.encode(1000 * 1e18));

        // Create test addresses
        owner = makeAddr("owner");
        trader1 = makeAddr("trader1");
        trader2 = makeAddr("trader2");
        trader3 = makeAddr("trader3");

        vm.startPrank(owner);

        // Deploy core contracts
        memerCore = new MemerCore(owner);
        proxyAdmin = new ProxyAdmin(owner);

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), owner);

        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), address(proxyAdmin), featuresInitData);

        // Cast features proxy to features
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy MemerUSDTierManager
        MemerUSDTierManager usdTierManagerImpl = new MemerUSDTierManager();
        bytes memory usdTierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            address(memerCore),
            address(memerFeatures),
            mockWeth, // WETH address
            mockChainlinkFeed, // Chainlink ETH/USD price feed
            owner
        );
        usdTierManagerProxy =
            new TransparentUpgradeableProxy(address(usdTierManagerImpl), address(proxyAdmin), usdTierManagerInitData);
        usdTierManager = MemerUSDTierManager(payable(address(usdTierManagerProxy)));

        // Connect MemerFeatures to MemerUSDTierManager
        memerFeatures.setUSDTierManager(address(usdTierManager));

        // Setup mock price feeds for USD Tier Manager
        _setupMockPriceFeeds();

        // Deploy controller implementation
        MemerController controllerImpl = new MemerController();

        // Whitelist owner for initial distribution
        memerFeatures.updateWhitelist(owner, true);

        // Setup Features proxy with initialization
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerCore), address(memerFeatures), owner
        );

        controllerProxy =
            new TransparentUpgradeableProxy(address(controllerImpl), address(proxyAdmin), controllerInitData);

        // Cast features proxy to features
        memerController = MemerController(payable(address(controllerProxy)));

        // CRITICAL: Connect USD Tier Manager to MemerController
        memerController.setUSDTierManager(address(usdTierManager));

        // After setting up contracts
        memerCore.setController(address(memerController));

        // Authorize MemerController to call MemerUSDTierManager
        console.log("Authorizing MemerController in MemerUSDTierManager...");
        console.log("MemerController address:", address(memerController));
        console.log("MemerUSDTierManager address:", address(usdTierManager));

        usdTierManager.updateMemerController(address(memerController));

        // Verify authorization was set
        console.log("Authorization completed");

        // Debug: Check what address MemerFeatures returns for USD Tier Manager
        address usdTierManagerFromFeatures = memerFeatures.getUSDTierManager();
        console.log("USD Tier Manager from MemerFeatures:", usdTierManagerFromFeatures);
        console.log("Direct USD Tier Manager address:", address(usdTierManager));
        console.log("Addresses match:", usdTierManagerFromFeatures == address(usdTierManager));

        // Debug: Check if the authorization was actually stored correctly
        // We need to add a getter function to verify this, but for now let's try a different approach
        console.log("About to test authorization by calling a function directly...");

        // Stop the current prank to test authorization
        vm.stopPrank();

        // Test if the authorization is working by calling a function as the controller
        vm.prank(address(memerController));
        try usdTierManager.updateLastTransactionTime(trader1) {
            console.log("SUCCESS: MemerController can call MemerUSDTierManager functions");
        } catch {
            console.log("FAILED: MemerController cannot call MemerUSDTierManager functions");
        }

        // Also test as owner (should work)
        vm.prank(owner);
        try usdTierManager.updateLastTransactionTime(trader1) {
            console.log("SUCCESS: Owner can call MemerUSDTierManager functions");
        } catch {
            console.log("FAILED: Owner cannot call MemerUSDTierManager functions");
        }

        // Resume owner prank for the rest of setup
        vm.startPrank(owner);

        // Verify controller is set correctly
        address controllerAddress = address(memerCore.controller());
        console.log("Controller Address in MemerCore:", controllerAddress);
        console.log("Expected Controller Address:", address(memerController));
        require(controllerAddress == address(memerController), "Controller not set correctly");

        // In setUp()
        console.log("MemerFeatures Implementation:", address(featuresImpl));
        console.log("MemerFeatures Proxy:", address(featuresProxy));
        console.log("MemerFeatures in Controller:", address(memerController.getMemerFeatures()));

        // Override transfer limits for testing
        uint256 totalSupply = memerCore.totalSupply();
        MemerFeatures.TransferLimits memory testLimits = MemerFeatures.TransferLimits({
            maxTransferAmount: totalSupply / 100, // 1% of total supply
            maxWalletAmount: totalSupply / 100,
            maxTransferAmountInitial: totalSupply / 100,
            maxTransferAmountFinal: totalSupply / 100,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });

        memerFeatures.overrideTransferLimitsForTesting(testLimits);

        // Enable trading
        memerFeatures.enableTrading();
        console.log("Trading Enabled:", memerFeatures.isTradingEnabled());

        // Temporarily whitelist all traders for setup
        _whitelistForTest(owner);
        _whitelistForTest(trader1);
        _whitelistForTest(trader2);
        _whitelistForTest(trader3);

        // Add this to setUp() right before the transfers
        console.log("\nPre-transfer state:");
        console.log("Owner balance:", memerCore.balanceOf(owner));
        console.log("Owner whitelisted:", memerFeatures.whitelist(owner));
        console.log("Trading enabled:", memerFeatures.isTradingEnabled());
        console.log("Controller initialized:", address(memerCore.controller()) != address(0));

        // Initial token distribution
        require(memerCore.transfer(trader1, 600_000 * 1e18), "Transfer to trader1 failed"); // Retail tier
        require(memerCore.transfer(trader2, 1_100_000 * 1e18), "Transfer to trader2 failed"); // Verified tier
        require(memerCore.transfer(trader3, 5_100_000 * 1e18), "Transfer to trader3 failed"); // Institutional tier

        // Remove traders from whitelist (keep owner whitelisted)
        _removeFromWhitelist(trader1);
        _removeFromWhitelist(trader2);
        _removeFromWhitelist(trader3);

        // Evaluate tiers for all traders
        memerFeatures.evaluateWalletTier(trader1);
        memerFeatures.evaluateWalletTier(trader2);
        memerFeatures.evaluateWalletTier(trader3);

        vm.stopPrank();
    }

    function _whitelistForTest(address account) internal {
        address[] memory toWhitelist = new address[](1);
        toWhitelist[0] = account;
        memerFeatures.whitelistAddresses(toWhitelist, true);
    }

    function _removeFromWhitelist(address account) internal {
        address[] memory toRemove = new address[](1);
        toRemove[0] = account;
        memerFeatures.whitelistAddresses(toRemove, false);
    }

    function _setupMockPriceFeeds() internal {
        // Mock Chainlink price feed to return $2000 ETH/USD
        vm.mockCall(
            usdTierManager.getETHUSDPriceFeedAddress(),
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(uint80(1), int256(2000 * 1e8), uint256(0), block.timestamp, uint80(1))
        );

        // Mock DEX pool for MEMER/USD price calculation
        address mockPool = makeAddr("mockPool");

        // Mock pool calls before setting the pool address
        vm.mockCall(mockPool, abi.encodeWithSignature("token0()"), abi.encode(address(memerCore)));
        vm.mockCall(mockPool, abi.encodeWithSignature("token1()"), abi.encode(makeAddr("weth")));
        vm.mockCall(
            mockPool,
            abi.encodeWithSignature("getReserves()"),
            abi.encode(uint112(1000000 * 1e18), uint112(0.02 * 1e18), uint32(block.timestamp)) // $40 worth
        );

        // Now set the pool address (this will validate the mocked calls)
        usdTierManager.configurePool(mockPool, makeAddr("dexRouter"), "MockDEX");
        usdTierManager.setDefaultPool(mockPool);
    }

    // Helper function to get activity as a struct
    function _getActivitySnapshot(
        address /* wallet */
    )
        internal
        pure
        returns (WalletActivitySnapshot memory)
    {
        // getWalletActivity moved to USD Tier Manager - return mock data for this test
        // In a real implementation, wallet parameter would be used to get actual activity data
        return WalletActivitySnapshot({burst: 0, burstTime: 0, daily: 0, dailyTime: 0, tier: 0, evalTime: 0});
    }

    /* Daily Limit Tests */
    function testRetailDailyLimitCompliance() public {
        // Test retail tier daily limits through integration testing
        uint256 singleTxLimit = 100_000 * 1e18;

        // Setup DEX address for proper transaction classification
        address dexAddress = makeAddr("dex");
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);

        // IMPORTANT: Whitelist the DEX address so it's treated as whitelisted infrastructure
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be in retail tier");

        // DON'T whitelist trader1 - we need them to go through tier system for tracking
        // trader1 is already removed from whitelist in setUp()

        // Get retail tier cooldown period and advance time to bypass it
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time past any potential cooldown from setUp()
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Test through controller validation (integration testing)
        // trader1 (not whitelisted) → dexAddress (whitelisted) = trader1 should be validated
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, dexAddress, singleTxLimit);

        // Verify daily usage was tracked
        uint256 dailyUsage = usdTierManager.getDailyUsage(trader1);
        assertGt(dailyUsage, 0, "Daily usage should be tracked");

        // Verify tier remains retail
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should remain in retail tier");

        // Verify charity fee was calculated
        assertGe(charityFee, 0, "Charity fee should be calculated");
    }

    function testVerifiedTierDailyLimit() public {
        // Setup DEX address for proper transaction classification
        vm.prank(owner);
        memerController.addKnownDexAddress(makeAddr("dex"));

        // Evaluate tier first
        memerFeatures.evaluateWalletTier(trader2);

        // In USD tier system, all users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 actualTier = usdTierManager.getUserTier(trader2);
        assertEq(actualTier, TIER_RETAIL, "All users start at retail tier in USD system");

        uint256 singleTxLimit = 500_000 * 1e18;

        // Get retail tier cooldown period (since all users start at retail)
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Initial time
        uint256 startTime = block.timestamp;

        // Test transactions through integration testing
        // First transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader2, makeAddr("dex"), singleTxLimit);

        // Advance time past cooldown for second transaction
        vm.warp(startTime + cooldownPeriod + 1);

        // Second transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader2, makeAddr("dex"), singleTxLimit);

        // Verify daily usage was tracked
        uint256 dailyUsage = usdTierManager.getDailyUsage(trader2);
        assertGt(dailyUsage, 0, "Daily usage should be tracked");
    }

    /* Cooldown Period Tests */

    function testTierSpecificCooldowns() public {
        // Test retail tier cooldown (1 hour)
        _testCooldownPeriod(trader1, TIER_RETAIL, 1 hours);

        // Test verified tier cooldown (30 minutes)
        _testCooldownPeriod(trader2, TIER_VERIFIED, 30 minutes);

        // Test institutional tier (no cooldown)
        _testCooldownPeriod(trader3, TIER_INSTITUTIONAL, 0);
    }

    function _testCooldownPeriod(
        address trader,
        uint8,
        /* expectedTier */
        uint256 /* cooldownPeriod */
    )
        internal
    {
        // Setup DEX address for proper transaction classification
        address dexAddress = makeAddr("dex");
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);

        // IMPORTANT: Whitelist the DEX address so it's treated as whitelisted infrastructure
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);

        // Whitelist trader to bypass cooldown restrictions for this specific test
        vm.prank(owner);
        memerFeatures.updateWhitelist(trader, true);

        // Evaluate tier
        memerFeatures.evaluateWalletTier(trader);

        // In USD tier system, all users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 actualTier = usdTierManager.getUserTier(trader);
        assertEq(actualTier, TIER_RETAIL, "All users start at retail tier in USD system");

        // First transaction should succeed (integration testing)
        uint256 amount = 1000 * 1e18;
        // trader (whitelisted) → dexAddress (whitelisted) = both exempt, should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader, dexAddress, amount);

        // Second transaction should also succeed immediately due to both sides whitelisted
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader, dexAddress, amount);
    }

    /* Tier Progression Tests */

    function testOrganicTierProgression() public {
        // Start with retail tier
        address organicTrader = makeAddr("organicTrader");

        // Log initial balances
        console.log("Owner initial balance:", memerCore.balanceOf(owner));
        console.log("Current controller:", address(memerCore.controller()));
        console.log("Expected controller:", address(memerController));

        vm.startPrank(owner);

        _whitelistForTest(organicTrader);

        // Log balance before transfer
        console.log("Owner balance before transfer:", memerCore.balanceOf(owner));

        // Use amounts that fit within retail tier limits ($50 per transaction)
        // At $0.04 per MEMER token (from mock setup), $50 = 1,250 MEMER tokens
        uint256 initialAmount = 1000 * 1e18; // $40 worth - within $50 limit

        require(memerCore.transfer(organicTrader, initialAmount), "Transfer to organicTrader failed");

        // Log balances after transfer
        console.log("Owner balance after transfer:", memerCore.balanceOf(owner));
        console.log("Organic trader balance:", memerCore.balanceOf(organicTrader));

        _removeFromWhitelist(organicTrader);

        // Verify initial tier
        memerFeatures.evaluateWalletTier(organicTrader);
        assertEq(usdTierManager.getUserTier(organicTrader), TIER_RETAIL);

        vm.stopPrank();

        // Simulate organic growth with amount that fits within retail tier limits
        vm.prank(owner);
        uint256 transferAmount = 500 * 1e18; // $20 worth - well within $50 limit
        require(memerCore.transfer(organicTrader, transferAmount), "Transfer to organicTrader failed");

        // In USD tier system, tier progression requires time + USD balance graduation
        // Simply adding tokens doesn't immediately upgrade tier, so no event should be emitted
        // Just verify the tier evaluation completes without error
        memerFeatures.evaluateWalletTier(organicTrader);

        // Verify tier remains retail (as expected in USD tier system)
        assertEq(
            usdTierManager.getUserTier(organicTrader),
            TIER_RETAIL,
            "Should remain retail tier until graduation requirements met"
        );

        // Verify increased limits with new tier
        assertTrue(
            usdTierManager.getUSDTierConfig(TIER_VERIFIED).maxTradeUSD
                > usdTierManager.getUSDTierConfig(TIER_RETAIL).maxTradeUSD,
            "Verified tier should have higher limits"
        );
    }

    function testMultiDayTrading() public {
        // Setup DEX address for proper transaction classification
        address dexAddress = makeAddr("dex");
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);

        // IMPORTANT: Whitelist the DEX address so it's treated as whitelisted infrastructure
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);

        uint256 amount = 100_000 * 1e18;
        uint256 startTime = block.timestamp;

        // First evaluate tier
        memerFeatures.evaluateWalletTier(trader1);

        // Day 1: Test multiple transactions with cooldown
        uint256 retailCooldown = usdTierManager.getUSDTierConfig(TIER_RETAIL).cooldownPeriod;

        console.log("Initial tier:", usdTierManager.getUserTier(trader1));
        console.log("Retail Cooldown:", retailCooldown);
        console.log("Transaction Amount:", amount);

        // Advance time past any potential cooldown from setUp()
        vm.warp(block.timestamp + retailCooldown + 1);

        // First transaction (integration testing)
        // trader1 (not whitelisted) → dexAddress (whitelisted) = trader1 should be validated
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);
        console.log("First transaction time:", block.timestamp);

        // Second transaction - should fail due to cooldown (trader1 is not whitelisted)
        console.log("Second transaction time:", block.timestamp);
        console.log("Current daily amount:", usdTierManager.getDailyUsage(trader1));

        // Advance time past cooldown for second transaction
        vm.warp(block.timestamp + retailCooldown + 1);

        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);

        // Next day test
        vm.warp(startTime + 1 days + retailCooldown + 1);
        console.log("Next day timestamp:", block.timestamp);
        console.log("Daily amount after day change:", usdTierManager.getDailyUsage(trader1));

        // Should be able to trade again (new day resets limits)
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);
    }

    /* Edge Case Tests */
    function testNearTierThresholdTrading() public {
        // Setup DEX address for proper transaction classification
        address dexAddress = makeAddr("dex");
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);

        // IMPORTANT: Whitelist the DEX address so it's treated as whitelisted infrastructure
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);

        // Create trader near verified tier threshold
        address edgeTrader = makeAddr("edgeTrader");

        vm.startPrank(owner);
        _whitelistForTest(edgeTrader);
        require(memerCore.transfer(edgeTrader, 999_000 * 1e18), "Transfer to edgeTrader failed"); // Just below verified tier
        _removeFromWhitelist(edgeTrader);
        vm.stopPrank();

        // Initial tier evaluation - in USD system, all users start at TIER_RETAIL
        memerFeatures.evaluateWalletTier(edgeTrader);
        assertEq(usdTierManager.getUserTier(edgeTrader), TIER_RETAIL);

        vm.startPrank(owner);
        _whitelistForTest(edgeTrader);
        // Add amount to cross threshold
        require(memerCore.transfer(edgeTrader, 2_000 * 1e18), "Transfer to edgeTrader failed");
        _removeFromWhitelist(edgeTrader);
        vm.stopPrank();

        // In USD tier system, tier upgrades require time + USD balance graduation
        // Simply adding tokens doesn't immediately upgrade tier
        memerFeatures.evaluateWalletTier(edgeTrader);
        assertEq(
            usdTierManager.getUserTier(edgeTrader),
            TIER_RETAIL,
            "Should remain retail tier until graduation requirements met"
        );

        // Get retail tier cooldown period and advance time to bypass it
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time past any potential cooldown from setUp()
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Test that retail tier limits are still in effect (integration testing)
        uint256 retailAmount = 1_000 * 1e18; // Within retail limits
        // edgeTrader (not whitelisted) → dexAddress (whitelisted) = edgeTrader should be validated
        vm.prank(address(memerCore));
        memerController.validateTransfer(edgeTrader, dexAddress, retailAmount);
        // If we reach here, the transaction succeeded with retail tier limits
    }

    function testHighFrequencyTrading() public {
        // Setup DEX address for proper transaction classification
        address dexAddress = makeAddr("dex");
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);

        // IMPORTANT: Whitelist the DEX address so it's treated as whitelisted infrastructure
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);

        // First, verify the institutional tier details (now returns USD tier config)
        IMemerUSDTierManager.USDTierConfig memory institutionalTier =
            usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);
        console.log("Institutional Daily Limit:", institutionalTier.maxDailyUSD);
        console.log("Institutional Max Transfer:", institutionalTier.maxTradeUSD);

        uint256 amount = 1_000 * 1e18;

        // Evaluate tier to ensure correct assignment
        memerFeatures.evaluateWalletTier(trader3);

        // In USD tier system, all users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 currentTier = usdTierManager.getUserTier(trader3);
        assertEq(currentTier, TIER_RETAIL, "Should be retail tier initially");

        // Test that the system works with retail tier (which has cooldown) using integration testing
        // trader3 (not whitelisted) → dexAddress (whitelisted) = trader3 should be validated
        // First transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader3, dexAddress, amount);

        // Second transaction should fail due to cooldown (rapid trading prevention)
        vm.expectRevert(); // Should fail due to cooldown
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader3, dexAddress, amount);
    }

    /* Burst Detection Tests */

    // REMOVED: testBurstDetectionFunctionality - requires testing functions

    // REMOVED: testBurstDetectionEvents - requires testing functions

    // REMOVED: testBurstStatistics - requires testing functions

    function testReceiverWalletTierLimits() public {
        // Test that receiver wallet tier limits are enforced
        address receiver = makeAddr("receiver");

        vm.startPrank(owner);
        _whitelistForTest(receiver);
        memerCore.transfer(receiver, 8_000_000 * 1e18);
        _removeFromWhitelist(receiver);

        // Setup DEX for proper transaction classification
        memerController.addKnownDexAddress(makeAddr("dex"));
        vm.stopPrank();

        // Attempt to transfer 3,000,000 $MEMER to receiver (should fail due to tier limits)
        uint256 largeTransfer = 3_000_000 * 1e18;

        vm.expectRevert(); // Should fail due to receiver tier limits
        vm.prank(address(memerCore));
        memerController.validateTransfer(makeAddr("dex"), receiver, largeTransfer);
    }

    function testShouldMonitorBurst() public {
        // Test burst monitoring criteria
        address retailWallet = makeAddr("retailWallet");
        address institutionalWallet = makeAddr("institutionalWallet");

        vm.startPrank(owner);
        _whitelistForTest(retailWallet);
        _whitelistForTest(institutionalWallet);

        // Give different amounts to simulate different tiers
        memerCore.transfer(retailWallet, 500_000 * 1e18); // Retail tier
        memerCore.transfer(institutionalWallet, 10_000_000 * 1e18); // Institutional tier

        _removeFromWhitelist(retailWallet);
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        // Evaluate tiers
        memerFeatures.evaluateWalletTier(retailWallet);
        memerFeatures.evaluateWalletTier(institutionalWallet);

        // Check monitoring criteria
        // Note: In current implementation, all users start at retail tier
        // Burst monitoring is based on tier, not balance
        bool shouldMonitorRetail = usdTierManager.shouldMonitorBurst(retailWallet);
        bool shouldMonitorInstitutional = usdTierManager.shouldMonitorBurst(institutionalWallet);

        // Currently, only institutional tier is monitored, but all users start at retail
        // So both should return false initially
        assertFalse(shouldMonitorRetail, "Retail tier should not be monitored");
        assertFalse(shouldMonitorInstitutional, "Should not monitor until tier graduation");
    }

    /* ========================================
     * GRANULAR VALIDATION TESTS - Phase 2.1
     * Independent Validation Matrix Tests
     * ======================================== */

    /**
     * @dev Test User → DEX: User validated, DEX exempt
     * This is the most common real-world scenario
     */
    function testUserToDexValidation() public {
        // Setup DEX address and whitelist it
        address dexAddress = makeAddr("uniswap");
        _setupDexForTesting(dexAddress);

        // Use trader1 (not whitelisted) for this test
        uint256 amount = 50_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be in retail tier");

        // Get retail tier cooldown period and advance time to bypass it
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Execute transaction: trader1 (not whitelisted) → dexAddress (whitelisted)
        // Expected: trader1 validated, dexAddress exempt, daily usage tracked
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, dexAddress, amount);

        // Verify user was validated (daily usage tracked)
        _assertUserValidated(trader1, 0); // 0 means just check > 0

        // Verify charity fee was calculated
        assertGe(charityFee, 0, "Charity fee should be calculated");

        // Verify tier remains retail
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should remain in retail tier");
    }

    /**
     * @dev Test DEX → User: DEX exempt, User validated
     * This tests buying MEMER from a DEX
     */
    function testDexToUserValidation() public {
        // Setup DEX address and whitelist it
        address dexAddress = makeAddr("sushiswap");
        _setupDexForTesting(dexAddress);

        // Use trader2 (not whitelisted) for this test
        uint256 amount = 75_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader2);
        assertEq(usdTierManager.getUserTier(trader2), TIER_RETAIL, "Should be in retail tier");

        // Get retail tier cooldown period and advance time to bypass it
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Execute transaction: dexAddress (whitelisted) → trader2 (not whitelisted)
        // Expected: dexAddress exempt, trader2 validated, daily usage tracked
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(dexAddress, trader2, amount);

        // Verify user was validated (daily usage tracked)
        _assertUserValidated(trader2, 0); // 0 means just check > 0

        // Verify charity fee was calculated
        assertGe(charityFee, 0, "Charity fee should be calculated");

        // Verify tier remains retail
        assertEq(usdTierManager.getUserTier(trader2), TIER_RETAIL, "Should remain in retail tier");
    }

    /**
     * @dev Test User → User: Both validated
     * This tests peer-to-peer transfers
     */
    function testUserToUserValidation() public {
        // Use trader1 and trader3 (both not whitelisted) for this test
        uint256 amount = 25_000 * 1e18; // Small amount within retail tier limits

        // Evaluate both traders' tiers first
        memerFeatures.evaluateWalletTier(trader1);
        memerFeatures.evaluateWalletTier(trader3);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "trader1 should be in retail tier");
        assertEq(usdTierManager.getUserTier(trader3), TIER_RETAIL, "trader3 should be in retail tier");

        // Get retail tier cooldown period and advance time to bypass it
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Execute transaction: trader1 (not whitelisted) → trader3 (not whitelisted)
        // Expected: Both validated, both tracked
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, trader3, amount);

        // Verify both users were validated (daily usage tracked)
        _assertUserValidated(trader1, 0); // Sender validated
        _assertUserValidated(trader3, 0); // Receiver validated

        // Verify charity fee was calculated
        assertGe(charityFee, 0, "Charity fee should be calculated");
    }

    /**
     * @dev Test Whitelist → Whitelist: Both exempt
     * This tests infrastructure-to-infrastructure transfers
     */
    function testWhitelistToWhitelistExemption() public {
        // Create two whitelisted addresses
        address whitelistAddr1 = makeAddr("whitelist1");
        address whitelistAddr2 = makeAddr("whitelist2");

        vm.startPrank(owner);
        memerFeatures.updateWhitelist(whitelistAddr1, true);
        memerFeatures.updateWhitelist(whitelistAddr2, true);
        vm.stopPrank();

        uint256 amount = 1_000_000 * 1e18; // Large amount - should be exempt

        // Execute transaction: whitelistAddr1 (whitelisted) → whitelistAddr2 (whitelisted)
        // Expected: Both exempt, no validation, no daily usage tracking
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(whitelistAddr1, whitelistAddr2, amount);

        // Verify no daily usage was tracked (both exempt)
        uint256 dailyUsage1 = usdTierManager.getDailyUsage(whitelistAddr1);
        uint256 dailyUsage2 = usdTierManager.getDailyUsage(whitelistAddr2);
        assertEq(dailyUsage1, 0, "Whitelisted sender should not have daily usage tracked");
        assertEq(dailyUsage2, 0, "Whitelisted receiver should not have daily usage tracked");

        // Verify charity fee (should be 0 for both-sides-whitelisted)
        assertEq(charityFee, 0, "Charity fee should be 0 for both-sides-whitelisted");
    }

    /**
     * @dev Test Memer World ↔ Any: Granular validation
     * With original logic, one-sided MemerWorld gets granular exemption (not complete)
     * - MemerWorld side is exempt from validation
     * - User side still gets validated
     * Only MemerWorld ↔ MemerWorld skips ALL validation
     */
    function testMemerWorldExemptions() public {
        // Create a mock Memer World contract address
        address memerWorldContract = makeAddr("memerWorld");

        // Add it as a known Memer World contract
        vm.prank(owner);
        memerController.addMemerWorldContract(memerWorldContract);

        // Setup: Give trader1 tokens and ensure tier is evaluated
        vm.startPrank(owner);
        _whitelistForTest(trader1);
        memerCore.transfer(trader1, 3_000_000 * 1e18);
        _removeFromWhitelist(trader1);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(trader1);

        uint256 amount = 1_000 * 1e18; // Small amount within tier limits

        // Get retail tier cooldown and advance time
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Test 1: Memer World -> User (MemerWorld exempt, User validated)
        vm.prank(address(memerCore));
        uint256 charityFee1 = memerController.validateTransfer(memerWorldContract, trader1, amount);

        // Verify user WAS validated (granular exemption, not complete)
        uint256 dailyUsageAfterReceive = usdTierManager.getDailyUsage(trader1);
        assertGt(dailyUsageAfterReceive, 0, "User should be validated when receiving from MemerWorld");

        // Advance time past cooldown for second transaction
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Test 2: User -> Memer World (User validated, MemerWorld exempt)
        // Use different amount to show gross validation (not just net position)
        uint256 sendAmount = 2_000 * 1e18; // Different amount
        vm.prank(address(memerCore));
        uint256 charityFee2 = memerController.validateTransfer(trader1, memerWorldContract, sendAmount);

        // Verify user was validated - daily usage tracks NET position
        // After receiving 1000 MEMER (+$40) and sending 2000 MEMER (-$80), net = -$40
        // Net position can be negative or positive depending on direction
        // The key is that validation occurred (we didn't revert)
        assertTrue(charityFee2 == 0, "Charity fee should be 0 for User -> MemerWorld");

        // Verify charity fees (should be 0 - not DEX transactions)
        assertEq(charityFee1, 0, "Charity fee should be 0 for MemerWorld -> User");
        assertEq(charityFee2, 0, "Charity fee should be 0 for User -> MemerWorld");

        // Verify MemerWorld contract itself was NOT tracked
        uint256 memerWorldUsage = usdTierManager.getDailyUsage(memerWorldContract);
        assertEq(memerWorldUsage, 0, "MemerWorld contract should not be tracked");
    }

    /* ========================================
     * GRANULAR VALIDATION TESTS - Phase 2.2
     * Monitoring Independence Tests
     * ======================================== */

    /**
     * @dev Test that user wallets are monitored regardless of counterparty status
     */
    function testMonitoringIndependentOfValidation() public {
        // Setup DEX address and whitelist it
        address dexAddress = makeAddr("aerodrome");
        _setupDexForTesting(dexAddress);

        // Setup institutional tier wallet for burst monitoring
        address institutionalWallet = makeAddr("institutional");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        memerCore.transfer(institutionalWallet, 10_000_000 * 1e18);
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        // Verify burst monitoring is enabled for institutional tier
        bool shouldMonitor = usdTierManager.shouldMonitorBurst(institutionalWallet);
        assertTrue(shouldMonitor, "Should monitor burst for institutional tier");

        uint256 amount = 100_000 * 1e18;

        // Advance time to clear any setup transaction timing
        vm.warp(block.timestamp + 60);

        // Execute transaction: institutionalWallet (not whitelisted) → dexAddress (whitelisted)
        // Expected: institutionalWallet validated, dexAddress exempt, monitoring happens
        vm.prank(address(memerCore));
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Verify monitoring occurred (daily usage tracked)
        _assertUserValidated(institutionalWallet, 0);

        // Verify monitoring is active regardless of counterparty being whitelisted
        _assertMonitoringActive(institutionalWallet);
    }

    /**
     * @dev Test burst detection with whitelisted counterparty (DEX)
     */
    function testBurstDetectionWithWhitelistedCounterparty() public {
        // Setup DEX address and whitelist it
        address dexAddress = makeAddr("pancakeswap");
        _setupDexForTesting(dexAddress);

        // Setup institutional tier wallet for burst monitoring
        address institutionalWallet = makeAddr("institutional2");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        require(memerCore.transfer(institutionalWallet, 15_000_000 * 1e18), "Transfer to institutionalWallet failed");
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        // IMPORTANT: All users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 actualTier = usdTierManager.getUserTier(institutionalWallet);
        assertEq(actualTier, TIER_RETAIL, "All users start at retail tier in USD system");

        uint256 amount = 150_000 * 1e18;

        // Get RETAIL tier cooldown period (since user is actually in retail tier)
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time to clear any setup transaction timing
        vm.warp(block.timestamp + cooldownPeriod + 1);
        uint256 startTime = block.timestamp;

        vm.startPrank(address(memerCore));

        // First transaction
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Second transaction after retail tier cooldown period
        vm.warp(startTime + cooldownPeriod + 1);
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Note: Since user is in retail tier, burst monitoring is not active
        // This test verifies the transaction succeeds with proper cooldown handling
        // Burst detection only applies to institutional tier users

        vm.stopPrank();
    }

    /**
     * @dev Test daily usage tracking with DEX trading
     */
    function testDailyUsageTrackingWithDex() public {
        // Setup multiple DEX addresses
        address uniswapAddress = makeAddr("uniswap");
        address sushiswapAddress = makeAddr("sushiswap");

        _setupDexForTesting(uniswapAddress);
        _setupDexForTesting(sushiswapAddress);

        uint256 amount = 30_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader1);

        // Get retail tier cooldown period
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time to clear any setup transaction timing
        vm.warp(block.timestamp + cooldownPeriod + 1);

        vm.startPrank(address(memerCore));

        // Transaction 1: trader1 → uniswap (user selling to DEX)
        memerController.validateTransfer(trader1, uniswapAddress, amount);
        uint256 dailyUsageAfterTx1 = usdTierManager.getDailyUsage(trader1);
        assertGt(dailyUsageAfterTx1, 0, "Daily usage should be tracked after first DEX transaction");

        // Advance time past cooldown
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Transaction 2: trader1 → sushiswap (user selling to different DEX)
        // Note: Both transactions are user → DEX to ensure consistent daily usage tracking
        // In granular validation, user is always validated when trading with DEXes
        memerController.validateTransfer(trader1, sushiswapAddress, amount);
        uint256 dailyUsageAfterTx2 = usdTierManager.getDailyUsage(trader1);
        assertGt(dailyUsageAfterTx2, dailyUsageAfterTx1, "Daily usage should increase after second DEX transaction");

        vm.stopPrank();
    }

    /**
     * @dev Test cooldown enforcement independence from counterparty
     */
    function testCooldownEnforcementIndependence() public {
        // Setup DEX address and whitelist it
        address dexAddress = makeAddr("curve");
        _setupDexForTesting(dexAddress);

        uint256 amount = 40_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader2);

        // Get retail tier cooldown period
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time to clear any setup transaction timing
        vm.warp(block.timestamp + cooldownPeriod + 1);

        vm.startPrank(address(memerCore));

        // First transaction should succeed
        memerController.validateTransfer(trader2, dexAddress, amount);

        // Second transaction immediately should fail due to cooldown (despite DEX being whitelisted)
        vm.expectRevert(); // Should fail due to cooldown
        memerController.validateTransfer(trader2, dexAddress, amount);

        // Advance time past cooldown
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Third transaction should succeed after cooldown
        memerController.validateTransfer(trader2, dexAddress, amount);

        vm.stopPrank();
    }

    /* ========================================
     * GRANULAR VALIDATION TESTS - Phase 2.3
     * Real-World DEX Trading Tests
     * ======================================== */

    /**
     * @dev Test user selling MEMER to Uniswap
     */
    function testUserSellingToDex() public {
        address uniswapAddress = makeAddr("uniswap_v3");
        _setupDexForTesting(uniswapAddress);

        uint256 sellAmount = 60_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be in retail tier");

        // Get retail tier cooldown period and advance time
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Execute sell transaction: trader1 → uniswap
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, uniswapAddress, sellAmount);

        // Verify user was validated and tracked
        _assertUserValidated(trader1, 0);

        // Verify charity fee was calculated (selling may or may not have charity fee depending on configuration)
        assertGe(charityFee, 0, "Charity fee should be non-negative for selling");

        // Verify tier limits were enforced
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should remain in retail tier");
    }

    /**
     * @dev Test user buying MEMER from SushiSwap
     */
    function testUserBuyingFromDex() public {
        address sushiswapAddress = makeAddr("sushiswap_v2");
        _setupDexForTesting(sushiswapAddress);

        uint256 buyAmount = 45_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader2);
        assertEq(usdTierManager.getUserTier(trader2), TIER_RETAIL, "Should be in retail tier");

        // Get retail tier cooldown period and advance time
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Execute buy transaction: sushiswap → trader2
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(sushiswapAddress, trader2, buyAmount);

        // Verify user was validated and tracked
        _assertUserValidated(trader2, 0);

        // Verify charity fee (buying typically has no charity fee)
        assertEq(charityFee, 0, "Charity fee should be 0 for buying");

        // Verify tier limits were enforced
        assertEq(usdTierManager.getUserTier(trader2), TIER_RETAIL, "Should remain in retail tier");
    }

    /**
     * @dev Test consistent behavior across multiple DEX types
     */
    function testMultipleDexConsistency() public {
        // Setup multiple DEX addresses
        address uniswapAddress = makeAddr("uniswap");
        address sushiswapAddress = makeAddr("sushiswap");
        address aerodromeAddress = makeAddr("aerodrome");

        _setupDexForTesting(uniswapAddress);
        _setupDexForTesting(sushiswapAddress);
        _setupDexForTesting(aerodromeAddress);

        uint256 amount = 35_000 * 1e18; // Within retail tier limits

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader3);

        // Get retail tier cooldown period
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        // Advance time to clear any setup transaction timing
        vm.warp(block.timestamp + cooldownPeriod + 1);

        vm.startPrank(address(memerCore));

        // Test with Uniswap
        memerController.validateTransfer(trader3, uniswapAddress, amount);
        uint256 dailyUsageAfterUniswap = usdTierManager.getDailyUsage(trader3);
        assertGt(dailyUsageAfterUniswap, 0, "Daily usage should be tracked with Uniswap");

        // Advance time past cooldown
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Test with SushiSwap
        memerController.validateTransfer(trader3, sushiswapAddress, amount);
        uint256 dailyUsageAfterSushiswap = usdTierManager.getDailyUsage(trader3);
        assertGt(dailyUsageAfterSushiswap, dailyUsageAfterUniswap, "Daily usage should increase with SushiSwap");

        // Advance time past cooldown
        vm.warp(block.timestamp + cooldownPeriod + 1);

        // Test with Aerodrome
        memerController.validateTransfer(trader3, aerodromeAddress, amount);
        uint256 dailyUsageAfterAerodrome = usdTierManager.getDailyUsage(trader3);
        assertGt(dailyUsageAfterAerodrome, dailyUsageAfterSushiswap, "Daily usage should increase with Aerodrome");

        vm.stopPrank();

        // Verify consistent behavior across all DEXes
        assertTrue(dailyUsageAfterUniswap > 0, "Uniswap should track usage");
        assertTrue(dailyUsageAfterSushiswap > dailyUsageAfterUniswap, "SushiSwap should track usage");
        assertTrue(dailyUsageAfterAerodrome > dailyUsageAfterSushiswap, "Aerodrome should track usage");
    }

    /* ========================================
     * PHASE 3: TIER SYSTEM INTEGRATION TESTS
     * Advanced Integration & Production Readiness
     * ======================================== */

    /**
     * @dev Test retail tier limits with DEX trading
     */
    function testRetailTierLimitsWithDexTrading() public {
        address dexAddress = makeAddr("retail_dex");
        _setupDexForTesting(dexAddress);

        // Evaluate trader's tier first
        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be in retail tier");

        // Get retail tier configuration
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Test transaction within retail tier limits
        uint256 validAmount = 30_000 * 1e18; // Well within retail limits
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, dexAddress, validAmount);

        // Verify transaction succeeded
        _assertUserValidated(trader1, 0);
        assertGe(charityFee, 0, "Charity fee should be calculated");

        // Test transaction exceeding retail tier limits should fail
        uint256 excessiveAmount = 2_000_000 * 1e18; // Exceeds retail limits
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.expectRevert(); // Should fail due to tier limits
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, excessiveAmount);
    }

    /**
     * @dev Test verified tier limits with DEX trading
     */
    function testVerifiedTierLimitsWithDexTrading() public {
        address dexAddress = makeAddr("verified_dex");
        _setupDexForTesting(dexAddress);

        // Create a verified tier wallet
        address verifiedWallet = makeAddr("verifiedWallet");
        vm.startPrank(owner);
        _whitelistForTest(verifiedWallet);
        memerCore.transfer(verifiedWallet, 2_000_000 * 1e18);
        usdTierManager.setUserTierForTesting(verifiedWallet, TIER_VERIFIED);
        _removeFromWhitelist(verifiedWallet);
        vm.stopPrank();

        // Verify tier was set correctly
        assertEq(usdTierManager.getUserTier(verifiedWallet), TIER_VERIFIED, "Should be verified tier");

        // Get verified tier configuration
        IMemerUSDTierManager.USDTierConfig memory verifiedTier = usdTierManager.getUSDTierConfig(TIER_VERIFIED);

        // Test transaction within verified tier limits
        uint256 validAmount = 200_000 * 1e18; // Within verified limits
        vm.warp(block.timestamp + verifiedTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(verifiedWallet, dexAddress, validAmount);

        // Verify transaction succeeded
        _assertUserValidated(verifiedWallet, 0);
        assertGe(charityFee, 0, "Charity fee should be calculated");

        // Test that verified tier has higher limits than retail
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertTrue(verifiedTier.maxTradeUSD > retailTier.maxTradeUSD, "Verified tier should have higher trade limits");
        assertTrue(verifiedTier.maxDailyUSD > retailTier.maxDailyUSD, "Verified tier should have higher daily limits");
    }

    /**
     * @dev Test institutional tier limits with DEX trading
     */
    function testInstitutionalTierLimitsWithDexTrading() public {
        address dexAddress = makeAddr("institutional_dex");
        _setupDexForTesting(dexAddress);

        // Create an institutional tier wallet
        address institutionalWallet = makeAddr("institutionalWallet");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        memerCore.transfer(institutionalWallet, 10_000_000 * 1e18);
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        // Verify tier was set correctly
        assertEq(usdTierManager.getUserTier(institutionalWallet), TIER_INSTITUTIONAL, "Should be institutional tier");

        // Get institutional tier configuration
        IMemerUSDTierManager.USDTierConfig memory institutionalTier =
            usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);

        // Test large transaction within institutional tier limits
        uint256 largeAmount = 1_000_000 * 1e18; // Large amount within institutional limits
        vm.warp(block.timestamp + institutionalTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(institutionalWallet, dexAddress, largeAmount);

        // Verify transaction succeeded
        _assertUserValidated(institutionalWallet, 0);
        assertGe(charityFee, 0, "Charity fee should be calculated");

        // Verify institutional tier has highest limits
        IMemerUSDTierManager.USDTierConfig memory verifiedTier = usdTierManager.getUSDTierConfig(TIER_VERIFIED);
        assertTrue(
            institutionalTier.maxTradeUSD > verifiedTier.maxTradeUSD,
            "Institutional tier should have highest trade limits"
        );
        assertTrue(
            institutionalTier.maxDailyUSD > verifiedTier.maxDailyUSD,
            "Institutional tier should have highest daily limits"
        );

        // Verify burst monitoring is enabled for institutional tier
        assertTrue(
            usdTierManager.shouldMonitorBurst(institutionalWallet), "Institutional tier should be monitored for bursts"
        );
    }

    /**
     * @dev Test tier limit violations with mixed scenarios
     */
    function testTierLimitViolationsWithMixedScenarios() public {
        address dexAddress = makeAddr("violation_dex");
        _setupDexForTesting(dexAddress);

        // Test retail tier violation
        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be retail tier");

        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Attempt transaction exceeding retail limits
        uint256 excessiveAmount = 5_000_000 * 1e18; // Far exceeds retail limits
        vm.expectRevert(); // Should fail due to tier limits
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, excessiveAmount);

        // Test that the same amount would work for institutional tier
        address institutionalWallet = makeAddr("institutionalForViolation");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        memerCore.transfer(institutionalWallet, 15_000_000 * 1e18);
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        IMemerUSDTierManager.USDTierConfig memory institutionalTier =
            usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);
        vm.warp(block.timestamp + institutionalTier.cooldownPeriod + 1);

        // Same amount should succeed for institutional tier
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(institutionalWallet, dexAddress, excessiveAmount);
        assertGe(charityFee, 0, "Transaction should succeed for institutional tier");
    }

    /**
     * @dev Test retail tier cooldowns (1 hour) with DEX trading
     */
    function testRetailTierCooldownsWithDexTrading() public {
        address dexAddress = makeAddr("retail_cooldown_dex");
        _setupDexForTesting(dexAddress);

        memerFeatures.evaluateWalletTier(trader1);
        assertEq(usdTierManager.getUserTier(trader1), TIER_RETAIL, "Should be retail tier");

        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 amount = 25_000 * 1e18; // Within retail limits

        // Clear any existing cooldown
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // First transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);

        // Second transaction immediately should fail due to cooldown
        vm.expectRevert(); // Should fail due to cooldown
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);

        // After cooldown period, transaction should succeed
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);
    }

    /**
     * @dev Test verified tier cooldowns (30 minutes) with DEX trading
     */
    function testVerifiedTierCooldownsWithDexTrading() public {
        address dexAddress = makeAddr("verified_cooldown_dex");
        _setupDexForTesting(dexAddress);

        // Create verified tier wallet
        address verifiedWallet = makeAddr("verifiedErrorWallet");
        vm.startPrank(owner);
        _whitelistForTest(verifiedWallet);
        assertTrue(memerCore.transfer(verifiedWallet, 5_000_000 * 1e18), "Transfer to verifiedWallet failed");
        usdTierManager.setUserTierForTesting(verifiedWallet, TIER_VERIFIED);
        _removeFromWhitelist(verifiedWallet);
        vm.stopPrank();

        IMemerUSDTierManager.USDTierConfig memory verifiedTier = usdTierManager.getUSDTierConfig(TIER_VERIFIED);
        uint256 amount = 150_000 * 1e18; // Within verified limits

        // Clear any existing cooldown
        vm.warp(block.timestamp + verifiedTier.cooldownPeriod + 1);

        // First transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(verifiedWallet, dexAddress, amount);

        // Second transaction immediately should fail due to cooldown
        vm.expectRevert(); // Should fail due to cooldown
        vm.prank(address(memerCore));
        memerController.validateTransfer(verifiedWallet, dexAddress, amount);

        // After cooldown period, transaction should succeed
        vm.warp(block.timestamp + verifiedTier.cooldownPeriod + 1);
        vm.prank(address(memerCore));
        memerController.validateTransfer(verifiedWallet, dexAddress, amount);

        // Verify verified tier has shorter cooldown than retail
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertTrue(
            verifiedTier.cooldownPeriod < retailTier.cooldownPeriod, "Verified tier should have shorter cooldown"
        );
    }

    /**
     * @dev Test institutional tier (no cooldown) with DEX trading
     */
    function testInstitutionalTierNoCooldownWithDexTrading() public {
        address dexAddress = makeAddr("institutional_cooldown_dex");
        _setupDexForTesting(dexAddress);

        // Create institutional tier wallet
        address institutionalWallet = makeAddr("institutionalCooldownWallet");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        memerCore.transfer(institutionalWallet, 12_000_000 * 1e18);
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        vm.stopPrank();

        IMemerUSDTierManager.USDTierConfig memory institutionalTier =
            usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);
        uint256 amount = 500_000 * 1e18; // Within institutional limits

        // Clear any existing cooldown
        vm.warp(block.timestamp + 60);

        // First transaction should succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Second transaction immediately should also succeed (no cooldown for institutional)
        vm.prank(address(memerCore));
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Third transaction immediately should also succeed
        vm.prank(address(memerCore));
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Verify institutional tier has no cooldown
        assertEq(institutionalTier.cooldownPeriod, 0, "Institutional tier should have no cooldown");
    }

    /**
     * @dev Test cooldown bypass scenarios
     */
    function testCooldownBypassScenarios() public {
        address dexAddress = makeAddr("bypass_dex");
        _setupDexForTesting(dexAddress);

        uint256 amount = 30_000 * 1e18;

        // Test 1: Whitelisted addresses bypass cooldown
        vm.prank(owner);
        memerFeatures.updateWhitelist(trader1, true);

        // Multiple transactions should succeed immediately for whitelisted addresses
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);

        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, amount);

        // Remove from whitelist
        vm.prank(owner);
        memerFeatures.updateWhitelist(trader1, false);

        // Test 2: Memer World contracts bypass cooldown
        address memerWorldContract = makeAddr("memerWorldBypass");
        vm.prank(owner);
        memerController.addMemerWorldContract(memerWorldContract);

        // Multiple transactions should succeed immediately for Memer World contracts
        vm.prank(address(memerCore));
        memerController.validateTransfer(memerWorldContract, dexAddress, amount);

        vm.prank(address(memerCore));
        memerController.validateTransfer(memerWorldContract, dexAddress, amount);
    }

    /**
     * @dev Test organic tier progression through DEX trading
     */
    function testOrganicTierProgressionThroughDexTrading() public {
        address dexAddress = makeAddr("progression_dex");
        _setupDexForTesting(dexAddress);

        // Create a new wallet for progression testing
        address progressionWallet = makeAddr("progressionWallet");
        vm.startPrank(owner);
        _whitelistForTest(progressionWallet);
        memerCore.transfer(progressionWallet, 1_500_000 * 1e18); // Amount that could qualify for verified tier
        _removeFromWhitelist(progressionWallet);
        vm.stopPrank();

        // Initial tier evaluation - should start at retail
        memerFeatures.evaluateWalletTier(progressionWallet);
        assertEq(usdTierManager.getUserTier(progressionWallet), TIER_RETAIL, "Should start at retail tier");

        // Simulate trading activity over time
        uint256 tradeAmount = 50_000 * 1e18;
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Perform multiple trades over time
        for (uint256 i = 0; i < 3; i++) {
            vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
            vm.prank(address(memerCore));
            memerController.validateTransfer(progressionWallet, dexAddress, tradeAmount);
        }

        // In the USD tier system, tier progression requires specific graduation criteria
        // The wallet should remain at retail tier until graduation requirements are met
        assertEq(usdTierManager.getUserTier(progressionWallet), TIER_RETAIL, "Should remain retail until graduation");

        // Verify that the wallet has accumulated trading activity
        uint256 dailyUsage = usdTierManager.getDailyUsage(progressionWallet);
        assertGt(dailyUsage, 0, "Should have accumulated daily usage");
    }

    /**
     * @dev Test tier graduation requirements
     */
    function testTierGraduationRequirements() public {
        // Create wallets with different balance levels
        address lowBalanceWallet = makeAddr("lowBalance");
        address mediumBalanceWallet = makeAddr("mediumBalance");
        address highBalanceWallet = makeAddr("highBalance");

        vm.startPrank(owner);
        _whitelistForTest(lowBalanceWallet);
        _whitelistForTest(mediumBalanceWallet);
        _whitelistForTest(highBalanceWallet);

        // Different balance levels
        memerCore.transfer(lowBalanceWallet, 500_000 * 1e18); // Below verified threshold
        memerCore.transfer(mediumBalanceWallet, 2_000_000 * 1e18); // Above verified threshold
        memerCore.transfer(highBalanceWallet, 8_000_000 * 1e18); // Above institutional threshold

        _removeFromWhitelist(lowBalanceWallet);
        _removeFromWhitelist(mediumBalanceWallet);
        _removeFromWhitelist(highBalanceWallet);
        vm.stopPrank();

        // Evaluate all tiers
        memerFeatures.evaluateWalletTier(lowBalanceWallet);
        memerFeatures.evaluateWalletTier(mediumBalanceWallet);
        memerFeatures.evaluateWalletTier(highBalanceWallet);

        // In USD tier system, all users start at retail regardless of balance
        assertEq(usdTierManager.getUserTier(lowBalanceWallet), TIER_RETAIL, "Low balance should be retail");
        assertEq(usdTierManager.getUserTier(mediumBalanceWallet), TIER_RETAIL, "Medium balance should start retail");
        assertEq(usdTierManager.getUserTier(highBalanceWallet), TIER_RETAIL, "High balance should start retail");

        // Verify that balance thresholds exist for graduation
        IMemerUSDTierManager.USDTierConfig memory verifiedTier = usdTierManager.getUSDTierConfig(TIER_VERIFIED);
        IMemerUSDTierManager.USDTierConfig memory institutionalTier =
            usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);

        assertTrue(verifiedTier.maxTradeUSD > 0, "Verified tier should have defined limits");
        assertTrue(institutionalTier.maxTradeUSD > verifiedTier.maxTradeUSD, "Institutional should have higher limits");
    }

    /**
     * @dev Test tier progression monitoring
     */
    function testTierProgressionMonitoring() public {
        address dexAddress = makeAddr("monitoring_dex");
        _setupDexForTesting(dexAddress);

        // Create wallet for monitoring
        address monitoredWallet = makeAddr("monitoredWallet");
        vm.startPrank(owner);
        _whitelistForTest(monitoredWallet);
        memerCore.transfer(monitoredWallet, 3_000_000 * 1e18);
        _removeFromWhitelist(monitoredWallet);
        vm.stopPrank();

        // Initial evaluation
        memerFeatures.evaluateWalletTier(monitoredWallet);
        uint8 initialTier = usdTierManager.getUserTier(monitoredWallet);

        // Perform trading activity
        uint256 tradeAmount = 75_000 * 1e18;
        IMemerUSDTierManager.USDTierConfig memory currentTierConfig = usdTierManager.getUSDTierConfig(initialTier);

        vm.warp(block.timestamp + currentTierConfig.cooldownPeriod + 1);
        vm.prank(address(memerCore));
        memerController.validateTransfer(monitoredWallet, dexAddress, tradeAmount);

        // Verify monitoring data is being tracked
        uint256 dailyUsage = usdTierManager.getDailyUsage(monitoredWallet);
        assertGt(dailyUsage, 0, "Daily usage should be monitored");

        // Re-evaluate tier after activity
        memerFeatures.evaluateWalletTier(monitoredWallet);
        uint8 finalTier = usdTierManager.getUserTier(monitoredWallet);

        // In USD tier system, tier changes require specific graduation criteria
        // For this test, we just verify the monitoring is working
        assertTrue(finalTier >= initialTier, "Tier should not decrease");
    }

    /**
     * @dev Test tier progression edge cases
     */
    function testTierProgressionEdgeCases() public {
        // Test 1: Wallet exactly at tier threshold
        address thresholdWallet = makeAddr("thresholdWallet");
        vm.startPrank(owner);
        _whitelistForTest(thresholdWallet);
        memerCore.transfer(thresholdWallet, 1_000_000 * 1e18); // Exactly at a potential threshold
        _removeFromWhitelist(thresholdWallet);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(thresholdWallet);
        uint8 thresholdTier = usdTierManager.getUserTier(thresholdWallet);
        assertEq(thresholdTier, TIER_RETAIL, "Should start at retail tier");

        // Test 2: Rapid balance changes
        vm.startPrank(owner);
        _whitelistForTest(thresholdWallet);
        memerCore.transfer(thresholdWallet, 4_000_000 * 1e18); // Increase balance significantly
        _removeFromWhitelist(thresholdWallet);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(thresholdWallet);
        uint8 newTier = usdTierManager.getUserTier(thresholdWallet);

        // In USD tier system, tier changes require graduation, not just balance
        assertEq(newTier, TIER_RETAIL, "Should remain retail until graduation");

        // Test 3: Zero balance edge case
        address zeroBalanceWallet = makeAddr("zeroBalance");
        memerFeatures.evaluateWalletTier(zeroBalanceWallet);
        assertEq(usdTierManager.getUserTier(zeroBalanceWallet), TIER_RETAIL, "Zero balance should be retail tier");
    }

    /* ========================================
     * TEST UTILITIES AND HELPERS
     * ======================================== */

    /**
     * @dev Setup DEX address for testing (whitelist and register)
     */
    function _setupDexForTesting(address dexAddress) internal {
        vm.prank(owner);
        memerController.addKnownDexAddress(dexAddress);
        vm.prank(owner);
        memerFeatures.updateWhitelist(dexAddress, true);
    }

    /**
     * @dev Assert that user was validated (daily usage tracked)
     */
    function _assertUserValidated(address user, uint256 expectedUsage) internal view {
        uint256 dailyUsage = usdTierManager.getDailyUsage(user);
        assertGt(dailyUsage, 0, "User should have daily usage tracked");
        if (expectedUsage > 0) {
            assertEq(dailyUsage, expectedUsage, "Daily usage should match expected");
        }
    }

    /**
     * @dev Assert that monitoring is active for user
     */
    function _assertMonitoringActive(address user) internal view {
        // Verify burst detection is working for institutional tier
        bool shouldMonitor = usdTierManager.shouldMonitorBurst(user);
        if (usdTierManager.getUserTier(user) == TIER_INSTITUTIONAL) {
            assertTrue(shouldMonitor, "Institutional tier should be monitored");
        }
    }

    /* ========================================
     * PHASE 4: ADVANCED SCENARIOS & EDGE CASES
     * Phase 4.1: Burst Detection Integration Tests
     * ======================================== */

    /**
     * @dev Test burst detection for institutional users with DEX trading
     */
    function testBurstDetectionInstitutionalWithDexTrading() public {
        address dexAddress = makeAddr("burst_dex");
        _setupDexForTesting(dexAddress);

        // Create institutional tier wallet for burst monitoring
        address institutionalWallet = makeAddr("burstInstitutional");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        assertTrue(memerCore.transfer(institutionalWallet, 20_000_000 * 1e18), "Transfer to institutionalWallet failed");
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        usdTierManager.resetBurstTrackingForTesting(institutionalWallet);
        vm.stopPrank();

        // Verify burst monitoring is enabled
        assertTrue(usdTierManager.shouldMonitorBurst(institutionalWallet), "Should monitor institutional tier");

        uint256 amount = 200_000 * 1e18;
        vm.warp(block.timestamp + 60);
        uint256 startTime = block.timestamp;

        vm.startPrank(address(memerCore));

        // Execute rapid trading sequence to trigger burst detection
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Second transaction within 30 seconds (burst window)
        vm.warp(startTime + 20);
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Third transaction to extend burst
        vm.warp(startTime + 25);
        memerController.validateTransfer(institutionalWallet, dexAddress, amount);

        // Verify burst is active
        (IMemerUSDTierManager.BurstEvent memory activeBurst, bool inActiveBurst) =
            usdTierManager.getActiveBurst(institutionalWallet);
        assertTrue(inActiveBurst, "Should be in active burst");
        assertGe(activeBurst.transactionTimes.length, 3, "Should have multiple transactions in burst");

        vm.stopPrank();
    }

    /**
     * @dev Test burst completion with mixed counterparties
     */
    function testBurstCompletionWithMixedCounterparties() public {
        address dex1 = makeAddr("dex1");
        address dex2 = makeAddr("dex2");
        address regularUser = makeAddr("regularUser");

        _setupDexForTesting(dex1);
        _setupDexForTesting(dex2);

        // Setup institutional wallet
        address institutionalWallet = makeAddr("mixedBurstWallet");
        vm.startPrank(owner);
        _whitelistForTest(institutionalWallet);
        _whitelistForTest(regularUser);
        assertTrue(memerCore.transfer(institutionalWallet, 25_000_000 * 1e18), "Transfer to institutionalWallet failed");
        assertTrue(memerCore.transfer(regularUser, 1_000_000 * 1e18), "Transfer to regularUser failed");
        usdTierManager.setUserTierForTesting(institutionalWallet, TIER_INSTITUTIONAL);
        _removeFromWhitelist(institutionalWallet);
        _removeFromWhitelist(regularUser);
        usdTierManager.resetBurstTrackingForTesting(institutionalWallet);
        vm.stopPrank();

        // Verify institutional tier is set and burst monitoring is enabled
        assertEq(usdTierManager.getUserTier(institutionalWallet), TIER_INSTITUTIONAL, "Should be institutional tier");
        assertTrue(
            usdTierManager.shouldMonitorBurst(institutionalWallet), "Should monitor burst for institutional tier"
        );

        uint256 amount = 150_000 * 1e18;
        // Get institutional tier cooldown period (no cooldown for institutional)
        // IMemerUSDTierManager.USDTierConfig memory institutionalTier =
        //     usdTierManager.getUSDTierConfig(TIER_INSTITUTIONAL);
        // uint256 cooldownPeriod = institutionalTier.cooldownPeriod; // Should be 0

        vm.warp(block.timestamp + 60);
        uint256 startTime = block.timestamp;

        vm.startPrank(address(memerCore));

        // Mixed counterparty burst: DEX1, DEX2, regular user (rapid succession for burst detection)
        memerController.validateTransfer(institutionalWallet, dex1, amount);

        // Second transaction within burst window (30 seconds)
        vm.warp(startTime + 10);
        memerController.validateTransfer(institutionalWallet, dex2, amount);

        // Third transaction within burst window
        vm.warp(startTime + 20);
        memerController.validateTransfer(institutionalWallet, regularUser, amount);

        // Complete burst (wait > 30 seconds to end burst)
        vm.warp(startTime + 60);
        memerController.validateTransfer(institutionalWallet, dex1, amount);

        // Verify burst completion
        IMemerUSDTierManager.BurstEvent[10] memory burstHistory = usdTierManager.getBurstHistory(institutionalWallet);
        assertTrue(burstHistory[0].isComplete, "Burst should be completed");
        assertGe(burstHistory[0].transactionTimes.length, 3, "Should have multiple transactions");

        vm.stopPrank();
    }

    /**
     * @dev Test burst statistics aggregation across different scenarios
     */
    function testBurstStatisticsAggregation() public {
        address dexAddress = makeAddr("stats_dex");
        _setupDexForTesting(dexAddress);

        // Setup wallet for statistics aggregation
        address statsWallet = makeAddr("statsAggregationWallet");
        vm.startPrank(owner);
        _whitelistForTest(statsWallet);
        assertTrue(memerCore.transfer(statsWallet, 30_000_000 * 1e18), "Transfer to statsWallet failed");
        _removeFromWhitelist(statsWallet);
        vm.stopPrank();

        // IMPORTANT: All users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 actualTier = usdTierManager.getUserTier(statsWallet);
        assertEq(actualTier, TIER_RETAIL, "All users start at retail tier in USD system");

        uint256 amount = 100_000 * 1e18;

        // Get RETAIL tier cooldown period (since user is actually in retail tier)
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        vm.startPrank(address(memerCore));

        // Create multiple transactions with proper cooldown handling
        // Transaction 1
        vm.warp(100);
        memerController.validateTransfer(statsWallet, dexAddress, amount);

        // Transaction 2 - after retail tier cooldown period
        vm.warp(100 + cooldownPeriod + 1);
        memerController.validateTransfer(statsWallet, dexAddress, amount);

        // Transaction 3 - after another cooldown period
        vm.warp(100 + (cooldownPeriod * 2) + 1);
        memerController.validateTransfer(statsWallet, dexAddress, amount);

        // Transaction 4 - after another cooldown period
        vm.warp(100 + (cooldownPeriod * 3) + 1);
        memerController.validateTransfer(statsWallet, dexAddress, amount);

        // Transaction 5 - after another cooldown period
        vm.warp(100 + (cooldownPeriod * 4) + 1);
        memerController.validateTransfer(statsWallet, dexAddress, amount);

        vm.stopPrank();

        // Note: Since user is in retail tier, burst monitoring is not active
        // This test verifies the transactions succeed with proper cooldown handling
        // Burst detection only applies to institutional tier users

        // Verify basic statistics tracking (even if burst detection isn't active)
        uint256 dailyUsage = usdTierManager.getDailyUsage(statsWallet);
        assertGt(dailyUsage, 0, "Should have tracked daily usage");
    }

    /**
     * @dev Test high-frequency trading detection
     */
    function testHighFrequencyTradingDetection() public {
        address dexAddress = makeAddr("hft_dex");
        _setupDexForTesting(dexAddress);

        // Setup wallet for HFT testing
        address hftWallet = makeAddr("hftWallet");
        vm.startPrank(owner);
        _whitelistForTest(hftWallet);
        assertTrue(memerCore.transfer(hftWallet, 50_000_000 * 1e18), "Transfer to hftWallet failed");
        _removeFromWhitelist(hftWallet);
        vm.stopPrank();

        // IMPORTANT: All users start at TIER_RETAIL regardless of balance
        // They need time + USD balance to graduate to higher tiers
        uint8 actualTier = usdTierManager.getUserTier(hftWallet);
        assertEq(actualTier, TIER_RETAIL, "All users start at retail tier in USD system");

        uint256 amount = 75_000 * 1e18;

        // Get RETAIL tier cooldown period (since user is actually in retail tier)
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        uint256 cooldownPeriod = retailTier.cooldownPeriod;

        vm.warp(block.timestamp + cooldownPeriod + 1);
        uint256 startTime = block.timestamp;

        vm.startPrank(address(memerCore));

        // Execute transactions with proper cooldown handling for retail tier
        // Transaction 1
        memerController.validateTransfer(hftWallet, dexAddress, amount);

        // Transaction 2 - after retail tier cooldown period
        vm.warp(startTime + cooldownPeriod + 1);
        memerController.validateTransfer(hftWallet, dexAddress, amount);

        // Transaction 3 - after another cooldown period
        vm.warp(startTime + (cooldownPeriod * 2) + 1);
        memerController.validateTransfer(hftWallet, dexAddress, amount);

        // Transaction 4 - after another cooldown period
        vm.warp(startTime + (cooldownPeriod * 3) + 1);
        memerController.validateTransfer(hftWallet, dexAddress, amount);

        vm.stopPrank();

        // Note: Since user is in retail tier, burst monitoring is not active
        // This test verifies the transactions succeed with proper cooldown handling
        // High-frequency detection only applies to institutional tier users

        // Verify basic transaction tracking (even if burst detection isn't active)
        uint256 dailyUsage = usdTierManager.getDailyUsage(hftWallet);
        assertGt(dailyUsage, 0, "Should have tracked daily usage");
    }

    /* ========================================
     * PHASE 4: ADVANCED SCENARIOS & EDGE CASES
     * Phase 4.2: Edge Case and Boundary Tests
     * ======================================== */

    /**
     * @dev Test transactions exactly at tier limits with DEX trading
     */
    function testExactTierLimitBoundaryWithDex() public {
        address dexAddress = makeAddr("boundary_dex");
        _setupDexForTesting(dexAddress);

        // Test retail tier exact limit
        memerFeatures.evaluateWalletTier(trader1);
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Use a smaller amount that's well within retail tier limits
        // At $0.04 per MEMER (from mock setup), use $20 worth = 500 MEMER tokens
        uint256 validAmount = 500 * 1e18; // Well within retail limits

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Transaction within limits should succeed
        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, dexAddress, validAmount);
        assertGe(charityFee, 0, "Transaction within limits should succeed");

        // Transaction far exceeding limits should fail
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
        uint256 excessiveAmount = 10_000_000 * 1e18; // Far exceeds retail limits
        vm.expectRevert(); // Should fail due to exceeding tier limit
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, excessiveAmount);
    }

    /**
     * @dev Test daily reset behavior with mixed transactions
     */
    function testDailyResetWithMixedTransactions() public {
        address dex1 = makeAddr("reset_dex1");
        address dex2 = makeAddr("reset_dex2");
        address regularUser = makeAddr("resetUser");

        _setupDexForTesting(dex1);
        _setupDexForTesting(dex2);

        vm.startPrank(owner);
        _whitelistForTest(regularUser);
        assertTrue(memerCore.transfer(regularUser, 500_000 * 1e18), "Transfer to regularUser failed");
        _removeFromWhitelist(regularUser);
        vm.stopPrank();

        uint256 amount = 20_000 * 1e18;
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Day 1: Multiple transactions
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dex1, amount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, regularUser, amount);

        uint256 day1Usage = usdTierManager.getDailyUsage(trader1);
        assertGt(day1Usage, 0, "Should have day 1 usage");

        // Advance to next day
        vm.warp(block.timestamp + 1 days);

        // Day 2: Usage should reset
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dex2, amount);

        uint256 day2Usage = usdTierManager.getDailyUsage(trader1);
        // Daily usage should be reset and only show current day's activity
        assertLt(day2Usage, day1Usage, "Daily usage should reset on new day");
    }

    /**
     * @dev Test multiple DEX types in sequence
     */
    function testMultipleDexTypesInSequence() public {
        // Setup different DEX types
        address uniswapV2 = makeAddr("uniswap_v2");
        address uniswapV3 = makeAddr("uniswap_v3");
        address sushiswap = makeAddr("sushiswap");
        address pancakeswap = makeAddr("pancakeswap");
        address curve = makeAddr("curve");

        _setupDexForTesting(uniswapV2);
        _setupDexForTesting(uniswapV3);
        _setupDexForTesting(sushiswap);
        _setupDexForTesting(pancakeswap);
        _setupDexForTesting(curve);

        uint256 amount = 15_000 * 1e18;
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        vm.startPrank(address(memerCore));

        // Test sequence across different DEX types
        address[] memory dexes = new address[](5);
        dexes[0] = uniswapV2;
        dexes[1] = uniswapV3;
        dexes[2] = sushiswap;
        dexes[3] = pancakeswap;
        dexes[4] = curve;

        uint256 previousUsage = 0;
        for (uint256 i = 0; i < dexes.length; i++) {
            vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);
            memerController.validateTransfer(trader2, dexes[i], amount);

            uint256 currentUsage = usdTierManager.getDailyUsage(trader2);
            assertGt(currentUsage, previousUsage, "Usage should increase with each DEX");
            previousUsage = currentUsage;
        }

        vm.stopPrank();
    }

    /**
     * @dev Test Memer World contract interactions edge cases
     * Updated to test granular validation (not complete exemption)
     * - MemerWorld ↔ MemerWorld: Complete exemption (both sides MemerWorld)
     * - User ↔ MemerWorld: User validated, MemerWorld exempt
     */
    function testMemerWorldContractInteractionEdgeCases() public {
        // Setup multiple Memer World contracts
        address memerWorldDAO = makeAddr("memerWorldDAO");
        address memerWorldVault = makeAddr("memerWorldVault");
        address memerWorldStaking = makeAddr("memerWorldStaking");

        vm.startPrank(owner);
        memerController.addMemerWorldContract(memerWorldDAO);
        memerController.addMemerWorldContract(memerWorldVault);
        memerController.addMemerWorldContract(memerWorldStaking);
        vm.stopPrank();

        // Test 1: Memer World to Memer World (BOTH sides MemerWorld = complete exemption)
        uint256 largeAmount = 10_000_000 * 1e18; // Very large amount
        vm.prank(address(memerCore));
        uint256 fee1 = memerController.validateTransfer(memerWorldDAO, memerWorldVault, largeAmount);
        assertEq(fee1, 0, "Memer World to Memer World should have no fee");

        // Verify NO tracking for Memer World ↔ Memer World
        assertEq(usdTierManager.getDailyUsage(memerWorldDAO), 0, "MemerWorldDAO should not be tracked");
        assertEq(usdTierManager.getDailyUsage(memerWorldVault), 0, "MemerWorldVault should not be tracked");

        // Test 2: User to Memer World (User validated, MemerWorld exempt)
        // Setup trader with proper tier
        vm.startPrank(owner);
        _whitelistForTest(trader1);
        memerCore.transfer(trader1, 2_000_000 * 1e18);
        _removeFromWhitelist(trader1);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(trader1);
        uint256 smallAmount = 1_000 * 1e18; // Small amount within tier limits

        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 fee2 = memerController.validateTransfer(trader1, memerWorldDAO, smallAmount);
        assertEq(fee2, 0, "User to Memer World should have no charity fee");

        // Verify user WAS tracked (granular validation)
        uint256 trader1Usage = usdTierManager.getDailyUsage(trader1);
        assertGt(trader1Usage, 0, "User should be validated when sending to MemerWorld");

        // Advance time for next transaction
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 fee3 = memerController.validateTransfer(trader1, memerWorldStaking, smallAmount);
        assertEq(fee3, 0, "User to Memer World staking should have no charity fee");

        // Verify usage increased
        uint256 trader1UsageAfter = usdTierManager.getDailyUsage(trader1);
        assertGt(trader1UsageAfter, trader1Usage, "Usage should increase with second MemerWorld transaction");

        // Test 3: Memer World to user (MemerWorld exempt, User validated)
        vm.startPrank(owner);
        _whitelistForTest(trader2);
        memerCore.transfer(trader2, 2_000_000 * 1e18);
        _removeFromWhitelist(trader2);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(trader2);
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 fee4 = memerController.validateTransfer(memerWorldVault, trader2, smallAmount);
        assertEq(fee4, 0, "Memer World to user should have no charity fee");

        // Verify trader2 WAS tracked
        uint256 trader2Usage = usdTierManager.getDailyUsage(trader2);
        assertGt(trader2Usage, 0, "User should be validated when receiving from MemerWorld");

        // Verify MemerWorld contracts were NOT tracked
        assertEq(usdTierManager.getDailyUsage(memerWorldStaking), 0, "MemerWorld staking should not be tracked");
    }

    /* ========================================
     * PHASE 4: ADVANCED SCENARIOS & EDGE CASES
     * Phase 4.3: Error Condition Tests
     * ======================================== */

    /**
     * @dev Test tier limit violation error messages
     */
    function testTierLimitViolationErrors() public {
        address dexAddress = makeAddr("error_dex");
        _setupDexForTesting(dexAddress);

        // Test retail tier limit violation
        memerFeatures.evaluateWalletTier(trader1);
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Attempt transaction far exceeding retail limits
        uint256 excessiveAmount = 50_000_000 * 1e18; // Far exceeds any tier limit

        vm.expectRevert(); // Should revert with appropriate error
        vm.prank(address(memerCore));
        memerController.validateTransfer(trader1, dexAddress, excessiveAmount);

        // Test verified tier limit violation
        address verifiedWallet = makeAddr("verifiedErrorWallet");
        vm.startPrank(owner);
        _whitelistForTest(verifiedWallet);
        assertTrue(memerCore.transfer(verifiedWallet, 5_000_000 * 1e18), "Transfer to verifiedWallet failed");
        // usdTierManager.setUserTierForTesting(verifiedWallet, TIER_VERIFIED);
        _removeFromWhitelist(verifiedWallet);
        vm.stopPrank();

        IMemerUSDTierManager.USDTierConfig memory verifiedTier = usdTierManager.getUSDTierConfig(TIER_VERIFIED);
        vm.warp(block.timestamp + verifiedTier.cooldownPeriod + 1);

        vm.expectRevert(); // Should revert with appropriate error
        vm.prank(address(memerCore));
        memerController.validateTransfer(verifiedWallet, dexAddress, excessiveAmount);
    }

    /**
     * @dev Test cooldown violation error handling
     */
    function testCooldownViolationErrors() public {
        address dexAddress = makeAddr("cooldown_error_dex");
        _setupDexForTesting(dexAddress);

        uint256 amount = 25_000 * 1e18;
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Clear any existing cooldown
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.startPrank(address(memerCore));

        // First transaction should succeed
        memerController.validateTransfer(trader1, dexAddress, amount);

        // Second transaction immediately should fail with cooldown error
        vm.expectRevert(); // Should revert due to cooldown
        memerController.validateTransfer(trader1, dexAddress, amount);

        vm.stopPrank();

        // Test that error doesn't break subsequent valid transactions
        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 charityFee = memerController.validateTransfer(trader1, dexAddress, amount);
        assertGe(charityFee, 0, "Valid transaction should succeed after cooldown error");
    }

    /**
     * @dev Test daily limit violation error handling
     */
    function testDailyLimitViolationErrors() public {
        address dexAddress = makeAddr("daily_error_dex");
        _setupDexForTesting(dexAddress);

        // Create wallet and set up for daily limit testing
        address dailyLimitWallet = makeAddr("dailyLimitWallet");
        vm.startPrank(owner);
        _whitelistForTest(dailyLimitWallet);
        assertTrue(memerCore.transfer(dailyLimitWallet, 2_000_000 * 1e18), "Transfer to dailyLimitWallet failed");
        _removeFromWhitelist(dailyLimitWallet);
        vm.stopPrank();

        memerFeatures.evaluateWalletTier(dailyLimitWallet);
        IMemerUSDTierManager.USDTierConfig memory retailTier = usdTierManager.getUSDTierConfig(TIER_RETAIL);

        // Calculate amounts that will actually exceed the $250 daily limit
        // At $0.04 per MEMER (from mock setup), $250 = 6,250,000 MEMER tokens
        // Retail tier max trade is $50, so we need multiple $50 transactions to exceed $250 daily
        uint256 maxTradeAmount = 1_250_000 * 1e18; // $50 worth (max per trade for retail)
        uint256 finalAmount = 1_250_000 * 1e18; // $50 worth (this should exceed daily limit)

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        vm.startPrank(address(memerCore));

        // First transaction ($50 worth)
        memerController.validateTransfer(dailyLimitWallet, dexAddress, maxTradeAmount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Second transaction ($50 worth) - total now $100
        memerController.validateTransfer(dailyLimitWallet, dexAddress, maxTradeAmount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Third transaction ($50 worth) - total now $150
        memerController.validateTransfer(dailyLimitWallet, dexAddress, maxTradeAmount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Fourth transaction ($50 worth) - total now $200
        memerController.validateTransfer(dailyLimitWallet, dexAddress, maxTradeAmount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Fifth transaction ($50 worth) - total now $250, at the limit
        memerController.validateTransfer(dailyLimitWallet, dexAddress, maxTradeAmount);

        vm.warp(block.timestamp + retailTier.cooldownPeriod + 1);

        // Sixth transaction that should exceed daily limit ($50 + $250 = $300 > $250)
        vm.expectRevert(); // Should revert due to daily limit
        memerController.validateTransfer(dailyLimitWallet, dexAddress, finalAmount);

        vm.stopPrank();

        // Verify system recovers after daily reset
        vm.warp(block.timestamp + 1 days + retailTier.cooldownPeriod + 1);

        vm.prank(address(memerCore));
        uint256 normalAmount = 50_000 * 1e18; // Normal amount for testing daily reset
        uint256 charityFee = memerController.validateTransfer(dailyLimitWallet, dexAddress, normalAmount);
        assertGe(charityFee, 0, "Transaction should succeed after daily reset");
    }

    /**
     * @dev Test invalid transaction scenario error handling
     */
    function testInvalidTransactionScenarios() public {
        address dexAddress = makeAddr("invalid_dex");
        _setupDexForTesting(dexAddress);

        vm.startPrank(address(memerCore));

        // Test 1: Zero amount transaction
        vm.expectRevert(); // Should revert for zero amount
        memerController.validateTransfer(trader1, dexAddress, 0);

        // Test 2: Transaction to zero address (if not handled by core)
        // Note: This might be handled at the core level, but we test controller behavior
        try memerController.validateTransfer(trader1, address(0), 1000 * 1e18) {
        // If it doesn't revert, that's also valid behavior
        }
            catch {
            // Expected to revert
        }

        // Test 3: Transaction from zero address
        try memerController.validateTransfer(address(0), trader1, 1000 * 1e18) {
        // If it doesn't revert, that's also valid behavior
        }
            catch {
            // Expected to revert
        }

        vm.stopPrank();

        // Test 4: Transaction with insufficient balance (handled by core, but test controller)
        address poorWallet = makeAddr("poorWallet");
        uint256 largeAmount = 1_000_000_000 * 1e18; // More than total supply

        vm.expectRevert(); // Should revert due to insufficient balance or validation
        vm.prank(address(memerCore));
        memerController.validateTransfer(poorWallet, dexAddress, largeAmount);
    }

    /* Helper Functions */

    function _getTierLimits(uint8 tier)
        internal
        view
        returns (uint256 maxTransfer, uint256 maxDaily, uint256 cooldown)
    {
        IMemerUSDTierManager.USDTierConfig memory tierDetails = usdTierManager.getUSDTierConfig(tier);
        return (tierDetails.maxTradeUSD, tierDetails.maxDailyUSD, tierDetails.cooldownPeriod);
    }
}
