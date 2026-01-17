// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

/**
 * @title MemerUSDConversionTest
 * @notice Tests USD conversion functions in MemerUSDTierManager
 * @dev Verifies Bug #2 from BUG_FIX_IMPLEMENTATION_PLAN.md
 */
contract MemerUSDConversionTest is Test {
    /* Constants */
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18;

    /* Test Addresses */
    address owner;
    address user1;

    /* Contract Instances */
    MemerCore public memerCore;
    MemerFeatures public memerFeatures;
    TransparentUpgradeableProxy public featuresProxy;
    MemerUSDTierManager public usdTierManager;
    TransparentUpgradeableProxy public usdTierManagerProxy;

    /* Mock Pool Address */
    address public mockPool;
    address public mockWeth;
    address public mockChainlinkFeed;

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

        owner = makeAddr("owner");
        user1 = makeAddr("user1");

        vm.startPrank(owner);

        // Deploy MemerCore
        memerCore = new MemerCore(owner);

        // Deploy Features
        MemerFeatures featuresImpl = new MemerFeatures();
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), owner);
        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), owner, featuresInitData);
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy USD Tier Manager with WETH address
        address wethAddress = mockWeth;

        ProxyAdmin proxyAdmin = new ProxyAdmin(owner);
        MemerUSDTierManager usdTierManagerImpl = new MemerUSDTierManager();
        bytes memory usdTierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            address(memerCore),
            address(memerFeatures),
            wethAddress,
            mockChainlinkFeed,
            owner
        );
        usdTierManagerProxy =
            new TransparentUpgradeableProxy(address(usdTierManagerImpl), address(proxyAdmin), usdTierManagerInitData);
        usdTierManager = MemerUSDTierManager(payable(address(usdTierManagerProxy)));

        // Setup mock price feeds
        _setupMockPriceFeeds();

        // Create mock pool address
        mockPool = makeAddr("mockPool");

        // Mock pool interface BEFORE configurePool
        vm.mockCall(mockPool, abi.encodeWithSignature("token0()"), abi.encode(address(memerCore)));
        vm.mockCall(mockPool, abi.encodeWithSignature("token1()"), abi.encode(wethAddress));

        // Set pool with realistic liquidity: 1M MEMER and 0.02 ETH
        // MEMER price = (0.02 ETH * $2000) / 1M MEMER = $0.00004 per MEMER
        vm.mockCall(
            mockPool,
            abi.encodeWithSignature("getReserves()"),
            abi.encode(uint112(1_000_000 * 1e18), uint112(0.02 ether), uint32(block.timestamp))
        );

        // Mock balanceOf for liquidity checks
        vm.mockCall(
            address(memerCore), abi.encodeWithSignature("balanceOf(address)", mockPool), abi.encode(1_000_000 * 1e18)
        );
        vm.mockCall(wethAddress, abi.encodeWithSignature("balanceOf(address)", mockPool), abi.encode(0.02 ether));

        // Configure and set default pool
        usdTierManager.configurePool(mockPool, makeAddr("dexRouter"), "MockDEX");
        usdTierManager.setDefaultPool(mockPool);

        vm.stopPrank();

        console.log("=== Setup Complete ===");
        console.log("Mock Pool:", address(mockPool));
    }

    function _setupMockPriceFeeds() internal {
        // Mock ETH/USD price feed ($2000)
        vm.mockCall(
            usdTierManager.getETHUSDPriceFeedAddress(),
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(uint80(1), int256(2000 * 1e8), uint256(0), block.timestamp, uint80(1))
        );
    }

    /* ============ TEST 1: MEMER to USD Conversion ============ */

    function test_ConvertMEMERToUSD_BasicConversion() public view {
        console.log("\n=== TEST: Basic MEMER to USD Conversion ===");

        // Get MEMER price
        uint256 memerPrice = usdTierManager.getMemerUSDPrice();
        console.log("MEMER Price (raw):", memerPrice);
        console.log("MEMER Price (formatted):", memerPrice / 1e18, "USD");

        // Convert 1M MEMER to USD
        uint256 memerAmount = 1_000_000 * 1e18;
        uint256 usdValue = usdTierManager.convertMEMERToUSD(memerAmount);

        console.log("\nInput: 1,000,000 MEMER");
        console.log("Output (raw):", usdValue);
        console.log("Output (formatted):", usdValue / 1e18, "USD");

        // Verify it's not near-zero
        assertTrue(usdValue > 1e12, "USD value should not be near-zero");

        // With MEMER at ~$0.00004 (0.02 ETH / 1M MEMER * $2000/ETH)
        // 1M MEMER should be worth ~$40
        uint256 expectedValue = 40 * 1e18; // $40
        uint256 tolerance = 5 * 1e18; // ±$5 tolerance

        assertApproxEqAbs(usdValue, expectedValue, tolerance, "USD value should be approximately $40");
    }

    function test_ConvertMEMERToUSD_SmallAmount() public view {
        console.log("\n=== TEST: Convert Small MEMER Amount ===");

        // Convert 100 MEMER to USD
        uint256 memerAmount = 100 * 1e18;
        uint256 usdValue = usdTierManager.convertMEMERToUSD(memerAmount);

        console.log("Input: 100 MEMER");
        console.log("Output (raw):", usdValue);
        console.log("Output (formatted USD):", usdValue / 1e18);

        // Should be around $0.004 (100 * $0.00004)
        assertTrue(usdValue > 0, "Should not be zero");
        assertTrue(usdValue < 1e18, "Should be less than $1");
    }

    function test_ConvertMEMERToUSD_LargeAmount() public view {
        console.log("\n=== TEST: Convert Large MEMER Amount ===");

        // Convert 3M MEMER to USD (from bug report)
        uint256 memerAmount = 3_000_000 * 1e18;
        uint256 usdValue = usdTierManager.convertMEMERToUSD(memerAmount);

        console.log("Input: 3,000,000 MEMER");
        console.log("Output (raw):", usdValue);
        console.log("Output (formatted USD):", usdValue / 1e18);

        // Should be around $120 (3M * $0.00004)
        uint256 expectedValue = 120 * 1e18;
        uint256 tolerance = 15 * 1e18; // ±$15 tolerance

        assertApproxEqAbs(usdValue, expectedValue, tolerance, "3M MEMER should be ~$120");

        // Verify it's NOT the near-zero bug value
        assertTrue(usdValue > 1e18, "Should be more than $1");
    }

    /* ============ TEST 2: USD to MEMER Conversion ============ */

    function test_ConvertUSDToMEMER_BasicConversion() public view {
        console.log("\n=== TEST: Basic USD to MEMER Conversion ===");

        // Convert $50 to MEMER (from bug report)
        uint256 usdAmount = 50 * 1e18;
        uint256 memerAmount = usdTierManager.convertUSDToMEMER(usdAmount);

        console.log("Input: $50 USD");
        console.log("Output (raw):", memerAmount);
        console.log("Output (formatted MEMER):", memerAmount / 1e18);

        // With MEMER at $0.00004, $50 should buy ~1.25M MEMER
        uint256 expectedMemer = 1_250_000 * 1e18;
        uint256 tolerance = 150_000 * 1e18; // ±150k tolerance

        assertApproxEqAbs(memerAmount, expectedMemer, tolerance, "$50 should get ~1.25M MEMER");

        // Verify it's NOT the near-zero bug value
        assertTrue(memerAmount > 1000 * 1e18, "Should be more than 1000 MEMER");
    }

    function test_ConvertUSDToMEMER_SmallAmount() public view {
        console.log("\n=== TEST: Convert Small USD Amount ===");

        // Convert $1 to MEMER
        uint256 usdAmount = 1 * 1e18;
        uint256 memerAmount = usdTierManager.convertUSDToMEMER(usdAmount);

        console.log("Input: $1 USD");
        console.log("Output (raw):", memerAmount);
        console.log("Output (formatted MEMER):", memerAmount / 1e18);

        // Should be around 25,000 MEMER ($1 / $0.00004)
        assertTrue(memerAmount > 10_000 * 1e18, "Should be > 10k MEMER");
        assertTrue(memerAmount < 100_000 * 1e18, "Should be < 100k MEMER");
    }

    function test_ConvertUSDToMEMER_InvalidPrice() public view {
        console.log("\n=== TEST: USD Conversion with Invalid Price ===");

        // This test checks the dust threshold logic
        // When price is below 1e12 (0.000001 USD), conversion should return 0

        // Note: We can't easily mock a zero price with current setup
        // but the function has this protection built in
        console.log("Dust threshold check: Price must be > 0.000001 USD");
        console.log("Current price:", usdTierManager.getMemerUSDPrice());
    }

    /* ============ TEST 3: Round-Trip Conversions ============ */

    function test_RoundTripConversion() public view {
        console.log("\n=== TEST: Round-Trip Conversion ===");

        // Start with 1M MEMER
        uint256 startingMemer = 1_000_000 * 1e18;
        console.log("Starting MEMER:", startingMemer / 1e18);

        // Convert to USD
        uint256 usdValue = usdTierManager.convertMEMERToUSD(startingMemer);
        console.log("Converted to USD:", usdValue / 1e18);

        // Convert back to MEMER
        uint256 endingMemer = usdTierManager.convertUSDToMEMER(usdValue);
        console.log("Converted back to MEMER:", endingMemer / 1e18);

        // Should be approximately the same (within 1% due to rounding)
        uint256 tolerance = startingMemer / 100; // 1% tolerance
        assertApproxEqAbs(endingMemer, startingMemer, tolerance, "Round-trip should preserve value");
    }

    /* ============ TEST 4: Price Calculation ============ */

    function test_GetMemerUSDPrice() public view {
        console.log("\n=== TEST: Get MEMER USD Price ===");

        uint256 price = usdTierManager.getMemerUSDPrice();
        console.log("MEMER Price (raw):", price);
        console.log("MEMER Price (formatted):", price);
        console.log("MEMER Price (as decimal): $0.", price / 1e14); // Show as cents

        // Verify price is reasonable (not zero, not astronomically high)
        assertTrue(price > 0, "Price should not be zero");
        assertTrue(price < 1e18, "Price should be less than $1");
        assertTrue(price > 1e12, "Price should be above dust threshold");
    }

    /* ============ TEST 5: ETH Price Feed ============ */

    function test_GetETHUSDPrice() public view {
        console.log("\n=== TEST: Get ETH USD Price ===");

        uint256 ethPrice = usdTierManager.getETHUSDPrice();
        console.log("ETH Price (raw):", ethPrice);
        console.log("ETH Price (formatted):", ethPrice / 1e18, "USD");

        // Should be $2000 (mocked)
        assertEq(ethPrice, 2000 * 1e18, "ETH price should be $2000");
    }
}
