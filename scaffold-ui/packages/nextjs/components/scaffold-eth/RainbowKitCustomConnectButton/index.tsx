"use client";

// @refresh reset
import { EthBalance } from "../EthBalance";
import { EthBalanceUSD } from "../EthBalanceUSD";
import { MemerBalance } from "../MemerBalance";
import { Balance } from "../Balance";
import { AddressInfoDropdown } from "./AddressInfoDropdown";
import { AddressQRCodeModal } from "./AddressQRCodeModal";
import { WrongNetworkDropdown } from "./WrongNetworkDropdown";
import { ConnectButton } from "@rainbow-me/rainbowkit";
import { Address } from "viem";
import { useNetworkColor } from "~~/hooks/scaffold-eth";
import { useTargetNetwork } from "~~/hooks/scaffold-eth/useTargetNetwork";
import { getBlockExplorerAddressLink } from "~~/utils/scaffold-eth";

/**
 * Custom Wagmi Connect Button (watch balance + custom design)
 */
export const RainbowKitCustomConnectButton = () => {
    const networkColor = useNetworkColor();
    const { targetNetwork } = useTargetNetwork();

    return (
        <ConnectButton.Custom>
            {({ account, chain, openConnectModal, mounted }) => {
                const connected = mounted && account && chain;
                const blockExplorerAddressLink = account
                    ? getBlockExplorerAddressLink(targetNetwork, account.address)
                    : undefined;

                return (
                    <>
                        {(() => {
                            if (!connected) {
                                return (
                                    <button
                                        className="btn btn-primary btn-sm shadow-memer-gold hover:shadow-memer-card-hover transition-all duration-200 font-medium px-6 py-2 rounded-memer-button border-0"
                                        onClick={openConnectModal}
                                        type="button"
                                    >
                                        Connect Wallet
                                    </button>
                                );
                            }

                            if (chain.unsupported || chain.id !== targetNetwork.id) {
                                return <WrongNetworkDropdown />;
                            }

                            return (
                                <>
                                    <div className="flex flex-col items-center mr-1">
                                        <div className="flex gap-2">
                                            <EthBalance address={account.address as Address} className="min-h-0 h-auto" />
                                            {targetNetwork.id === 31337 && (
                                                <MemerBalance address={account.address as Address} className="min-h-0 h-auto" />
                                            )}
                                        </div>
                                        <span className="text-xs" style={{ color: networkColor }}>
                                            {chain.name}
                                        </span>
                                    </div>
                                    <AddressInfoDropdown
                                        address={account.address as Address}
                                        displayName={account.displayName}
                                        ensAvatar={account.ensAvatar}
                                        blockExplorerAddressLink={blockExplorerAddressLink}
                                    />
                                    <AddressQRCodeModal address={account.address as Address} modalId="qrcode-modal" />
                                </>
                            );
                        })()}
                    </>
                );
            }}
        </ConnectButton.Custom>
    );
};
