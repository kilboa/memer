// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {console} from "forge-std/console.sol";

/**
 * @title DEXConfigHelper
 * @notice Shared configuration and helper functions for all DEX setup scripts
 * @dev Single source of truth for formatting, validation, and logging across DEX operations
 */
library DEXConfigHelper {
    /* Shared Constants */
    uint256 private constant PRECISION = 1e18;
    uint256 private constant MILLION = 1_000_000;
    uint256 private constant BILLION = 1_000_000_000;

    /* Slippage Protection */
    uint256 public constant DEFAULT_SLIPPAGE_BPS = 50; // 0.5%

    /* Custom Errors */
    error DEXConfigHelper__InvalidAmount();
    error DEXConfigHelper__InsufficientBalance();

    /**
     * @notice Calculate how much additional tokens need to be transferred
     * @param required Total amount required
     * @param current Current amount available
     * @return needed Amount that needs to be transferred (0 if sufficient)
     */
    function calculateNeededTransfer(uint256 required, uint256 current) internal pure returns (uint256 needed) {
        if (current >= required) {
            return 0;
        }
        return required - current;
    }

    /**
     * @notice Validate that sufficient tokens are available for transfer
     * @param available Amount available in wallet
     * @param needed Amount needed for transfer
     * @return isValid True if sufficient tokens are available
     */
    function validateSufficientBalance(uint256 available, uint256 needed) internal pure returns (bool isValid) {
        return available >= needed;
    }

    /**
     * @notice Format token amount for human-readable display
     * @param amount Token amount in wei
     * @return formatted Human-readable string (e.g., "280M", "1.5B")
     */
    function formatTokenAmount(uint256 amount) internal pure returns (string memory formatted) {
        if (amount == 0) return "0";

        // Convert to tokens (divide by 1e18)
        uint256 tokens = amount / PRECISION;

        if (tokens >= BILLION) {
            uint256 billions = tokens / BILLION;
            uint256 remainder = (tokens % BILLION) / (BILLION / 10);
            if (remainder > 0) {
                return string(abi.encodePacked(_toString(billions), ".", _toString(remainder), "B"));
            } else {
                return string(abi.encodePacked(_toString(billions), "B"));
            }
        } else if (tokens >= MILLION) {
            uint256 millions = tokens / MILLION;
            uint256 remainder = (tokens % MILLION) / (MILLION / 10);
            if (remainder > 0) {
                return string(abi.encodePacked(_toString(millions), ".", _toString(remainder), "M"));
            } else {
                return string(abi.encodePacked(_toString(millions), "M"));
            }
        } else if (tokens >= 1000) {
            uint256 thousands = tokens / 1000;
            uint256 remainder = (tokens % 1000) / 100;
            if (remainder > 0) {
                return string(abi.encodePacked(_toString(thousands), ".", _toString(remainder), "K"));
            } else {
                return string(abi.encodePacked(_toString(thousands), "K"));
            }
        } else {
            return string(abi.encodePacked(_toString(tokens), " tokens"));
        }
    }

    /**
     * @notice Format ETH amount for human-readable display
     * @param amount ETH amount in wei
     * @return formatted Human-readable string (e.g., "1.05 ETH", "0.5 ETH")
     */
    function formatEthAmount(uint256 amount) internal pure returns (string memory formatted) {
        if (amount == 0) return "0 ETH";

        // Convert wei to ETH with proper decimal handling
        uint256 whole = amount / 1e18; // Whole ETH part
        uint256 remainder = amount % 1e18; // Remaining wei

        if (remainder == 0) {
            return string(abi.encodePacked(_toString(whole), " ETH"));
        } else {
            // Convert remainder to 3 decimal places (thousandths)
            uint256 decimal = remainder / 1e15; // Convert to milliETH (3 decimal places)

            // Handle decimal formatting with proper zero padding
            if (decimal >= 100) {
                // 3 digits: remove trailing zeros
                while (decimal > 0 && decimal % 10 == 0) {
                    decimal /= 10;
                }
                return string(abi.encodePacked(_toString(whole), ".", _toString(decimal), " ETH"));
            } else if (decimal >= 10) {
                // 2 digits: need to show as 0.0X
                if (decimal % 10 == 0) {
                    decimal /= 10;
                    return string(abi.encodePacked(_toString(whole), ".0", _toString(decimal), " ETH"));
                } else {
                    return string(abi.encodePacked(_toString(whole), ".0", _toString(decimal), " ETH"));
                }
            } else {
                // 1 digit: need to show as 0.00X
                return string(abi.encodePacked(_toString(whole), ".00", _toString(decimal), " ETH"));
            }
        }
    }

    /**
     * @notice Log pre-flight validation results in human-readable format
     * @param dexName Name of the DEX (e.g., "Uniswap", "Sushiswap", "Aerodrome")
     * @param memerRequired Required MEMER amount
     * @param ethRequired Required ETH amount
     * @param memerAvailable Available MEMER amount
     * @param ethAvailable Available ETH amount
     */
    function logPreFlightValidation(
        string memory dexName,
        uint256 memerRequired,
        uint256 ethRequired,
        uint256 memerAvailable,
        uint256 ethAvailable
    ) internal pure {
        console.log("=== PRE-FLIGHT FUND VALIDATION ===");
        console.log("DEX Setup:", dexName);
        console.log("Required MEMER:", formatTokenAmount(memerRequired));
        console.log("Required ETH:", formatEthAmount(ethRequired));
        console.log("");
        console.log("Available funds:");
        console.log("FUNDS - MEMER:", formatTokenAmount(memerAvailable));
        console.log("FUNDS - ETH:", formatEthAmount(ethAvailable));
        console.log("");

        // Validate sufficiency
        bool memerSufficient = validateSufficientBalance(memerAvailable, memerRequired);
        bool ethSufficient = validateSufficientBalance(ethAvailable, ethRequired);

        if (memerSufficient) {
            uint256 remaining = memerAvailable - memerRequired;
            console.log("SUCCESS - MEMER: Sufficient funds available");
            console.log("   After setup:", formatTokenAmount(remaining), "remaining");
        } else {
            uint256 shortfall = memerRequired - memerAvailable;
            console.log("ERROR - INSUFFICIENT MEMER TOKENS");
            console.log("   Shortfall:", formatTokenAmount(shortfall));
        }

        if (ethSufficient) {
            uint256 remaining = ethAvailable - ethRequired;
            console.log("SUCCESS - ETH: Sufficient funds available");
            console.log("   After setup:", formatEthAmount(remaining), "remaining");
        } else {
            uint256 shortfall = ethRequired - ethAvailable;
            console.log("ERROR - INSUFFICIENT ETH");
            console.log("   Shortfall:", formatEthAmount(shortfall));
        }

        console.log("");
        if (memerSufficient && ethSufficient) {
            console.log("SUCCESS - PRE-FLIGHT VALIDATION PASSED");
            console.log("PROCEEDING - Proceeding with", dexName, "setup...");
        } else {
            console.log("ERROR - PRE-FLIGHT VALIDATION FAILED");
            if (!memerSufficient) revert DEXConfigHelper__InsufficientBalance();
            if (!ethSufficient) revert DEXConfigHelper__InsufficientBalance();
        }
        console.log("");
    }

    /**
     * @notice Log transfer operations in human-readable format
     * @param tokenName Name of the token being transferred
     * @param amount Amount being transferred
     * @param from Source address
     * @param to Destination address
     */
    function logTransfer(string memory tokenName, uint256 amount, address from, address to) internal pure {
        if (amount == 0) {
            console.log("INFO: No", tokenName, "transfer needed - sufficient balance already available");
            return;
        }

        string memory formattedAmount;
        if (keccak256(abi.encodePacked(tokenName)) == keccak256(abi.encodePacked("MEMER"))) {
            formattedAmount = formatTokenAmount(amount);
        } else {
            formattedAmount = formatEthAmount(amount);
        }

        console.log("TRANSFER: Transferring", formattedAmount, tokenName);
        console.log("   From:", from);
        console.log("   To:", to);
    }

    /**
     * @notice Log balance validation results
     * @param contractAddress Address being validated
     * @param tokenName Name of the token
     * @param required Required amount
     * @param available Available amount
     */
    function logBalanceValidation(address contractAddress, string memory tokenName, uint256 required, uint256 available)
        internal
        pure
    {
        string memory formattedRequired;
        string memory formattedAvailable;

        if (keccak256(abi.encodePacked(tokenName)) == keccak256(abi.encodePacked("MEMER"))) {
            formattedRequired = formatTokenAmount(required);
            formattedAvailable = formatTokenAmount(available);
        } else {
            formattedRequired = formatEthAmount(required);
            formattedAvailable = formatEthAmount(available);
        }

        console.log("VALIDATION:", tokenName, "balance for", contractAddress);
        console.log("   Required:", formattedRequired);
        console.log("   Available:", formattedAvailable);

        if (available >= required) {
            console.log("   Status: SUFFICIENT");
        } else {
            console.log("   Status: INSUFFICIENT");
        }
    }

    /**
     * @notice Log final setup results for any DEX
     * @param dexName Name of the DEX
     * @param poolAddress Address of the created pool (or primary pool for Uniswap)
     * @param secondaryPoolAddress Address of secondary pool (Uniswap only, use address(0) for others)
     * @param memerUsed Amount of MEMER used
     * @param ethUsed Amount of ETH used
     * @param additionalInfo Additional information specific to the DEX
     */
    function logFinalResults(
        string memory dexName,
        address poolAddress,
        address secondaryPoolAddress,
        uint256 memerUsed,
        uint256 ethUsed,
        string memory additionalInfo
    ) internal pure {
        console.log("SUCCESS ===", dexName, "SETUP COMPLETED SUCCESSFULLY ===");
        console.log("");
        console.log("POOLS - Pool Information:");

        if (secondaryPoolAddress != address(0)) {
            // Uniswap case with two pools
            console.log("   Primary Pool:", poolAddress);
            console.log("   Secondary Pool:", secondaryPoolAddress);
        } else {
            // Single pool case
            console.log("   Pool Address:", poolAddress);
        }

        if (bytes(additionalInfo).length > 0) {
            console.log("   Additional Info:", additionalInfo);
        }

        console.log("");
        console.log("LIQUIDITY - Liquidity Provided:");
        console.log("   MEMER:", formatTokenAmount(memerUsed));
        console.log("   ETH/WETH:", formatEthAmount(ethUsed));
        console.log("");
        console.log("OWNERSHIP - Ownership transferred to timelock controller");
        console.log("COMPLETE - Setup process completed successfully!");
    }

    /**
     * @notice Calculate minimum amounts with slippage protection
     * @param amount Original amount
     * @param slippageBps Slippage in basis points (50 = 0.5%)
     * @return minAmount Minimum amount after slippage
     */
    function calculateMinAmount(uint256 amount, uint256 slippageBps) internal pure returns (uint256 minAmount) {
        return amount * (10000 - slippageBps) / 10000;
    }

    /**
     * @notice Internal helper to convert uint256 to string
     * @param value Number to convert
     * @return String representation of the number
     */
    function _toString(uint256 value) internal pure returns (string memory) {
        if (value == 0) {
            return "0";
        }
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }
}
