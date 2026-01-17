// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMemerController
 * @dev Interface for the Memer token controller that validates transfers and calculates fees
 * @notice This interface defines the validation functionality that MemerCore uses
 * before executing any token transfers
 */
interface IMemerController {
    /* === Error Codes === */
    error MemerController__Unauthorized(address caller);
    error MemerController__TradingNotEnabled();
    error MemerController__ExceedsMaxWalletAmount(
        uint256 currentBalance, uint256 attemptedAmount, uint256 maxWalletLimit, string help
    );
    error MemerController__TransferAmountExceedsLimit(uint256 attemptedAmount, uint256 limit, string help);
    error MemerController__TransferCooldownNotElapsed(); // Likely unused, handled by TierManager
    error MemerController__DailyLimitExceeded(); // Likely unused, handled by TierManager
    error MemerController__TierLimitExceeded(); // Likely unused, handled by TierManager
    error MemerController__InvalidAddress(address provided);
    error MemerController__InvalidTransferAmount(uint256 amount);

    /**
     * @dev Validates a transfer and calculates any applicable charity fee
     * @param from Address sending tokens
     * @param to Address receiving tokens
     * @param amount Number of tokens to transfer
     * @return charityFee Amount of tokens to be sent to charity
     */
    function validateTransfer(address from, address to, uint256 amount) external returns (uint256 charityFee);

    /**
     * @dev Returns the features contract address
     * @return address The MemerFeatures contract address
     */
    function getMemerFeatures() external view returns (address);
}
