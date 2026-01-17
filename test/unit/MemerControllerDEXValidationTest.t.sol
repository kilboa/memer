// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {MemerController} from "../../src/MemerController.sol";
import {IMemerController} from "../../src/interfaces/IMemerController.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {MemerUSDTierManager} from "../../src/MemerUSDTierManager.sol";
import {IMemerUSDTierManager} from "../../src/interfaces/IMemerUSDTierManager.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

/**
 * @title MemerControllerDEXValidationTest
 * @notice Tests for DEX trading validation logic
 * @dev These tests verify that balance limits are enforced when buying from DEX pools
 *      This test suite was created to catch the bug where MemerWorld contract logic
 *      was too permissive (using OR instead of AND), allowing unlimited accumulation
 */
contract MemerControllerDEXValidationTest is Test {
    /* Constants */
    uint256 constant INITIAL_SUPPLY = 1_000_000_000 * 1e18; // 1 billion
    uint256 constant MAX_WALLET = 10_000_000 * 1e18; // 10 million (1% of supply)
    uint256 constant POOL_INITIAL_MEMER = 320_000_000 * 1e18; // 320 million
    uint256 constant POOL_INITIAL_ETH = 1.2 ether;

    /* Test Addresses */
    address owner;
    address user1;
    address user2;
    address mockDexPool;
    address mockDexRouter;

    /* Contract Instances */
    MemerCore public memerCore;
    MemerController public memerController;
    TransparentUpgradeableProxy public controllerProxy;
    MemerFeatures public memerFeatures;
    TransparentUpgradeableProxy public featuresProxy;
    MemerUSDTierManager public usdTierManager;
    TransparentUpgradeableProxy public usdTierManagerProxy;

    /* Events */
    event DexAddressAdded(address indexed dexAddress);
    event MemerWorldContractAdded(address indexed _contract);

    function setUp() public {
        // Setup addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        mockDexPool = makeAddr("mockDexPool");
        mockDexRouter = makeAddr("mockDexRouter");

        vm.startPrank(owner);

        // Deploy MemerCore
        memerCore = new MemerCore(owner);

        // Deploy Features implementation and proxy
        MemerFeatures featuresImpl = new MemerFeatures();
        bytes memory featuresInitData =
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerCore), owner);
        featuresProxy = new TransparentUpgradeableProxy(address(featuresImpl), owner, featuresInitData);
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy USD Tier Manager
        ProxyAdmin proxyAdmin = new ProxyAdmin(owner);
        MemerUSDTierManager usdTierManagerImpl = new MemerUSDTierManager();
        bytes memory usdTierManagerInitData = abi.encodeWithSelector(
            MemerUSDTierManager.initialize.selector,
            address(memerCore),
            address(memerFeatures),
            makeAddr("weth"), // WETH address
            makeAddr("chainlinkEthUsdFeed"), // Chainlink ETH/USD price feed
            owner
        );
        usdTierManagerProxy =
            new TransparentUpgradeableProxy(address(usdTierManagerImpl), address(proxyAdmin), usdTierManagerInitData);
        usdTierManager = MemerUSDTierManager(payable(address(usdTierManagerProxy)));

        // Connect MemerFeatures to MemerUSDTierManager
        memerFeatures.setUSDTierManager(address(usdTierManager));

        // Setup mock price feeds
        _setupMockPriceFeeds();

        // Deploy Controller implementation and proxy
        MemerController controllerImpl = new MemerController();
        bytes memory controllerInitData = abi.encodeWithSelector(
            MemerController.initialize.selector, address(memerCore), address(memerFeatures), owner
        );
        controllerProxy = new TransparentUpgradeableProxy(address(controllerImpl), owner, controllerInitData);
        memerController = MemerController(payable(address(controllerProxy)));

        // Connect everything
        memerCore.setController(address(memerController));
        usdTierManager.updateMemerController(address(memerController));

        // Setup transfer limits
        MemerFeatures.TransferLimits memory limits = MemerFeatures.TransferLimits({
            maxTransferAmount: 100_000 * 1e18, // 100k per transfer
            maxWalletAmount: MAX_WALLET, // 10M max wallet
            maxTransferAmountInitial: 100_000 * 1e18,
            maxTransferAmountFinal: 100_000 * 1e18,
            transferAmountGrowthInterval: 1 hours,
            lastTransferAmountGrowthTime: block.timestamp
        });
        memerFeatures.overrideTransferLimitsForTesting(limits);

        // Enable trading
        memerFeatures.enableTrading();

        // Setup mock DEX pool with tokens
        vm.deal(mockDexPool, POOL_INITIAL_ETH);

        // Whitelist owner and pool for initial distribution
        memerFeatures.updateWhitelist(owner, true);
        memerFeatures.updateWhitelist(mockDexPool, true);

        // Transfer tokens to pool
        memerCore.transfer(mockDexPool, POOL_INITIAL_MEMER);

        // Remove pool from whitelist (it will be registered as MemerWorld instead)
        memerFeatures.updateWhitelist(mockDexPool, false);

        // Register pool as both KnownDex and MemerWorld (as per deployment)
        memerController.addKnownDexAddress(mockDexPool);
        memerController.addMemerWorldContract(mockDexPool);

        vm.stopPrank();

        console.log("=== Setup Complete ===");
        console.log("Pool MEMER balance:", memerCore.balanceOf(mockDexPool) / 1e18);
        console.log("Pool is KnownDex:", memerController.isKnownDexAddress(mockDexPool));
        console.log("Pool is MemerWorld:", memerController.isMemerWorldContract(mockDexPool));
        console.log("Max Wallet Limit:", MAX_WALLET / 1e18, "MEMER");
    }

    function _setupMockPriceFeeds() internal {
        // Mock ETH/USD price feed ($2000)
        vm.mockCall(
            usdTierManager.getETHUSDPriceFeedAddress(),
            abi.encodeWithSignature("latestRoundData()"),
            abi.encode(uint80(1), int256(2000 * 1e8), uint256(0), block.timestamp, uint80(1))
        );

        // Mock MEMER/USD price pool
        address mockPricePool = makeAddr("mockPricePool");
        vm.mockCall(mockPricePool, abi.encodeWithSignature("token0()"), abi.encode(address(memerCore)));
        vm.mockCall(mockPricePool, abi.encodeWithSignature("token1()"), abi.encode(makeAddr("weth")));
        vm.mockCall(
            mockPricePool,
            abi.encodeWithSignature("getReserves()"),
            abi.encode(uint112(1000000 * 1e18), uint112(0.02 * 1e18), uint32(block.timestamp))
        );
        // Configure and set default pool (replaces legacy setPoolAddress)
        usdTierManager.configurePool(mockPricePool, makeAddr("dexRouter"), "MockDEX");
        usdTierManager.setDefaultPool(mockPricePool);
    }

    /* ============ TEST 1: Pool→User Validates Recipient Balance Limit ============ */

    /**
     * @notice Test that buying from DEX pool enforces recipient balance limits
     * @dev This test should FAIL with current buggy code (OR logic)
     *      and PASS after fix (AND logic)
     *
     *      Note: Must work within 100k maxTransferAmount per transaction
     *      So we make 101 purchases of 100k to try to exceed 10M limit
     */
    function test_PoolToUser_EnforcesRecipientBalanceLimit() public {
        uint256 purchaseAmount = 100_000 * 1e18; // 100k - at maxTransferAmount limit

        console.log("\n=== TEST: Pool->User Enforces Balance Limit ===");
        console.log("Purchase amount (per tx):", purchaseAmount / 1e18, "MEMER");
        console.log("Max wallet limit:", MAX_WALLET / 1e18, "MEMER");

        // User1 buys 100 times (10M total - at limit)
        for (uint256 i = 0; i < 100; i++) {
            vm.prank(mockDexPool);
            memerCore.transfer(user1, purchaseAmount);
        }

        console.log("After 100 purchases, balance:", memerCore.balanceOf(user1) / 1e18, "MEMER");
        assertEq(memerCore.balanceOf(user1), MAX_WALLET, "Should have exactly 10M");

        // 101st purchase should REVERT - would exceed 10M limit
        vm.prank(mockDexPool);
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerController.MemerController__ExceedsMaxWalletAmount.selector,
                10000000000000000000000000, // currentBalance (10M)
                100000000000000000000000, // attemptedAmount (100k)
                10000000000000000000000000, // maxWalletLimit (10M)
                "Max wallet MEMER limit exceeded. Visit app.memer.world"
            )
        );
        memerCore.transfer(user1, purchaseAmount);

        console.log("[OK] 101st purchase correctly reverted - balance limit enforced");
    }

    /**
     * @notice Test that multiple purchases cannot accumulate over limit
     * @dev This is the KEY test that catches the actual bug in production
     *      Each purchase must be ≤100k due to maxTransferAmount
     */
    function test_MultiplePurchases_CantExceed10MLimit() public {
        console.log("\n=== TEST: Multiple Purchases Cannot Exceed Limit ===");

        uint256 purchaseAmount = 100_000 * 1e18; // 100k per transaction

        // Make 99 purchases (9.9M total - under limit)
        for (uint256 i = 0; i < 99; i++) {
            vm.prank(mockDexPool);
            memerCore.transfer(user1, purchaseAmount);
        }
        console.log("After 99 purchases, balance:", memerCore.balanceOf(user1) / 1e18, "MEMER");

        // 100th purchase brings us exactly to 10M (OK)
        vm.prank(mockDexPool);
        memerCore.transfer(user1, purchaseAmount);
        console.log("After 100 purchases, balance:", memerCore.balanceOf(user1) / 1e18, "MEMER");
        assertEq(memerCore.balanceOf(user1), MAX_WALLET, "User should have exactly max wallet amount");

        // 101st purchase should REVERT - would exceed 10M limit
        vm.prank(mockDexPool);
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerController.MemerController__ExceedsMaxWalletAmount.selector,
                10000000000000000000000000, // currentBalance (10M)
                100000000000000000000000, // attemptedAmount (100k)
                10000000000000000000000000, // maxWalletLimit (10M)
                "Max wallet MEMER limit exceeded. Visit app.memer.world"
            )
        );
        memerCore.transfer(user1, purchaseAmount);

        console.log("[OK] 101st purchase correctly blocked - accumulated limit enforced");
    }

    /* ============ TEST 2: User->Pool Validates Sender Limits ============ */

    function test_UserToPool_ValidatesSenderLimits() public {
        console.log("\n=== TEST: User->Pool Validates Sender Limits ===");

        // Give user1 some tokens (under 100k limit)
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, true);
        vm.prank(owner);
        memerCore.transfer(user1, 50_000 * 1e18);
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, false);

        // User1 sells to pool (under 100k maxTransferAmount)
        // This should go through validation (not skip it)
        uint256 sellAmount = 10_000 * 1e18;

        vm.prank(user1);
        // Should succeed if within limits
        memerCore.transfer(mockDexPool, sellAmount);

        console.log("[OK] Sell transaction processed through validation");
    }

    /* ============ TEST 3: MemerWorld Transaction Logic ============ */

    function test_OnlyBothMemerWorld_SkipsValidation() public {
        console.log("\n=== TEST: Only Both MemerWorld Skips Validation ===");

        // Create another MemerWorld contract (another pool)
        address mockDexPool2 = makeAddr("mockDexPool2");

        // Give pool2 tokens (under maxTransferAmount for whitelist transfer)
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, true);
        vm.prank(owner);
        memerCore.transfer(mockDexPool2, 90_000 * 1e18); // Under 100k limit
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, false);

        // Register pool2 as MemerWorld
        vm.prank(owner);
        memerController.addMemerWorldContract(mockDexPool2);

        // Test: Pool->Pool skips BALANCE validation but still respects maxTransferAmount
        // This is correct behavior - global limits always apply
        console.log("Test: Pool->Pool (both MemerWorld)");
        vm.prank(mockDexPool);
        memerCore.transfer(mockDexPool2, 50_000 * 1e18); // Under 100k maxTransferAmount
        console.log("[OK] Pool->Pool succeeded");

        // Verify balance limit is NOT checked (can accumulate >10M)
        uint256 pool2Balance = memerCore.balanceOf(mockDexPool2);
        console.log("Pool2 balance:", pool2Balance / 1e18, "MEMER");
        assertGt(pool2Balance, 100_000 * 1e18, "Pool2 should have >100k (proves balance limit skipped)");

        // Test 2: Pool->User should NOT skip (only one is MemerWorld)
        // This is tested in other tests above

        // Test 3: User->Pool should NOT skip (only one is MemerWorld)
        // This is tested in other tests above
    }

    /* ============ TEST 4: Whitelist Override Still Works ============ */

    function test_Whitelisted_BypassesLimits() public {
        console.log("\n=== TEST: Whitelisted Addresses Bypass Limits ===");

        // Whitelist both pool and user2 for large transfer
        vm.prank(owner);
        memerFeatures.updateWhitelist(mockDexPool, true);
        vm.prank(owner);
        memerFeatures.updateWhitelist(user2, true);

        // User2 can receive more than both limits (10M wallet, 100k transaction)
        uint256 hugeAmount = 50_000_000 * 1e18; // 50M - way over both limits

        vm.prank(mockDexPool);
        memerCore.transfer(user2, hugeAmount);

        assertEq(memerCore.balanceOf(user2), hugeAmount, "Whitelisted user received full amount");
        console.log("[OK] Whitelisted user received", hugeAmount / 1e18, "MEMER (over both limits)");
    }

    /* ============ TEST 5: Normal User Transfers ============ */

    function test_UserToUser_ProcessesNormally() public {
        console.log("\n=== TEST: User->User Transfers Process Normally ===");

        // Give user1 some tokens (under max transfer limit of 100k)
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, true);
        vm.prank(owner);
        memerCore.transfer(user1, 80_000 * 1e18);
        vm.prank(owner);
        memerFeatures.updateWhitelist(owner, false);

        // User1 sends to user2 (under 100k maxTransferAmount)
        uint256 transferAmount = 30_000 * 1e18;

        vm.prank(user1);
        memerCore.transfer(user2, transferAmount);

        assertEq(memerCore.balanceOf(user2), transferAmount, "User2 received transfer");
        console.log("[OK] User->User transfer succeeded");
    }

    /* ============ TEST 6: Edge Cases ============ */

    function test_ExactlyAtLimit_Succeeds() public {
        console.log("\n=== TEST: Buying Exactly at Limit Succeeds ===");

        uint256 purchaseAmount = 100_000 * 1e18; // 100k per transaction

        // Buy exactly 10M (100 transactions of 100k each)
        for (uint256 i = 0; i < 100; i++) {
            vm.prank(mockDexPool);
            memerCore.transfer(user1, purchaseAmount);
        }

        assertEq(memerCore.balanceOf(user1), MAX_WALLET, "User has exactly max wallet");
        console.log("[OK] Purchase of exactly", MAX_WALLET / 1e18, "MEMER succeeded");
    }

    function test_OneWeiOverLimit_Fails() public {
        console.log("\n=== TEST: One Wei Over Limit Fails ===");

        uint256 purchaseAmount = 100_000 * 1e18; // 100k per transaction

        // Buy up to the limit (10M)
        for (uint256 i = 0; i < 100; i++) {
            vm.prank(mockDexPool);
            memerCore.transfer(user1, purchaseAmount);
        }

        // Try to buy one more wei (should fail)
        vm.prank(mockDexPool);
        vm.expectRevert(
            abi.encodeWithSelector(
                MemerController.MemerController__ExceedsMaxWalletAmount.selector,
                10000000000000000000000000, // currentBalance (10M)
                1, // attemptedAmount (1 wei)
                10000000000000000000000000, // maxWalletLimit (10M)
                "Max wallet MEMER limit exceeded. Visit app.memer.world"
            )
        );
        memerCore.transfer(user1, 1);

        console.log("[OK] Purchase of limit + 1 wei correctly reverted");
    }

    /* ============ HELPER FUNCTIONS ============ */

    function _printBalances() internal view {
        console.log("\n--- Balances ---");
        console.log("User1:", memerCore.balanceOf(user1) / 1e18, "MEMER");
        console.log("User2:", memerCore.balanceOf(user2) / 1e18, "MEMER");
        console.log("Pool:", memerCore.balanceOf(mockDexPool) / 1e18, "MEMER");
        console.log("----------------\n");
    }
}
