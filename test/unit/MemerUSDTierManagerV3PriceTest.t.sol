// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

/**
 * @title MemerUSDTierManagerV3PriceTest
 * @dev Test suite for V3 price calculations with real-world meme coin ratios
 * @notice Tests the exact pool ratios from production deployment: 320M MEMER / 1.2 ETH
 */
contract MemerUSDTierManagerV3PriceTest is Test {
    /* Test constants matching production deployment */
    uint256 constant MEMER_IN_POOL = 320_000_000 * 1e18; // 320M MEMER
    uint256 constant ETH_IN_POOL = 1.2 ether; // 1.2 ETH
    uint256 constant ETH_USD_PRICE = 4264.71 * 1e18; // $4264.71 per ETH

    // Expected MEMER price: (1.2 ETH / 320M MEMER) = 0.00000000375 ETH per MEMER
    // In USD: 0.00000000375 * 4264.71 = $0.000015993 per MEMER
    uint256 constant EXPECTED_MEMER_USD_PRICE = 15992662500000; // 0.000015993 (18 decimals)

    struct TestAddresses {
        address owner;
        address mockFeatures;
        address weth;
        address mockPool;
    }

    struct Contracts {
        MemerCore memerCore;
        MemerUSDTierManager usdTierManager;
        TransparentUpgradeableProxy usdTierManagerProxy;
        ProxyAdmin proxyAdmin;
    }

    TestAddresses private addresses;
    Contracts private contracts;

    function setUp() public {
        // Initialize addresses
        addresses = TestAddresses({
            owner: makeAddr("owner"),
            mockFeatures: makeAddr("mockFeatures"),
            weth: 0x4200000000000000000000000000000000000006, // Base WETH address
            mockPool: makeAddr("mockV3Pool")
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

        // Setup mock price feeds with production values
        setupProductionMockPriceFeeds();

        vm.stopPrank();
    }

    function setupProductionMockPriceFeeds() internal {
        // Mock Chainlink price feed to return $4264.71 ETH/USD (matching production)
        vm.mockCall(
            contracts.usdTierManager.getETHUSDPriceFeedAddress(),
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(
                uint80(1),
                int256(426471 * 1e6), // $4264.71 with 8 decimals
                uint256(0),
                block.timestamp,
                uint80(1)
            )
        );

        // Calculate CORRECT sqrtPriceX96 for V3 pool
        // Pool: 320M MEMER / 1.2 ETH
        // In Uniswap V3: sqrtPriceX96 = sqrt(token1/token0) * 2^96
        // token0 = WETH, token1 = MEMER
        // Price = MEMER/ETH = 320M / 1.2 = 266,666,666.67
        // sqrtPrice = sqrt(266,666,666.67) = 16,329.93
        // sqrtPriceX96 = 16,329.93 * 2^96 = 1.293790476121661e33

        // CORRECTED sqrtPriceX96 value:
        uint160 sqrtPriceX96 = 1293790476121661305550408765440000;

        // NOTE: The previous test used 1267650600228229401496992123739 which was INCORRECT
        // That value represented a price of 256 MEMER/ETH instead of 266,666,666.67 MEMER/ETH
        // This caused the ~4x error in the test results

        // Mock V3 pool
        vm.mockCall(
            addresses.mockPool,
            abi.encodeWithSignature("token0()"),
            abi.encode(addresses.weth) // WETH is token0
        );

        vm.mockCall(
            addresses.mockPool,
            abi.encodeWithSignature("token1()"),
            abi.encode(address(contracts.memerCore)) // MEMER is token1
        );

        // Mock slot0() to return the CORRECT sqrtPriceX96
        vm.mockCall(
            addresses.mockPool,
            abi.encodeWithSignature("slot0()"),
            abi.encode(
                sqrtPriceX96, // sqrtPriceX96
                int24(0), // tick
                uint16(0), // observationIndex
                uint16(0), // observationCardinality
                uint16(0), // observationCardinalityNext
                uint8(0), // feeProtocol
                true // unlocked
            )
        );

        // Mock liquidity
        vm.mockCall(
            addresses.mockPool,
            abi.encodeWithSignature("liquidity()"),
            abi.encode(uint128(1e18)) // Some liquidity
        );

        // Mock getReserves() to fail (V2 function) - this will make it try V3
        vm.mockCallRevert(addresses.mockPool, abi.encodeWithSignature("getReserves()"), abi.encode("Not a V2 pool"));

        // CRITICAL: Mock balanceOf() for dynamic weighted pricing
        // The new pricing logic checks token balances in the pool
        vm.mockCall(
            address(contracts.memerCore),
            abi.encodeWithSignature("balanceOf(address)", addresses.mockPool),
            abi.encode(MEMER_IN_POOL) // 320M MEMER
        );

        vm.mockCall(
            makeAddr("weth"), // WETH address from initialization
            abi.encodeWithSignature("balanceOf(address)", addresses.mockPool),
            abi.encode(ETH_IN_POOL) // 1.2 ETH
        );

        // Configure and set default pool (replaces legacy setPoolAddress)
        contracts.usdTierManager.configurePool(addresses.mockPool, makeAddr("dexRouter"), "MockDEX");
        contracts.usdTierManager.setDefaultPool(addresses.mockPool);
    }

    /* Test Functions */

    function testV3PriceCalculationProductionRatios() public view {
        console.log("Testing V3 Price Calculation with Production Ratios");
        console.log("Pool: 320M MEMER / 1.2 ETH");
        console.log("ETH/USD: $4264.71");
        console.log("Expected MEMER/USD: $0.000015993");

        uint256 memerUsdPrice = contracts.usdTierManager.getMemerUSDPrice();
        console.log("MEMER/USD price returned:", memerUsdPrice);
        console.log("Expected MEMER/USD price:", EXPECTED_MEMER_USD_PRICE);

        // Allow 1% tolerance for precision
        uint256 tolerance = EXPECTED_MEMER_USD_PRICE / 100;
        uint256 diff = memerUsdPrice > EXPECTED_MEMER_USD_PRICE
            ? memerUsdPrice - EXPECTED_MEMER_USD_PRICE
            : EXPECTED_MEMER_USD_PRICE - memerUsdPrice;
        console.log("Difference:", diff);
        console.log("Tolerance (1%):", tolerance);

        // This test will PASS if the V3 calculation is correct
        assertGt(memerUsdPrice, 0, "Price should not be zero");
        assertApproxEqRel(
            memerUsdPrice,
            EXPECTED_MEMER_USD_PRICE,
            0.01e18, // 1% tolerance
            "Price should be within 1% of expected value"
        );
    }

    function testV3PriceCalculationVerifyETHUSDPrice() public view {
        uint256 ethUsdPrice = contracts.usdTierManager.getETHUSDPrice();
        console.log("ETH/USD price:", ethUsdPrice);
        console.log("Expected:", ETH_USD_PRICE);

        assertEq(ethUsdPrice, ETH_USD_PRICE, "ETH/USD price should match");
    }

    function testV3PriceCalculationVerifyPoolAddress() public view {
        address[] memory configuredPools = contracts.usdTierManager.getConfiguredPools();
        console.log("Number of configured pools:", configuredPools.length);
        console.log("First pool address:", configuredPools[0]);
        console.log("Expected:", addresses.mockPool);

        assertEq(configuredPools.length, 1, "Should have 1 configured pool");
        assertEq(configuredPools[0], addresses.mockPool, "Pool address should be set");
    }

    function testV3PriceCalculationConvertMEMERToUSD() public view {
        // Try to convert 1M MEMER to USD
        uint256 memerAmount = 1_000_000 * 1e18;
        uint256 usdValue = contracts.usdTierManager.convertMEMERToUSD(memerAmount);

        console.log("Testing MEMER to USD Conversion");
        console.log("MEMER amount:", memerAmount / 1e18);
        console.log("USD value:", usdValue / 1e18);

        // Expected: 1M MEMER * 0.000015993 = $15.993
        uint256 expectedUsdValue = 15993 * 1e15; // $15.993

        console.log("Expected USD value:", expectedUsdValue / 1e18);

        assertGt(usdValue, 0, "USD value should not be zero");
        assertApproxEqRel(
            usdValue,
            expectedUsdValue,
            0.01e18, // 1% tolerance
            "USD value should be within 1% of expected"
        );
    }

    function testV3PriceCalculationConvertUSDToMEMER() public view {
        // Try to convert $100 to MEMER
        uint256 usdAmount = 100 * 1e18;
        uint256 memerAmount = contracts.usdTierManager.convertUSDToMEMER(usdAmount);

        console.log("Testing USD to MEMER Conversion");
        console.log("USD amount:", usdAmount / 1e18);
        console.log("MEMER amount:", memerAmount / 1e18);

        // Expected: $100 / 0.000015993 = 6,252,735 MEMER
        uint256 expectedMemerAmount = 6_252_735 * 1e18;

        console.log("Expected MEMER amount:", expectedMemerAmount / 1e18);

        assertGt(memerAmount, 0, "MEMER amount should not be zero");
        assertApproxEqRel(
            memerAmount,
            expectedMemerAmount,
            0.01e18, // 1% tolerance
            "MEMER amount should be within 1% of expected"
        );
    }
}
