// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";

/**
 * @title UpgradeConfig
 * @notice Centralized configuration for contract upgrades
 * @dev Provides contract registry, proxy types, and upgrade metadata
 */
contract UpgradeConfig is Script {
    /* Enums */
    enum ProxyType {
        UUPS,
        TransparentUpgradeable
    }

    /* Structs */
    struct ContractInfo {
        address proxyAddress;
        address implementationAddress;
        address owner;
        ProxyType proxyType;
        bool isUpgradeable;
        string abiName;
    }

    struct LibraryDependency {
        string name;
        address currentAddress;
        address newAddress;
        bool needsRedeploy;
    }

    /* State Variables */
    mapping(uint256 => mapping(string => ContractInfo)) private s_contractRegistry;
    mapping(uint256 => mapping(string => LibraryDependency[])) private s_libraryDependencies;

    /**
     * @notice Initialize contract registry for a specific chain
     * @param chainId Chain ID to initialize
     */
    function initializeRegistry(uint256 chainId) public {
        if (chainId == 31337) {
            _initializeAnvilRegistry();
        } else if (chainId == 84532) {
            _initializeSepoliaRegistry();
        } else if (chainId == 8453) {
            _initializeMainnetRegistry();
        } else {
            revert("Unsupported chain ID");
        }
    }

    /**
     * @notice Get contract information by name and chain ID
     * @param chainId Chain ID
     * @param contractName Contract name (e.g., "MemerUSDTierManager")
     * @return Contract information struct
     */
    function getContractInfo(uint256 chainId, string memory contractName) public view returns (ContractInfo memory) {
        ContractInfo memory info = s_contractRegistry[chainId][contractName];
        require(info.proxyAddress != address(0), "Contract not found in registry");
        return info;
    }

    /**
     * @notice Get library dependencies for a contract
     * @param chainId Chain ID
     * @param contractName Contract name
     * @return Array of library dependencies
     */
    function getLibraryDependencies(uint256 chainId, string memory contractName)
        public
        view
        returns (LibraryDependency[] memory)
    {
        return s_libraryDependencies[chainId][contractName];
    }

    /**
     * @notice Check if a contract is registered
     * @param chainId Chain ID
     * @param contractName Contract name
     * @return true if registered
     */
    function isContractRegistered(uint256 chainId, string memory contractName) public view returns (bool) {
        return s_contractRegistry[chainId][contractName].proxyAddress != address(0);
    }

    /* Private Registry Initialization Functions */

    /**
     * @notice Initialize Anvil (Chain ID 31337) contract registry
     * @dev Reads from deployments/deployment-details-31337.json
     */
    function _initializeAnvilRegistry() private {
        // MemerUSDTierManager (UUPS)
        s_contractRegistry[31337]["MemerUSDTierManager"] = ContractInfo({
            proxyAddress: 0x1b2520E65340034BB477fFb51882798E5506710b,
            implementationAddress: 0x3159408d0bf2d5213DC7d129F6218692130Da053,
            owner: 0x446EBAC226291D559c5640BC2e1E7cdD4Bc60ca0, // Timelock
            proxyType: ProxyType.UUPS,
            isUpgradeable: true,
            abiName: "MemerUSDTierManager"
        });

        // MemerController (TransparentUpgradeable)
        s_contractRegistry[31337]["MemerController"] = ContractInfo({
            proxyAddress: 0x9603DdFd24fd948e426e5EB79B75483F37767dA5,
            implementationAddress: 0x8a76f0548fc67E5C39709379D6ba606CB86ca5BE,
            owner: 0x446EBAC226291D559c5640BC2e1E7cdD4Bc60ca0, // Timelock
            proxyType: ProxyType.TransparentUpgradeable,
            isUpgradeable: true,
            abiName: "MemerController"
        });

        // MemerFeatures (TransparentUpgradeable)
        s_contractRegistry[31337]["MemerFeatures"] = ContractInfo({
            proxyAddress: 0x8beaed05bF69f001c1CA03146baA5D0745B0F292,
            implementationAddress: 0x1063cDd86CB54B437DD9802759e95e9F5FdE11BD,
            owner: 0x446EBAC226291D559c5640BC2e1E7cdD4Bc60ca0, // Timelock
            proxyType: ProxyType.TransparentUpgradeable,
            isUpgradeable: true,
            abiName: "MemerFeatures"
        });

        // Library dependencies for MemerUSDTierManager
        LibraryDependency[] storage tierManagerLibs = s_libraryDependencies[31337]["MemerUSDTierManager"];
        tierManagerLibs.push(
            LibraryDependency({
                name: "TierManagementLib",
                currentAddress: address(0), // Will be set during upgrade
                newAddress: address(0),
                needsRedeploy: true
            })
        );

        console.log("Anvil registry initialized (Chain ID 31337)");
    }

    /**
     * @notice Initialize Sepolia (Chain ID 84532) contract registry
     * @dev Placeholder for Sepolia deployment addresses
     */
    function _initializeSepoliaRegistry() private pure {
        // TODO: Add Sepolia deployment addresses when available
        console.log("Sepolia registry initialized (Chain ID 84532)");
    }

    /**
     * @notice Initialize Mainnet (Chain ID 8453) contract registry
     * @dev Placeholder for mainnet deployment addresses
     */
    function _initializeMainnetRegistry() private pure {
        // TODO: Add mainnet deployment addresses when available
        console.log("Mainnet registry initialized (Chain ID 8453)");
    }

    /**
     * @notice Helper to log contract info
     * @param contractName Contract name
     * @param info Contract information
     */
    function logContractInfo(string memory contractName, ContractInfo memory info) public pure {
        console.log("=== Contract Info:", contractName, "===");
        console.log("  Proxy Address:", info.proxyAddress);
        console.log("  Implementation:", info.implementationAddress);
        console.log("  Owner:", info.owner);
        console.log("  Proxy Type:", info.proxyType == ProxyType.UUPS ? "UUPS" : "TransparentUpgradeable");
        console.log("  Upgradeable:", info.isUpgradeable);
        console.log("  ABI Name:", info.abiName);
    }
}
