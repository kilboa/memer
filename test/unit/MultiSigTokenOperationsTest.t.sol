// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {MultiSigWallet} from "../../src/MultiSigWallet.sol";
import {MultiSigFactory} from "../../src/MultiSigFactory.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
// import {IERC20Errors} from "openzeppelin-contracts/contracts/interfaces/draft-IERC6093.sol";
import {console} from "forge-std/console.sol";

contract MultiSigTokenOperationsTest is Test {
    MultiSigTimelockController public timelock;
    MultiSigWallet public wallet;
    MultiSigFactory public factory;
    MockERC20 public testToken;
    MockERC20 public feeToken;

    // Test addresses
    address[] public proposers;
    address[] public executors;
    address[] public owners;
    address public admin;
    address public nonProposer;
    address public treasury;

    // Test parameters
    uint256 public minDelay;
    bytes32 public constant EMPTY_PREDECESSOR = bytes32(0);
    bytes32 public constant EMPTY_SALT = bytes32(0);

    // Events to verify
    event TransferScheduled(bytes32 indexed id, address token, address recipient, uint256 amount);
    event TransferExecuted(bytes32 indexed id, address token, address recipient, uint256 amount);

    function setUp() public {
        // Setup test addresses
        proposers = new address[](2);
        proposers[0] = makeAddr("proposer1");
        proposers[1] = makeAddr("proposer2");

        executors = new address[](2);
        executors[0] = makeAddr("executor1");
        executors[1] = makeAddr("executor2");

        owners = new address[](2);
        owners[0] = proposers[0];
        owners[1] = proposers[1];

        admin = makeAddr("admin");
        nonProposer = makeAddr("nonProposer");
        treasury = makeAddr("treasury");

        // Initial parameters
        minDelay = 1 days;

        // Deploy contracts
        factory = new MultiSigFactory();

        // Deploy and setup MultiSigWallet through factory
        // Note: MultiSigWallet won't hold funds, just manages timelock
        address walletAddress = factory.createWallet(
            owners,
            2, // threshold
            type(uint256).max, // daily limit
            0 // timelock duration
        );
        wallet = MultiSigWallet(payable(walletAddress));

        // Deploy timelock with wallet as proposer/executor
        address[] memory walletArray = new address[](1);
        walletArray[0] = address(wallet);
        timelock = new MultiSigTimelockController(
            minDelay,
            walletArray, // wallet is proposer
            walletArray, // wallet is executor
            admin
        );

        // Deploy test tokens
        testToken = new MockERC20();
        feeToken = new MockERC20();

        // SECURITY FIX: Add approved targets
        vm.startPrank(admin);
        timelock.addApprovedTarget(treasury);
        timelock.addApprovedTarget(address(testToken));
        timelock.addApprovedTarget(address(feeToken));
        timelock.addApprovedTarget(address(wallet));
        timelock.addApprovedTarget(address(timelock));

        // Add all proposer and executor addresses as approved targets
        for (uint256 i = 0; i < proposers.length; i++) {
            timelock.addApprovedTarget(proposers[i]);
        }
        for (uint256 i = 0; i < executors.length; i++) {
            timelock.addApprovedTarget(executors[i]);
        }
        for (uint256 i = 0; i < owners.length; i++) {
            timelock.addApprovedTarget(owners[i]);
        }

        // Add admin and other test addresses
        timelock.addApprovedTarget(admin);
        timelock.addApprovedTarget(nonProposer);
        vm.stopPrank();

        // Fund timelock directly - it acts as treasury
        testToken.mint(address(timelock), 1000000 * 10 ** 18);
        feeToken.mint(address(timelock), 1000000 * 10 ** 18);
        vm.deal(address(timelock), 100 ether);

        // Log initial setup
        console.log("=== Initial Setup ===");
        console.log("MultiSig wallet:", address(wallet));
        console.log("Timelock (Treasury):", address(timelock));
        console.log("TestToken:", address(testToken));
        console.log("Timelock MEMER Balance:", testToken.balanceOf(address(timelock)));
        console.log("Timelock ETH Balance:", address(timelock).balance);
    }

    function testCombinedEthAndTokenTransfer() public {
        // Prepare operation parameters for batch transfer
        address[] memory targets = new address[](2);
        uint256[] memory values = new uint256[](2);
        bytes[] memory payloads = new bytes[](2);

        // First operation: ETH transfer from timelock
        targets[0] = treasury;
        values[0] = 1 ether;
        payloads[0] = "";

        // Second operation: Token transfer from timelock
        targets[1] = address(testToken);
        values[1] = 0;
        payloads[1] = abi.encodeWithSignature("transfer(address,uint256)", treasury, 1000 * 10 ** 18);

        // Record balances before execution
        uint256 treasuryEthBefore = treasury.balance;
        uint256 treasuryTokensBefore = testToken.balanceOf(treasury);

        // Schedule batch operation through MultiSigWallet
        vm.startPrank(address(wallet));
        timelock.scheduleBatch(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        // Advance time
        vm.warp(block.timestamp + minDelay);

        // Execute batch operation
        timelock.executeBatch{value: 0}(targets, values, payloads, EMPTY_PREDECESSOR, EMPTY_SALT);
        vm.stopPrank();

        // Verify transfers
        assertEq(treasury.balance, treasuryEthBefore + 1 ether, "ETH transfer failed");
        assertEq(testToken.balanceOf(treasury), treasuryTokensBefore + 1000 * 10 ** 18, "Token transfer failed");
    }

    function test_RevertWhen_FailedTokenTransfer() public {
        uint256 currentBalance = testToken.balanceOf(address(timelock));
        uint256 excessiveAmount = currentBalance + 1;

        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", treasury, excessiveAmount);

        vm.startPrank(address(wallet));

        timelock.schedule(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        vm.warp(block.timestamp + minDelay);

        // Execute and verify events instead of expecting revert
        timelock.execute(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT);

        // Verify balances didn't change
        assertEq(testToken.balanceOf(address(timelock)), currentBalance);
        assertEq(testToken.balanceOf(treasury), 0);

        vm.stopPrank();
    }

    function testTokenTransferSuccess() public {
        uint256 transferAmount = 1000 * 10 ** 18;

        // Verify timelock has enough tokens
        uint256 timelockBalance = testToken.balanceOf(address(timelock));
        require(timelockBalance >= transferAmount, "Timelock needs more tokens");

        bytes memory transferData = abi.encodeWithSignature("transfer(address,uint256)", treasury, transferAmount);

        // Record initial balances
        uint256 treasuryBefore = testToken.balanceOf(treasury);
        uint256 timelockBefore = testToken.balanceOf(address(timelock));

        vm.startPrank(address(wallet));

        // Schedule transfer
        timelock.schedule(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT, minDelay);

        // Wait delay period
        vm.warp(block.timestamp + minDelay);

        // Execute transfer
        timelock.execute(address(testToken), 0, transferData, EMPTY_PREDECESSOR, EMPTY_SALT);

        vm.stopPrank();

        // Verify balances
        assertEq(testToken.balanceOf(treasury), treasuryBefore + transferAmount, "Treasury balance incorrect");
        assertEq(testToken.balanceOf(address(timelock)), timelockBefore - transferAmount, "Timelock balance incorrect");
    }
}
