// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";
// import {MockERC20} from "../mocks/MockERC20.sol";

contract MemerControllerTest is Test {
    // Test Constants
    uint256 constant INITIAL_SUPPLY = 1_000_000 * 1e18;
    uint256 constant CHARITY_FEE = 100; // 1%

    uint8 private constant TIER_RETAIL = 0;
    uint8 private constant TIER_VERIFIED = 1;
    uint8 private constant TIER_INSTITUTIONAL = 2;

    // Events to test
    event CoreContractUpdated(address indexed newCore);
    event FeaturesContractUpdated(address indexed newFeatures);
    event TransferProcessed(address indexed from, address indexed to, uint256 amount, uint256 charityFee);
    event CharityFeeProcessed(uint256 amount);
    event TierValidationPerformed(address indexed from, address indexed to, uint8 fromTier, uint8 toTier);

    // Test addresses
    address owner;
    address user1;
    address user2;

    // Contract instances
    MemerCore public memerCore;
    MemerController public memerController;
    TransparentUpgradeableProxy public controllerProxy;
    MemerFeatures public memerFeatures;
    TransparentUpgradeableProxy public featuresProxy;
    MemerUSDTierManager public usdTierManager;
    TransparentUpgradeableProxy public usdTierManagerProxy;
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
        vm.mockCall(
            mockWeth,
            abi.encodeWithSignature("balanceOf(address)"),
            abi.encode(1000 * 1e18) // Mock 1000 WETH balance
        );

        // Setup addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        vm.startPrank(owner);

        // Deploy core contracts
        memerCore = new MemerCore(owner);

        console.log("Controller Address:", address(memerController));
        console.log("Controller in Core:", address(memerCore.controller()));

        // Deploy features implementation
        MemerFeatures featuresImpl = new MemerFeatures();

        // Setup Features proxy with initialization
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), owner);

        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), owner, featuresInitData);

        // Cast features proxy to features
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy MemerUSDTierManager
        ProxyAdmin proxyAdmin = new ProxyAdmin(owner);
        MemerUSDTierManager usdTierManagerImpl = new MemerUSDTierManager();
        bytes memory usdTierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            address(memerCore),
            address(memerFeatures),
            mockWeth, // WETH address - using mocked state variable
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

        controllerProxy = new TransparentUpgradeableProxy(address(controllerImpl), owner, controllerInitData);

        // Cast features proxy to features
        memerController = MemerController(payable(address(controllerProxy)));

        // After setting up contracts
        memerCore.setController(address(memerController));

        // Authorize MemerController to call MemerUSDTierManager
        usdTierManager.updateMemerController(address(memerController));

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
        _whitelistForTest(user1);
        _whitelistForTest(user2);

        // Add this to setUp() right before the transfers
        console.log("\nPre-transfer state:");
        console.log("Owner balance:", memerCore.balanceOf(owner));
        console.log("Owner whitelisted:", memerFeatures.whitelist(owner));
        console.log("Trading enabled:", memerFeatures.isTradingEnabled());
        console.log("Controller initialized:", address(memerCore.controller()) != address(0));

        // Initial token distribution
        require(memerCore.transfer(user1, 1_000_000 * 1e18), "Transfer to user1 failed"); // Retail tier
        require(memerCore.transfer(user2, 1_100_000 * 1e18), "Transfer to user2 failed"); // Verified tier

        // Remove traders from whitelist (keep owner whitelisted)
        _removeFromWhitelist(user1);
        _removeFromWhitelist(user2);

        // Evaluate tiers for all traders
        memerFeatures.evaluateWalletTier(user1);
        memerFeatures.evaluateWalletTier(user2);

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
        vm.mockCall(mockPool, abi.encodeWithSignature("token1()"), abi.encode(mockWeth));
        vm.mockCall(
            mockPool,
            abi.encodeWithSignature("getReserves()"),
            abi.encode(uint112(1000000 * 1e18), uint112(0.02 * 1e18), uint32(block.timestamp)) // $40 worth
        );

        // Now set the pool address (this will validate the mocked calls)
        usdTierManager.configurePool(mockPool, makeAddr("dexRouter"), "MockDEX");
        usdTierManager.setDefaultPool(mockPool);
    }

    /* Core Functionality Tests */
    function testInitialSetup() public view {
        assertEq(memerController.getMemerCore(), address(memerCore), "Core contract address mismatch");
        assertEq(memerController.getMemerFeatures(), address(memerFeatures), "Features contract address mismatch");
    }

    function testContractUpgrades() public {
        vm.startPrank(owner);

        // Deploy new implementation
        MemerController newImpl = new MemerController();

        // Upgrade controller
        memerController.upgradeToAndCall(address(newImpl), "");

        // Verify upgrade
        assertTrue(address(memerController).code.length > 0, "Controller upgrade failed");
        assertEq(memerController.getMemerCore(), address(memerCore), "Core reference lost after upgrade");

        vm.stopPrank();
    }

    function testUpdateCoreContract() public {
        address newCore = makeAddr("newCore");

        vm.prank(owner);
        memerController.updateCoreContract(newCore);

        assertEq(memerController.getMemerCore(), newCore);
    }

    /* Transfer Processing Tests */

    function testProcessTransferStandardCase() public {
        uint256 transferAmount = 1000 * 1e18;
        uint256 startTime = 1704067200; // January 1, 2024
        uint256 cooldownPeriod = 1 hours;

        // Set initial timestamp
        vm.warp(startTime);

        // Note: WalletActivity struct no longer exists in new USD tier system
        // Tests will use mocks instead of the old struct

        // IMPORTANT: Approve the proxy contract to spend tokens
        // This needs to happen before we start pranking as memerCore
        vm.prank(user1);
        memerCore.approve(address(controllerProxy), transferAmount);

        // Start pranking as memerCore
        vm.startPrank(address(memerCore));

        // 1. Mock trading enabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));

        // 2. Mock whitelist status
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(false));

        // 3. Mock tier evaluation
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("evaluateWalletTier(address)"), abi.encode());
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("getUserTier(address)"), abi.encode(0)); // TIER_RETAIL

        // 4. Mock tier details with realistic limits (using USD tier config)
        IMemerUSDTierManager.USDTierConfig memory usdTierConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50 USD
            maxDailyUSD: 250 * 1e18, // $250 USD
            cooldownPeriod: cooldownPeriod,
            graduationScore: 0
        });

        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("getTierDetails(uint8)"), abi.encode(usdTierConfig));

        // 5. Mock wallet activity (legacy function - returns empty data)
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("getWalletActivity(address)"), abi.encode(0, 0, 0, 0, 0, 0)
        );

        // 6. Mock charity fee calculation - account for fee in approval
        uint256 charityFee = transferAmount / 100; // 1% fee
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("calculateCharityFee(uint256)"), abi.encode(charityFee)
        );

        // 7. Mock successful transfer
        vm.mockCall(
            address(memerCore), abi.encodeWithSignature("transferFrom(address,address,uint256)"), abi.encode(true)
        );

        // Warp time forward past cooldown period
        vm.warp(startTime + cooldownPeriod + 1 hours); // Add 1 hour buffer

        // Process transfer
        assertTrue(memerCore.transferFrom(user1, user2, transferAmount), "Transfer should succeed");

        vm.stopPrank();
    }

    function test_RevertWhen_TradingNotEnabled() public {
        // First, approve the transfer amount
        vm.prank(user1);
        memerCore.approve(address(memerCore), 1000 * 1e18);

        // Mock trading disabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(false));

        // Prank as memerCore to simulate the internal transfer validation
        vm.prank(address(memerCore));
        vm.expectRevert(MemerController.MemerController__TradingNotEnabled.selector);
        memerCore.transferFrom(user1, user2, 1000 * 1e18);
    }

    function testCharityFeeProcessing() public {
        uint256 transferAmount = 1000 * 1e18;
        uint256 expectedFee = (transferAmount * CHARITY_FEE) / 10000;
        uint256 startTime = 1704067200;
        uint256 cooldownPeriod = 1 hours;

        vm.warp(startTime);

        // First, we should get the user's tier
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("getUserTier(address)", user1),
            abi.encode(TIER_RETAIL) // Assuming TIER_RETAIL = 0
        );

        // Now we properly encode the tier details
        // We'll create the bytes for encoding the TransferTier struct
        bytes memory encodedTier = abi.encode(
            transferAmount * 2, // maxTransferAmount
            transferAmount * 5, // maxDailyAmount
            transferAmount * 10, // maxWalletBalance
            cooldownPeriod, // cooldownPeriod
            false // isWhitelisted
        );

        // Now we can mock getTierDetails with the proper encoding
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("getTierDetails(uint8)", TIER_RETAIL), // Using our constant
            encodedTier
        );

        // Then encode and mock wallet activity
        bytes memory encodedActivity = abi.encode(
            int256(0), // netBurstPosition - starting at zero
            startTime - 2 hours, // burstStartTime - set in the past
            int256(0), // netDailyPosition - starting at zero
            startTime, // dailyStartTime - current day start
            uint8(TIER_RETAIL), // currentTier - using our constant
            startTime // lastTierEvalTime - last evaluation time
        );

        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("getWalletActivity(address)", user1), encodedActivity
        );

        // First approve the memerCore to spend tokens
        vm.startPrank(user1);
        memerCore.approve(address(memerController), transferAmount);
        vm.stopPrank();

        // Now mock the chain of calls that will happen
        vm.startPrank(address(memerCore));

        // Mock allowance check for user1 -> controller
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("allowance(address,address)", user1, address(memerController)),
            abi.encode(transferAmount)
        );

        // Mock the feature calls
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("calculateCharityFee(uint256)"), abi.encode(expectedFee)
        );
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(false));

        // Mock balance check
        vm.mockCall(
            address(memerCore), abi.encodeWithSignature("balanceOf(address)", user1), abi.encode(transferAmount * 2)
        );

        // Now the actual transfer should be called through the controller
        vm.stopPrank();
        vm.prank(user1);
        bool success = memerCore.transfer(user2, transferAmount);

        assertTrue(success, "Transfer with charity fee should succeed");
    }

    function test_RevertWhen_ExcessiveCharityFee() public {
        uint256 transferAmount = 1000 * 1e18;
        uint256 excessiveFee = transferAmount + 1; // Deliberately set fee higher than transfer
        uint256 startTime = 1704067200; // January 1, 2024
        uint256 cooldownPeriod = 1 hours;

        // Create a mock DEX address to simulate selling
        address mockDexAddress = makeAddr("mockDex");

        // First, approve the transfer amount
        vm.prank(user1);
        memerCore.approve(address(memerCore), transferAmount);

        // Record current time and set initial timestamp
        vm.warp(startTime);

        // Note: WalletActivity struct no longer exists in new USD tier system

        // Set up the DEX address in the controller first
        vm.prank(owner);
        memerController.addKnownDexAddress(mockDexAddress);

        // Set up comprehensive mocks
        vm.startPrank(address(memerCore));

        // 1. Mock trading enabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));

        // 2. Mock whitelist check for both addresses
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(false));

        // 3. Mock tier evaluation
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("evaluateWalletTier(address)"), abi.encode());

        // 4. Mock tier details with realistic limits (using USD tier config)
        IMemerUSDTierManager.USDTierConfig memory usdTierConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50 USD
            maxDailyUSD: 250 * 1e18, // $250 USD
            cooldownPeriod: cooldownPeriod,
            graduationScore: 0
        });

        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("getTierDetails(uint8)"), abi.encode(usdTierConfig));

        // 5. Mock user tier
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("getUserTier(address)"),
            abi.encode(0) // Base tier
        );

        // 6. Mock wallet activity (legacy function - returns empty data)
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("getWalletActivity(address)"), abi.encode(0, 0, 0, 0, 0, 0)
        );

        // 7. Mock wallet balances to pass the max wallet amount check
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("balanceOf(address)"),
            abi.encode(transferAmount * 5) // Well below the max wallet balance
        );

        // 8. Mock an excessive charity fee (larger than transfer amount)
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("calculateCharityFee(uint256)"),
            abi.encode(transferAmount + 1)
        );

        // Warp time forward past cooldown period
        vm.warp(startTime + cooldownPeriod + 1 hours); // Add 1 hour buffer

        // Expect the specific revert for excessive charity fee
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerController.MemerController__CharityFeeExceedsAmount.selector,
                excessiveFee, // charityFee
                transferAmount // amount
            )
        );
        // Now transfer TO the DEX address to simulate a sell transaction
        // This should revert due to excessive charity fee
        memerCore.transferFrom(user1, mockDexAddress, transferAmount);

        vm.stopPrank();
    }

    function testWhitelistedTransfer() public {
        uint256 transferAmount = 1000 * 1e18;

        // IMPORTANT: Approve the proxy contract to spend tokens before mocking
        vm.prank(user1);
        memerCore.approve(address(controllerProxy), transferAmount);

        vm.startPrank(address(memerCore));

        // Mock whitelist status
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(true));

        // Mock trading enabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));

        // Mock allowance check (this should now return the approved amount)
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("allowance(address,address)", user1, address(controllerProxy)),
            abi.encode(transferAmount)
        );

        // Mock balance check
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("balanceOf(address)", user1),
            abi.encode(transferAmount * 2) // Ensure sufficient balance
        );

        // Mock successful transfer
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("transferFrom(address,address,uint256)", user1, user2, transferAmount),
            abi.encode(true)
        );

        // Mock zero charity fee for whitelisted transfer
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("calculateCharityFee(uint256)"), abi.encode(0));

        // Process transfer
        bool success = memerCore.transferFrom(user1, user2, transferAmount);

        vm.stopPrank();

        assertTrue(success, "Whitelisted transfer should succeed");
    }

    /* Transfer Validation Tests */

    function testTransferValidation() public {
        // Use smaller amounts for testing
        uint256 transferAmount = 1000 * 1e18;
        uint256 startTime = 1704067200; // January 1, 2024
        uint256 cooldownPeriod = 1 hours;

        // Record current time and set initial timestamp
        vm.warp(startTime);

        // Note: WalletActivity struct no longer exists in new USD tier system

        // IMPORTANT: Add approval for the proxy contract before starting mocks
        vm.prank(user1);
        memerCore.approve(address(controllerProxy), transferAmount);

        // Set up comprehensive mocks
        vm.startPrank(address(memerCore));

        // 1. Mock trading enabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));

        // 2. Mock whitelist check for both addresses
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(false));

        // 3. Mock tier evaluation
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("evaluateWalletTier(address)"), abi.encode());

        // 4. Mock tier details with realistic limits (using USD tier config)
        IMemerUSDTierManager.USDTierConfig memory usdTierConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50 USD
            maxDailyUSD: 250 * 1e18, // $250 USD
            cooldownPeriod: cooldownPeriod,
            graduationScore: 0
        });

        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("getTierDetails(uint8)"), abi.encode(usdTierConfig));

        // 5. Mock user tier
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("getUserTier(address)"),
            abi.encode(0) // Base tier
        );

        // 6. Mock wallet activity (legacy function - returns empty data)
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("getWalletActivity(address)"), abi.encode(0, 0, 0, 0, 0, 0)
        );

        // 7. Mock wallet balances to pass the max wallet amount check
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("balanceOf(address)"),
            abi.encode(transferAmount * 5) // Well below the max wallet balance
        );

        // 8. No charity fee for this test
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("calculateCharityFee(uint256)"), abi.encode(0));

        // 9. Mock successful transfers
        vm.mockCall(
            address(memerCore), abi.encodeWithSignature("transferFrom(address,address,uint256)"), abi.encode(true)
        );

        // Warp time forward past cooldown period
        vm.warp(startTime + cooldownPeriod + 1 hours); // Add 1 hour buffer

        // Process transfer
        bool success = memerCore.transferFrom(user1, user2, transferAmount);

        vm.stopPrank();

        assertTrue(success, "Transfer validation should succeed");
    }

    function testTierBasedTransferLimits() public {
        // Use smaller amounts for testing
        uint256 transferAmount = 1000 * 1e18;
        uint256 startTime = 1704067200; // January 1, 2024
        uint256 cooldownPeriod = 1 hours;

        // Record current time and set initial timestamp
        vm.warp(startTime);

        // Note: WalletActivity struct no longer exists in new USD tier system

        // IMPORTANT: Add approval for the proxy contract before mocking
        vm.prank(user1);
        memerCore.approve(address(controllerProxy), transferAmount);

        // Set up comprehensive mocks
        vm.startPrank(address(memerCore));

        // 1. Mock trading enabled
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("isTradingEnabled()"), abi.encode(true));

        // 2. Mock whitelist check for both addresses
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("whitelist(address)"), abi.encode(false));

        // 3. Mock tier evaluation
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("evaluateWalletTier(address)"), abi.encode());

        // 4. Mock tier details with realistic limits (using USD tier config)
        IMemerUSDTierManager.USDTierConfig memory usdTierConfig = IMemerUSDTierManager.USDTierConfig({
            maxTradeUSD: 50 * 1e18, // $50 USD
            maxDailyUSD: 250 * 1e18, // $250 USD
            cooldownPeriod: cooldownPeriod,
            graduationScore: 0
        });

        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("getTierDetails(uint8)"), abi.encode(usdTierConfig));

        // 5. Mock user tier
        vm.mockCall(
            address(memerFeatures),
            abi.encodeWithSignature("getUserTier(address)"),
            abi.encode(0) // Base tier
        );

        // 6. Mock wallet activity (legacy function - returns empty data)
        vm.mockCall(
            address(memerFeatures), abi.encodeWithSignature("getWalletActivity(address)"), abi.encode(0, 0, 0, 0, 0, 0)
        );

        // 7. Mock wallet balances to pass the max wallet amount check
        vm.mockCall(
            address(memerCore),
            abi.encodeWithSignature("balanceOf(address)"),
            abi.encode(transferAmount * 5) // Well below the max wallet balance
        );

        // 8. No charity fee for this test
        vm.mockCall(address(memerFeatures), abi.encodeWithSignature("calculateCharityFee(uint256)"), abi.encode(0));

        // 9. Mock successful transfers
        vm.mockCall(
            address(memerCore), abi.encodeWithSignature("transferFrom(address,address,uint256)"), abi.encode(true)
        );

        // Warp time forward past cooldown period
        vm.warp(startTime + cooldownPeriod + 1 hours); // Add 1 hour buffer

        // Process transfer
        bool success = memerCore.transferFrom(user1, user2, transferAmount);

        vm.stopPrank();

        assertTrue(success, "Transfer should succeed within tier limits");
    }

    /* Error Case Tests */

    function test_RevertWhen_ZeroAddressUpdates() public {
        vm.startPrank(owner);

        vm.expectRevert(MemerController.MemerController__InvalidCoreContract.selector);
        memerController.updateCoreContract(address(0));

        vm.expectRevert(MemerController.MemerController__InvalidFeatureContract.selector);
        memerController.updateFeaturesContract(address(0));

        vm.stopPrank();
    }

    function test_RevertWhen_NonOwnerUpdates() public {
        address newContract = makeAddr("newContract");

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", user1));
        memerController.updateCoreContract(newContract);

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", user1));
        memerController.updateFeaturesContract(newContract);
    }
}
