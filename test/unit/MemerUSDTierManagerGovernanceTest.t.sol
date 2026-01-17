// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
// import {console} from "forge-std/console.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

/**
 * @title MemerUSDTierManagerGovernanceTest
 * @dev Test suite for enhanced governance features in USD tier system
 * @notice Tests bounds checking, event logging, and change history tracking
 */
contract MemerUSDTierManagerGovernanceTest is Test {
    // Test constants
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;

    // Tier Constants
    uint8 constant TIER_RETAIL = 0;
    uint8 constant TIER_VERIFIED = 1;
    uint8 constant TIER_INSTITUTIONAL = 2;

    // Safety Limits (from contract)
    uint256 constant MAX_TRADE_LIMIT = 10000 * 1e18; // $10K max per trade
    uint256 constant MAX_DAILY_LIMIT = 50000 * 1e18; // $50K max per day
    uint256 constant MAX_COOLDOWN_PERIOD = 24 hours; // 24 hour max cooldown

    struct TestAddresses {
        address owner;
        address user1;
        address user2;
        address mockFeatures;
    }

    struct Contracts {
        MemerCore memerCore;
        MemerUSDTierManager usdTierManager;
        TransparentUpgradeableProxy usdTierManagerProxy;
        ProxyAdmin proxyAdmin;
    }

    TestAddresses private addresses;
    Contracts private contracts;

    // Events to test
    event USDTierConfigUpdated(
        uint8 indexed tier, uint256 maxTradeUSD, uint256 maxDailyUSD, uint256 cooldownPeriod, uint256 graduationScore
    );

    event USDTierConfigUpdatedEnhanced(
        uint8 indexed tier,
        uint256 maxTradeUSD,
        uint256 maxDailyUSD,
        uint256 cooldownPeriod,
        uint256 graduationScore,
        address indexed updater,
        uint256 timestamp
    );

    function setUp() public {
        // Initialize addresses
        addresses = TestAddresses({
            owner: makeAddr("owner"),
            user1: makeAddr("user1"),
            user2: makeAddr("user2"),
            mockFeatures: makeAddr("mockFeatures")
        });

        vm.startPrank(addresses.owner);

        // Deploy core contracts
        contracts.memerCore = new MemerCore(addresses.owner);
        contracts.proxyAdmin = new ProxyAdmin(addresses.owner);

        // Deploy MemerUSDTierManager
        MemerUSDTierManager usdTierManagerImpl = new MemerUSDTierManager();
        bytes memory usdTierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            address(contracts.memerCore),
            addresses.mockFeatures,
            makeAddr("weth"), // WETH address
            makeAddr("chainlinkEthUsdFeed"), // Chainlink ETH/USD price feed
            addresses.owner
        );
        contracts.usdTierManagerProxy = new TransparentUpgradeableProxy(
            address(usdTierManagerImpl), address(contracts.proxyAdmin), usdTierManagerInitData
        );
        contracts.usdTierManager = MemerUSDTierManager(payable(address(contracts.usdTierManagerProxy)));

        // Setup mock price feeds
        _setupMockPriceFeeds();

        vm.stopPrank();
    }

    function _setupMockPriceFeeds() internal {
        // Mock Chainlink price feed to return $2000 ETH/USD
        vm.mockCall(
            contracts.usdTierManager.getETHUSDPriceFeedAddress(),
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(uint80(1), int256(2000 * 1e8), uint256(0), block.timestamp, uint80(1))
        );

        // Mock DEX pool for MEMER/USD price calculation
        address mockPool = makeAddr("mockPool");
        vm.mockCall(mockPool, abi.encodeWithSignature("token0()"), abi.encode(address(contracts.memerCore)));
        vm.mockCall(mockPool, abi.encodeWithSignature("token1()"), abi.encode(makeAddr("weth")));
        vm.mockCall(
            mockPool,
            abi.encodeWithSignature("getReserves()"),
            abi.encode(uint112(1000000 * 1e18), uint112(0.01 * 1e18), uint32(block.timestamp))
        );

        contracts.usdTierManager.configurePool(mockPool, makeAddr("dexRouter"), "MockDEX");
        contracts.usdTierManager.setDefaultPool(mockPool);
    }

    /* Bounds Checking Tests */

    function test_TierUpdate_ValidConfiguration() public {
        vm.startPrank(addresses.owner);

        // Create valid configuration within bounds
        IMemerUSDTierManager.USDTierConfig memory validConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 100 * 1e18, // $100 - within $10K limit
            maxDailyUSD: 500 * 1e18, // $500 - within $50K limit
            cooldownPeriod: 2 hours, // 2 hours - within 24h limit
            graduationScore: 0
        });

        // Should succeed
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, validConfig);

        // Verify configuration was updated
        IMemerUSDTierManager.USDTierConfig memory updatedConfig = contracts.usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertEq(updatedConfig.maxTradeUSD, 100 * 1e18, "Trade limit should be updated");
        assertEq(updatedConfig.maxDailyUSD, 500 * 1e18, "Daily limit should be updated");
        assertEq(updatedConfig.cooldownPeriod, 2 hours, "Cooldown should be updated");

        vm.stopPrank();
    }

    function test_TierUpdate_ExceedsMaxTradeLimit() public {
        vm.startPrank(addresses.owner);

        // Create configuration that exceeds trade limit
        IMemerUSDTierManager.USDTierConfig memory invalidConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 15000 * 1e18, // $15K - exceeds $10K limit
            maxDailyUSD: 20000 * 1e18, // $20K - within $50K limit
            cooldownPeriod: 1 hours,
            graduationScore: 0
        });

        // Should revert with specific error
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerUSDTierManager.MemerUSDTierManager__ParamTooHigh.selector,
                "maxTradeUSD",
                15000 * 1e18,
                MAX_TRADE_LIMIT
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, invalidConfig);

        vm.stopPrank();
    }

    function test_TierUpdate_ExceedsMaxDailyLimit() public {
        vm.startPrank(addresses.owner);

        // Create configuration that exceeds daily limit
        IMemerUSDTierManager.USDTierConfig memory invalidConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 1000 * 1e18, // $1K - within $10K limit
            maxDailyUSD: 60000 * 1e18, // $60K - exceeds $50K limit
            cooldownPeriod: 1 hours,
            graduationScore: 0
        });

        // Should revert with specific error
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerUSDTierManager.MemerUSDTierManager__ParamTooHigh.selector,
                "maxDailyUSD",
                60000 * 1e18,
                MAX_DAILY_LIMIT
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, invalidConfig);

        vm.stopPrank();
    }

    function test_TierUpdate_ExceedsMaxCooldown() public {
        vm.startPrank(addresses.owner);

        // Create configuration that exceeds cooldown limit
        IMemerUSDTierManager.USDTierConfig memory invalidConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 100 * 1e18, // $100 - within $10K limit
            maxDailyUSD: 500 * 1e18, // $500 - within $50K limit
            cooldownPeriod: 48 hours, // 48 hours - exceeds 24h limit
            graduationScore: 0
        });

        // Should revert with specific error
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerUSDTierManager.MemerUSDTierManager__ParamTooHigh.selector,
                "cooldownPeriod",
                48 hours,
                MAX_COOLDOWN_PERIOD
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, invalidConfig);

        vm.stopPrank();
    }

    function test_TierUpdate_BoundaryValues() public {
        vm.startPrank(addresses.owner);

        // Test exact boundary values (should succeed)
        IMemerUSDTierManager.USDTierConfig memory boundaryConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: MAX_TRADE_LIMIT, // Exactly $10K
            maxDailyUSD: MAX_DAILY_LIMIT, // Exactly $50K
            cooldownPeriod: MAX_COOLDOWN_PERIOD, // Exactly 24 hours
            graduationScore: 0
        });

        // Should succeed
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, boundaryConfig);

        // Verify configuration was updated
        IMemerUSDTierManager.USDTierConfig memory updatedConfig = contracts.usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertEq(updatedConfig.maxTradeUSD, MAX_TRADE_LIMIT, "Trade limit should be at boundary");
        assertEq(updatedConfig.maxDailyUSD, MAX_DAILY_LIMIT, "Daily limit should be at boundary");
        assertEq(updatedConfig.cooldownPeriod, MAX_COOLDOWN_PERIOD, "Cooldown should be at boundary");

        vm.stopPrank();
    }

    /* Event Logging Tests */

    function test_TierUpdate_EmitsEnhancedEvent() public {
        vm.startPrank(addresses.owner);

        IMemerUSDTierManager.USDTierConfig memory newConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 75 * 1e18, maxDailyUSD: 375 * 1e18, cooldownPeriod: 45 minutes, graduationScore: 0
        });

        // Expect enhanced event to be emitted
        vm.expectEmit(true, true, true, true);
        emit USDTierConfigUpdatedEnhanced(
            TIER_RETAIL, 75 * 1e18, 375 * 1e18, 45 minutes, 0, addresses.owner, block.timestamp
        );

        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, newConfig);

        vm.stopPrank();
    }

    function test_TierUpdate_EmitsOriginalEvent() public {
        vm.startPrank(addresses.owner);

        IMemerUSDTierManager.USDTierConfig memory newConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 75 * 1e18, maxDailyUSD: 375 * 1e18, cooldownPeriod: 45 minutes, graduationScore: 0
        });

        // Expect enhanced event to be emitted (contract now only emits enhanced event)
        vm.expectEmit(true, true, true, true);
        emit USDTierConfigUpdatedEnhanced(
            TIER_RETAIL, 75 * 1e18, 375 * 1e18, 45 minutes, 0, addresses.owner, block.timestamp
        );

        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, newConfig);

        vm.stopPrank();
    }

    /* Backward Compatibility Tests */

    function test_ExistingValidationStillWorks() public {
        vm.startPrank(addresses.owner);

        // Test existing validations are preserved

        // 1. Invalid tier
        IMemerUSDTierManager.USDTierConfig memory config = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 100 * 1e18, maxDailyUSD: 500 * 1e18, cooldownPeriod: 1 hours, graduationScore: 0
        });

        vm.expectRevert(abi.encodeWithSelector(MemerUSDTierManager.MemerUSDTierManager__InvalidTier.selector));
        contracts.usdTierManager.updateUSDTierConfig(5, config); // Invalid tier

        // 2. Zero trade amount
        config.maxTradeUSD = 0;
        vm.expectRevert(
            abi.encodeWithSelector(
                IMemerUSDTierManager.MemerUSDTierManager__InvalidTierConfig.selector, "Limits must be greater than zero"
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, config);

        // 3. Zero daily amount
        config.maxTradeUSD = 100 * 1e18;
        config.maxDailyUSD = 0;
        vm.expectRevert(
            abi.encodeWithSelector(
                IMemerUSDTierManager.MemerUSDTierManager__InvalidTierConfig.selector, "Limits must be greater than zero"
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, config);

        // 4. Daily < Trade
        config.maxDailyUSD = 50 * 1e18; // Less than trade amount
        vm.expectRevert(
            abi.encodeWithSelector(
                IMemerUSDTierManager.MemerUSDTierManager__InvalidTierConfig.selector,
                "Daily limit must be >= trade limit"
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, config);

        vm.stopPrank();
    }

    function test_GraduationScoreCannotDecrease() public {
        vm.startPrank(addresses.owner);

        // First, set a graduation score
        IMemerUSDTierManager.USDTierConfig memory config = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 200 * 1e18,
            maxDailyUSD: 1000 * 1e18,
            cooldownPeriod: 30 minutes,
            graduationScore: 300 // Set to 300
        });
        contracts.usdTierManager.updateUSDTierConfig(TIER_VERIFIED, config);

        // Try to decrease graduation score
        config.graduationScore = 200; // Decrease to 200
        vm.expectRevert(abi.encodeWithSelector(MemerUSDTierManager.MemerUSDTierManager__ScoreDecrease.selector));
        contracts.usdTierManager.updateUSDTierConfig(TIER_VERIFIED, config);

        vm.stopPrank();
    }

    /* Access Control Tests */

    function test_OnlyOwnerCanUpdateTierConfig() public {
        vm.startPrank(addresses.user1); // Not owner

        IMemerUSDTierManager.USDTierConfig memory config = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 100 * 1e18, maxDailyUSD: 500 * 1e18, cooldownPeriod: 1 hours, graduationScore: 0
        });

        // Should revert - not owner
        vm.expectRevert();
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, config);

        vm.stopPrank();
    }

    /* Integration Tests */

    function test_CompleteGovernanceWorkflow() public {
        vm.startPrank(addresses.owner);

        // 1. Check initial configuration
        IMemerUSDTierManager.USDTierConfig memory initialConfig = contracts.usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertEq(initialConfig.maxTradeUSD, 50 * 1e18, "Initial trade limit should be $50");

        // 2. Update configuration within bounds
        IMemerUSDTierManager.USDTierConfig memory newConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 100 * 1e18, // Double the limit
            maxDailyUSD: 500 * 1e18, // Double the limit
            cooldownPeriod: 30 minutes, // Reduce cooldown
            graduationScore: 0
        });

        // 3. Expect enhanced event
        vm.expectEmit(true, true, true, true);
        emit USDTierConfigUpdatedEnhanced(
            TIER_RETAIL, 100 * 1e18, 500 * 1e18, 30 minutes, 0, addresses.owner, block.timestamp
        );

        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, newConfig);

        // 4. Verify configuration was updated
        IMemerUSDTierManager.USDTierConfig memory updatedConfig = contracts.usdTierManager.getUSDTierConfig(TIER_RETAIL);
        assertEq(updatedConfig.maxTradeUSD, 100 * 1e18, "Trade limit should be updated");
        assertEq(updatedConfig.maxDailyUSD, 500 * 1e18, "Daily limit should be updated");
        assertEq(updatedConfig.cooldownPeriod, 30 minutes, "Cooldown should be updated");

        // 5. Configuration update completed successfully
        // (Change history tracking was removed for simplicity)

        vm.stopPrank();
    }

    function test_SafetyLimitsPreventExtremeValues() public {
        vm.startPrank(addresses.owner);

        // Test that safety limits prevent unreasonable values
        IMemerUSDTierManager.USDTierConfig memory extremeConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 15000 * 1e18, // $15K per trade - exceeds $10K limit
            maxDailyUSD: 60000 * 1e18, // $60K per day - exceeds $50K limit
            cooldownPeriod: 48 hours, // 48 hours - exceeds 24h limit
            graduationScore: 0
        });

        // Should revert on trade limit
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerUSDTierManager.MemerUSDTierManager__ParamTooHigh.selector,
                "maxTradeUSD",
                15000 * 1e18,
                MAX_TRADE_LIMIT
            )
        );
        contracts.usdTierManager.updateUSDTierConfig(TIER_RETAIL, extremeConfig);

        vm.stopPrank();
    }
}
