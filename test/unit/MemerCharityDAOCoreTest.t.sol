// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MemerCharityDAOCore} from "../../src/MemerCharityDAOCore.sol";
import {IMemerCharityDAO} from "../../src/interfaces/IMemerCharityDAO.sol";
// import {IMemerCharityDAOCore} from "../../src/interfaces/IMemerCharityDAOCore.sol";
import {MemerCore} from "../../src/MemerCore.sol";
import {MemerController} from "../../src/MemerController.sol";
import {MemerFeatures} from "../../src/MemerFeatures.sol";
import {GitcoinPassportVerifier} from "../../src/GitcoinPassportVerifier.sol";
import {CharityRegistry} from "../../src/CharityRegistry.sol";
import {MultiSigTimelockController} from "../../src/MultiSigTimelockController.sol";
import {VotingPowerLibrary} from "../../src/libraries/VotingPowerLibrary.sol";
// import {console} from "forge-std/console.sol";
import {ERC20VotesUpgradeable} from "@ozupgradeable/contracts/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title MemerCharityDAOCoreTest
 * @notice Comprehensive unit tests for MemerCharityDAOCore covering all functions and edge cases
 */
contract MemerCharityDAOCoreTest is Test {
    // Contract Instances
    MemerCharityDAOCore public charityDAOCore;
    ERC1967Proxy public coreProxy;

    // Supporting contracts
    MemerCore public memerToken;
    MemerController public memerController;
    MemerFeatures public memerFeatures;
    ERC1967Proxy public controllerProxy;
    ERC1967Proxy public featuresProxy;
    GitcoinPassportVerifier public gitcoinPassport;
    CharityRegistry public charityRegistry;
    MultiSigTimelockController public timelockController;

    // Test addresses
    address public owner;
    address public user1;
    address public user2;
    address public user3;
    address public charity1;
    address public charity2;
    address public governance;
    address public extended;
    address public passportResolver;
    address public emergencyUser;
    address public maliciousUser;

    // Constants for testing
    uint256 public constant MINIMUM_TOKENS_TO_VOTE = 1000 * 1e18;
    uint256 public constant MAXIMUM_VOTE_POWER = 100000 * 1e18;
    uint256 public constant LOCKUP_PERIOD = 7 days;
    uint256 public constant TIMELOCK_MIN_DELAY = 1 days;
    uint256 public constant MINIMUM_PASSPORT_SCORE = 15;

    // Events to test
    event TokensLocked(address indexed user, uint256 amount, uint256 lockupEnd);
    event TokensUnlocked(address indexed user, uint256 amount);
    event DonationMade(address indexed charity, uint256 amount, uint256 indexed proposalId);
    event VotingConfigUpdated(
        uint256 balanceWeight,
        uint256 humanWeight,
        uint256 maxHoldingBonus,
        uint256 projectLaunchTime,
        uint256 flashLoanGuardPeriod
    );
    event TimelockControllerUpdated(address indexed oldTimelock, address indexed newTimelock);
    event CharityRegistryUpdated(address indexed oldRegistry, address indexed newRegistry);
    event GovernanceContractUpdated(address indexed oldGovernance, address indexed newGovernance);
    event ExtendedContractUpdated(address indexed oldExtended, address indexed newExtended);

    function setUp() public {
        // Create test addresses
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        user3 = makeAddr("user3");
        charity1 = makeAddr("charity1");
        charity2 = makeAddr("charity2");
        governance = makeAddr("governance");
        extended = makeAddr("extended");
        passportResolver = makeAddr("passportResolver");
        emergencyUser = makeAddr("emergencyUser");
        maliciousUser = makeAddr("maliciousUser");

        vm.startPrank(owner);

        // Deploy MemerCore token
        memerToken = new MemerCore(owner);

        // Deploy MemerFeatures
        MemerFeatures featuresLogic = new MemerFeatures();
        featuresProxy = new ERC1967Proxy(
            address(featuresLogic),
            abi.encodeWithSelector(MemerFeatures.initialize.selector, address(memerToken), owner)
        );
        memerFeatures = MemerFeatures(payable(address(featuresProxy)));

        // Deploy MemerController
        MemerController controllerLogic = new MemerController();
        controllerProxy = new ERC1967Proxy(
            address(controllerLogic),
            abi.encodeWithSelector(
                MemerController.initialize.selector, address(memerToken), address(memerFeatures), owner
            )
        );
        memerController = MemerController(payable(address(controllerProxy)));

        // Set controller in MemerCore
        memerToken.setController(address(memerController));

        // Enable trading in MemerFeatures
        memerFeatures.enableTrading();

        // Deploy CharityRegistry
        charityRegistry = new CharityRegistry(owner, owner, owner, owner);

        // Deploy GitcoinPassportVerifier
        gitcoinPassport = new GitcoinPassportVerifier(passportResolver, MINIMUM_PASSPORT_SCORE, owner);

        // Setup timelock controller
        address[] memory proposers = new address[](1);
        address[] memory executors = new address[](1);
        proposers[0] = owner;
        executors[0] = owner;
        timelockController = new MultiSigTimelockController(TIMELOCK_MIN_DELAY, proposers, executors, owner);

        // Deploy MemerCharityDAOCore
        MemerCharityDAOCore coreLogic = new MemerCharityDAOCore();
        coreProxy = new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE, // minimumBalance
                owner, // initialOwner
                address(gitcoinPassport),
                address(timelockController),
                address(charityRegistry)
            )
        );
        charityDAOCore = MemerCharityDAOCore(address(coreProxy));

        // Grant necessary roles
        charityRegistry.grantRole(charityRegistry.CHARITY_APPROVER_ROLE(), address(charityDAOCore));
        charityRegistry.grantRole(charityRegistry.DONATION_RECORDER_ROLE(), address(charityDAOCore));
        gitcoinPassport.grantRole(gitcoinPassport.VERIFIER_ROLE(), address(charityDAOCore));

        // Transfer tokens to test users
        assertTrue(memerToken.transfer(user1, 100_000 * 1e18), "Transfer to user1 failed");
        assertTrue(memerToken.transfer(user2, 100_000 * 1e18), "Transfer to user2 failed");
        assertTrue(memerToken.transfer(user3, 50_000 * 1e18), "Transfer to user3 failed");

        vm.stopPrank();
    }

    /* === Initialization Tests === */

    function test_InitialSetup() public view {
        assertEq(charityDAOCore.getMinimumBalance(), MINIMUM_TOKENS_TO_VOTE, "Minimum balance mismatch");
        assertEq(charityDAOCore.owner(), owner, "Owner mismatch");
        assertEq(charityDAOCore.getTimelockController(), address(timelockController), "Timelock mismatch");
        assertEq(charityDAOCore.getCharityRegistry(), address(charityRegistry), "Registry mismatch");
        assertEq(charityDAOCore.getHumanVerifier(), address(gitcoinPassport), "Human verifier mismatch");

        // Check voting config
        VotingPowerLibrary.VotingConfig memory config = charityDAOCore.getVotingConfig();
        assertEq(config.minimumBalance, MINIMUM_TOKENS_TO_VOTE, "Voting config minimum balance mismatch");
        assertTrue(config.humanWeight > 0, "Human weight should be greater than zero");
        assertTrue(config.balanceWeight > 0, "Balance weight should be greater than zero");
    }

    function test_RevertWhen_InitializeWithZeroAddresses() public {
        MemerCharityDAOCore coreLogic = new MemerCharityDAOCore();

        // Test zero token address
        vm.expectRevert();
        new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(0)),
                MINIMUM_TOKENS_TO_VOTE,
                owner,
                address(gitcoinPassport),
                address(timelockController),
                address(charityRegistry)
            )
        );

        // Test zero human verifier address
        vm.expectRevert();
        new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE,
                owner,
                address(0),
                address(timelockController),
                address(charityRegistry)
            )
        );

        // Test zero timelock address
        vm.expectRevert();
        new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE,
                owner,
                address(gitcoinPassport),
                address(0),
                address(charityRegistry)
            )
        );

        // Test zero registry address
        vm.expectRevert();
        new ERC1967Proxy(
            address(coreLogic),
            abi.encodeWithSelector(
                MemerCharityDAOCore.initialize.selector,
                ERC20VotesUpgradeable(address(memerToken)),
                MINIMUM_TOKENS_TO_VOTE,
                owner,
                address(gitcoinPassport),
                address(timelockController),
                address(0)
            )
        );
    }

    /* === Token Locking Tests === */

    function test_RegisterWalletHolding() public {
        uint256 firstAcquisitionTime = block.timestamp;
        uint256 totalAcquired = 10_000 * 1e18;
        uint256 totalSold = 0;

        vm.prank(user1);
        charityDAOCore.registerWalletHolding(firstAcquisitionTime, totalAcquired, totalSold);

        // Verify wallet holding details
        VotingPowerLibrary.WalletHolding memory holding = charityDAOCore.getWalletHolding(user1);
        assertEq(holding.firstAcquisitionTime, firstAcquisitionTime, "First acquisition time mismatch");
        assertEq(holding.totalAcquired, totalAcquired, "Total acquired mismatch");
        assertEq(holding.totalSold, totalSold, "Total sold mismatch");
    }

    /* === Human Verification Tests === */

    function test_VerifyHuman() public {
        bytes memory verificationData = abi.encode("test_verification");

        // Mock the verification call
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.verifyHuman.selector, user1, verificationData),
            abi.encode(true)
        );

        vm.prank(owner);
        charityDAOCore.verifyHuman(user1, verificationData);
    }

    function test_RevertWhen_VerifyHumanUnauthorized() public {
        bytes memory verificationData = abi.encode("test_verification");

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.verifyHuman(user1, verificationData);
    }

    function test_RevertWhen_VerifyHumanWhenPaused() public {
        bytes memory verificationData = abi.encode("test_verification");

        vm.prank(owner);
        charityDAOCore.pause();

        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.verifyHuman(user1, verificationData);
    }

    /* === Voting Power Tests === */

    function test_GetVotingPower() public {
        // Mock human verification
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(true)
        );

        // Register wallet holding for user1
        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            10_000 * 1e18, // totalAcquired
            0 // totalSold
        );

        // Wait for flash loan guard period
        vm.warp(block.timestamp + 1 days + 1);

        uint256 votingPower = charityDAOCore.getVotingPower(user1);
        assertTrue(votingPower > 0, "Voting power should be greater than zero");
    }

    function test_GetVotingPower_NonVerifiedHuman() public {
        // Mock human verification as false
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(false)
        );

        // Register wallet holding for user1
        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            10_000 * 1e18, // totalAcquired
            0 // totalSold
        );

        uint256 votingPower = charityDAOCore.getVotingPower(user1);
        assertEq(votingPower, 0, "Non-verified humans should have zero voting power");
    }

    /* === Charity Management Tests === */

    function test_ApproveCharity() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        vm.prank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        assertTrue(charityDAOCore.isCharityApproved(charity1), "Charity should be approved");
        assertTrue(charityDAOCore.isIpfsHashUsed(verificationHash), "IPFS hash should be marked as used");
    }

    function test_RevertWhen_ApproveCharityZeroAddress() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("invalid_verification"));

        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.approveCharity(address(0), verificationHash);
    }

    function test_RevertWhen_ApproveCharityDuplicateHash() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("duplicate_verification"));

        vm.startPrank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        vm.expectRevert();
        charityDAOCore.approveCharity(charity2, verificationHash);
        vm.stopPrank();
    }

    function test_RevertWhen_ApproveCharityUnauthorized() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.approveCharity(charity1, verificationHash);
    }

    function test_RevertWhen_ApproveCharityWhenPaused() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        vm.prank(owner);
        charityDAOCore.pause();

        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.approveCharity(charity1, verificationHash);
    }

    function test_MarkIpfsHashAsUsed() public {
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_hash"));

        // Set governance contract
        vm.prank(owner);
        charityDAOCore.updateGovernanceContract(governance);

        vm.prank(governance);
        charityDAOCore.markIpfsHashAsUsed(ipfsHash);

        assertTrue(charityDAOCore.isIpfsHashUsed(ipfsHash), "IPFS hash should be marked as used");
    }

    function test_RevertWhen_MarkIpfsHashAsUsedUnauthorized() public {
        bytes32 ipfsHash = keccak256(abi.encodePacked("test_hash"));

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.markIpfsHashAsUsed(ipfsHash);
    }

    function test_ExecuteCharityDonation() public {
        uint256 donationAmount = 5_000 * 1e18;
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        // Approve charity first
        vm.prank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        // Set governance contract and fund it
        vm.prank(owner);
        charityDAOCore.updateGovernanceContract(governance);

        vm.prank(owner);
        assertTrue(memerToken.transfer(address(charityDAOCore), donationAmount), "Transfer to DAO failed");

        vm.expectEmit(true, true, true, true);
        emit DonationMade(charity1, donationAmount, 0);

        vm.prank(governance);
        charityDAOCore.executeCharityDonation(charity1, donationAmount);

        assertEq(memerToken.balanceOf(charity1), donationAmount, "Donation not transferred");
    }

    function test_RevertWhen_ExecuteCharityDonationUnapprovedCharity() public {
        uint256 donationAmount = 5_000 * 1e18;

        // Set governance contract
        vm.prank(owner);
        charityDAOCore.updateGovernanceContract(governance);

        vm.prank(governance);
        vm.expectRevert();
        charityDAOCore.executeCharityDonation(charity1, donationAmount);
    }

    function test_RevertWhen_ExecuteCharityDonationUnauthorized() public {
        uint256 donationAmount = 5_000 * 1e18;

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.executeCharityDonation(charity1, donationAmount);
    }

    function test_RevertWhen_ExecuteCharityDonationWhenPaused() public {
        uint256 donationAmount = 5_000 * 1e18;
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        // Setup
        vm.startPrank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);
        charityDAOCore.updateGovernanceContract(governance);
        charityDAOCore.pause();
        vm.stopPrank();

        vm.prank(governance);
        vm.expectRevert();
        charityDAOCore.executeCharityDonation(charity1, donationAmount);
    }

    /* === Admin Function Tests === */

    function test_UpdateVotingConfig() public {
        uint256 newBalanceWeight = 60000;
        uint256 newHumanWeight = 600;
        uint256 newMaxHoldingBonus = 25;
        // Use current timestamp to avoid validation issues
        uint256 newProjectLaunchTime = block.timestamp;
        uint256 newFlashLoanGuardPeriod = 2 days;

        vm.expectEmit(true, true, true, true);
        emit VotingConfigUpdated(
            newBalanceWeight, newHumanWeight, newMaxHoldingBonus, newProjectLaunchTime, newFlashLoanGuardPeriod
        );

        vm.prank(owner);
        charityDAOCore.updateVotingConfig(
            newBalanceWeight, newHumanWeight, newMaxHoldingBonus, newProjectLaunchTime, newFlashLoanGuardPeriod
        );

        VotingPowerLibrary.VotingConfig memory config = charityDAOCore.getVotingConfig();
        assertEq(config.balanceWeight, newBalanceWeight, "Balance weight not updated");
        assertEq(config.humanWeight, newHumanWeight, "Human weight not updated");
        assertEq(config.maxHoldingBonus, newMaxHoldingBonus, "Max holding bonus not updated");
        assertEq(config.projectLaunchTime, newProjectLaunchTime, "Project launch time not updated");
        assertEq(config.flashLoanGuardPeriod, newFlashLoanGuardPeriod, "Flash loan guard period not updated");
    }

    function test_RevertWhen_UpdateVotingConfigInvalidMaxHoldingBonus() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateVotingConfig(50000, 500, 101, block.timestamp, 1 days); // maxHoldingBonus > 100
    }

    function test_RevertWhen_UpdateVotingConfigZeroHumanWeight() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateVotingConfig(50000, 0, 20, block.timestamp, 1 days); // humanWeight = 0
    }

    function test_RevertWhen_UpdateVotingConfigZeroFlashLoanGuard() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateVotingConfig(50000, 500, 20, block.timestamp, 0); // flashLoanGuardPeriod = 0
    }

    function test_RevertWhen_UpdateVotingConfigFutureProjectLaunch() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateVotingConfig(50000, 500, 20, block.timestamp + 1 days, 1 days); // future launch time
    }

    function test_RevertWhen_UpdateVotingConfigUnauthorized() public {
        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.updateVotingConfig(50000, 500, 20, block.timestamp, 1 days);
    }

    function test_UpdateGovernanceContract() public {
        address newGovernance = makeAddr("newGovernance");

        vm.expectEmit(true, true, true, true);
        emit GovernanceContractUpdated(address(0), newGovernance);

        vm.prank(owner);
        charityDAOCore.updateGovernanceContract(newGovernance);

        assertEq(charityDAOCore.governanceContract(), newGovernance, "Governance contract not updated");
    }

    function test_RevertWhen_UpdateGovernanceContractZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateGovernanceContract(address(0));
    }

    function test_RevertWhen_UpdateGovernanceContractUnauthorized() public {
        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.updateGovernanceContract(governance);
    }

    function test_UpdateExtendedContract() public {
        address newExtended = makeAddr("newExtended");

        vm.expectEmit(true, true, true, true);
        emit ExtendedContractUpdated(address(0), newExtended);

        vm.prank(owner);
        charityDAOCore.updateExtendedContract(newExtended);

        assertEq(charityDAOCore.extendedContract(), newExtended, "Extended contract not updated");
    }

    function test_RevertWhen_UpdateExtendedContractZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateExtendedContract(address(0));
    }

    function test_RevertWhen_UpdateExtendedContractUnauthorized() public {
        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.updateExtendedContract(extended);
    }

    function test_UpdateTimelockController() public {
        address newTimelock = makeAddr("newTimelock");

        vm.expectEmit(true, true, true, true);
        emit TimelockControllerUpdated(address(timelockController), newTimelock);

        vm.prank(owner);
        charityDAOCore.updateTimelockController(newTimelock);

        assertEq(charityDAOCore.getTimelockController(), newTimelock, "Timelock controller not updated");
    }

    function test_RevertWhen_UpdateTimelockControllerZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateTimelockController(address(0));
    }

    function test_RevertWhen_UpdateTimelockControllerUnauthorized() public {
        address newTimelock = makeAddr("newTimelock");

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.updateTimelockController(newTimelock);
    }

    function test_UpdateCharityRegistry() public {
        address newRegistry = makeAddr("newRegistry");

        vm.expectEmit(true, true, true, true);
        emit CharityRegistryUpdated(address(charityRegistry), newRegistry);

        vm.prank(owner);
        charityDAOCore.updateCharityRegistry(newRegistry);

        assertEq(charityDAOCore.getCharityRegistry(), newRegistry, "Charity registry not updated");
    }

    function test_RevertWhen_UpdateCharityRegistryZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert();
        charityDAOCore.updateCharityRegistry(address(0));
    }

    function test_RevertWhen_UpdateCharityRegistryUnauthorized() public {
        address newRegistry = makeAddr("newRegistry");

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.updateCharityRegistry(newRegistry);
    }

    /* === Pause/Unpause Tests === */

    function test_PauseAndUnpause() public {
        // Test pause
        vm.prank(owner);
        charityDAOCore.pause();
        assertTrue(charityDAOCore.paused(), "Contract should be paused");

        // Test unpause
        vm.prank(owner);
        charityDAOCore.unpause();
        assertFalse(charityDAOCore.paused(), "Contract should be unpaused");
    }

    function test_RevertWhen_PauseUnauthorized() public {
        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.pause();
    }

    function test_RevertWhen_UnpauseUnauthorized() public {
        vm.prank(owner);
        charityDAOCore.pause();

        vm.prank(user1);
        vm.expectRevert();
        charityDAOCore.unpause();
    }

    /* === Edge Cases and Integration Tests === */

    function test_VotingPowerWithMaximumTokens() public {
        uint256 maxAmount = MAXIMUM_VOTE_POWER;

        // Mock human verification
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(true)
        );

        // Give user maximum tokens
        vm.prank(owner);
        assertTrue(memerToken.transfer(user1, maxAmount), "Transfer of max amount failed");

        // Register wallet holding for user1
        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            maxAmount, // totalAcquired
            0 // totalSold
        );

        // Wait for flash loan guard period
        vm.warp(block.timestamp + 1 days + 1);

        uint256 votingPower = charityDAOCore.getVotingPower(user1);
        assertTrue(votingPower > 0, "Should have voting power with maximum tokens");
    }

    function test_MultipleUsersRegisteringWallets() public {
        uint256 holdingAmount = 10_000 * 1e18;

        // Mock human verification for all users
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(true)
        );
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user2),
            abi.encode(true)
        );

        // User 1 registers wallet holding
        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            holdingAmount, // totalAcquired
            0 // totalSold
        );

        // User 2 registers wallet holding
        vm.prank(user2);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            holdingAmount, // totalAcquired
            0 // totalSold
        );

        // Verify both have wallet holdings
        VotingPowerLibrary.WalletHolding memory holding1 = charityDAOCore.getWalletHolding(user1);
        VotingPowerLibrary.WalletHolding memory holding2 = charityDAOCore.getWalletHolding(user2);

        assertEq(holding1.totalAcquired, holdingAmount, "User 1 total acquired mismatch");
        assertEq(holding2.totalAcquired, holdingAmount, "User 2 total acquired mismatch");
    }

    function test_CharityApprovalAndDonationFlow() public {
        uint256 donationAmount = 5_000 * 1e18;
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        vm.startPrank(owner);
        // Approve charity
        charityDAOCore.approveCharity(charity1, verificationHash);

        // Set governance contract
        charityDAOCore.updateGovernanceContract(governance);

        // Fund the DAO
        assertTrue(
            memerToken.transfer(address(charityDAOCore), donationAmount), "Transfer to DAO for charity flow failed"
        );
        vm.stopPrank();

        // Execute donation through governance
        vm.prank(governance);
        charityDAOCore.executeCharityDonation(charity1, donationAmount);

        assertEq(memerToken.balanceOf(charity1), donationAmount, "Donation not transferred to charity");
    }

    function test_GetCharityVerification() public {
        bytes32 verificationHash = keccak256(abi.encodePacked("charity1_verification"));

        vm.prank(owner);
        charityDAOCore.approveCharity(charity1, verificationHash);

        IMemerCharityDAO.CharityVerification memory verification = charityDAOCore.getCharityVerification(charity1);
        assertTrue(verification.isApproved, "Charity should be approved");
        assertEq(verification.verificationHash, verificationHash, "Verification hash mismatch");
        assertEq(verification.approvalTimestamp, block.timestamp, "Approval timestamp mismatch");
    }

    function test_GetCharityVerification_NotApproved() public view {
        IMemerCharityDAO.CharityVerification memory verification = charityDAOCore.getCharityVerification(charity1);
        assertFalse(verification.isApproved, "Charity should not be approved");
        assertEq(verification.verificationHash, bytes32(0), "Verification hash should be empty");
        assertEq(verification.approvalTimestamp, 0, "Approval timestamp should be zero");
    }

    /* === Fuzz Tests === */

    function testFuzz_RegisterWalletHolding(uint256 amount) public {
        // Bound the amount to reasonable values
        amount = bound(amount, MINIMUM_TOKENS_TO_VOTE, 50_000 * 1e18);

        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            amount, // totalAcquired
            0 // totalSold
        );

        VotingPowerLibrary.WalletHolding memory holding = charityDAOCore.getWalletHolding(user1);
        assertEq(holding.totalAcquired, amount, "Fuzz: Total acquired mismatch");
    }

    function testFuzz_VotingPowerCalculation(uint256 amount, uint256 timeOffset) public {
        // Bound inputs
        amount = bound(amount, MINIMUM_TOKENS_TO_VOTE, 50_000 * 1e18);
        timeOffset = bound(timeOffset, 1 days + 1, 365 days);

        // Mock human verification
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(true)
        );

        // Register wallet holding for user1
        vm.prank(user1);
        charityDAOCore.registerWalletHolding(
            block.timestamp, // firstAcquisitionTime
            amount, // totalAcquired
            0 // totalSold
        );

        // Wait for flash loan guard period plus additional time
        vm.warp(block.timestamp + timeOffset);

        uint256 votingPower = charityDAOCore.getVotingPower(user1);
        assertTrue(votingPower > 0, "Fuzz: Voting power should be greater than zero");
    }

    function test_CalculateProjectedVotingPower() public {
        uint256 projectedBalance = 5_000 * 1e18;
        uint256 projectedTime = block.timestamp + 14 days;

        // Mock human verification
        vm.mockCall(
            address(gitcoinPassport),
            abi.encodeWithSelector(GitcoinPassportVerifier.isHumanVerified.selector, user1),
            abi.encode(true)
        );

        uint256 projectedPower = charityDAOCore.calculateProjectedVotingPower(user1, projectedBalance, projectedTime);
        assertTrue(projectedPower > 0, "Projected voting power should be greater than zero");
    }
}
