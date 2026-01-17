import React from "react";
import Link from "next/link";
import Image from "next/image";
import { hardhat } from "viem/chains";
import { CurrencyDollarIcon } from "@heroicons/react/24/outline";
import { EthBalanceUSD, Balance } from "~~/components/scaffold-eth";
import { MemerButton } from "~~/components/ui/MemerButton";
import TradingDisclaimerLink from "~~/components/ui/TradingDisclaimerLink";
import TradingTierInfoLink from "~~/components/ui/TradingTierInfoLink";
import { useTargetNetwork } from "~~/hooks/scaffold-eth/useTargetNetwork";
import { useGlobalState } from "~~/services/store/store";
import { useAccount } from "wagmi";

/**
 * Site footer
 */
export const Footer = () => {
    const nativeCurrencyPrice = useGlobalState(state => state.nativeCurrency.price);
    const { targetNetwork } = useTargetNetwork();
    const isLocalNetwork = targetNetwork.id === hardhat.id;
    const { address } = useAccount();

    return (
        <>
            {/* Development Tools - Fixed Bottom Bar (only for local networks) */}
            {isLocalNetwork && (
                <div className="fixed flex justify-between items-center w-full z-10 p-4 bottom-0 left-0 pointer-events-none">
                    <div className="flex flex-col md:flex-row gap-2 pointer-events-auto">
                        {/* ETH Balance in USD */}
                        {address && (
                            <EthBalanceUSD
                                address={address}
                                className="btn btn-primary btn-sm font-normal gap-1 cursor-auto"
                                showToggleIcon={false}
                            />
                        )}

                        {/* MEMER Balance in USD (only for Anvil) */}
                        {address && targetNetwork.id === 31337 && (
                            <Balance
                                address={address}
                                className="btn btn-primary btn-sm font-normal gap-1 cursor-auto"
                                showToggleIcon={false}
                            />
                        )}

                    </div>
                </div>
            )}

            {/* Main Footer */}
            <footer className="bg-memer-dark text-white border-t-4 border-memer-gold mt-16 py-10 relative z-20">
                <div className="max-w-7xl mx-auto px-6">
                    <div className="flex flex-col lg:flex-row justify-between items-start gap-8">

                        {/* Left Section - Contact & Feedback */}
                        <div className="flex flex-col lg:flex-row items-start lg:items-center gap-4">
                            <div className="text-white font-medium text-base">
                                Feedback & Inquiries
                            </div>
                            <Link href="/contact">
                                <MemerButton
                                    variant="primary"
                                    size="md"
                                    className="shadow-lg hover:shadow-xl transition-all duration-300"
                                >
                                    Contact Us
                                </MemerButton>
                            </Link>
                        </div>

                        {/* Right Section - Legal & Copyright */}
                        <div className="text-right lg:text-right w-full lg:w-auto">
                            {/* Copyright */}
                            <div className="mb-2">
                                &copy; 2025 Nepa Consultancy, LLC. All rights reserved.
                            </div>

                            {/* Trademark */}
                            <div className="text-sm mb-4 text-memer-light">
                                MEMER™, MEMER 么么儿™ and associated logos are trademarks of Nepa Consultancy, LLC.
                            </div>

                            {/* Legal Links */}
                            <div className="text-sm mb-6">
                                <Link
                                    href="/docs/legal-disclaimer"
                                    className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mr-2"
                                >
                                    Legal Disclaimer
                                </Link>
                                <span className="text-memer-light">|</span>
                                <Link
                                    href="/docs/intellectual-property"
                                    className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mx-2"
                                >
                                    Intellectual Property
                                </Link>
                                <span className="text-memer-light">|</span>
                                <Link
                                    href="/docs/tax-implications"
                                    className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mx-2"
                                >
                                    Tax Implications
                                </Link>
                                <span className="text-memer-light">|</span>
                                <Link
                                    href="/docs/terms-of-service"
                                    className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mx-2"
                                >
                                    Terms of Service
                                </Link>
                                <span className="text-memer-light">|</span>
                                <Link
                                    href="/docs/privacy-policy"
                                    className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mx-2"
                                >
                                    Privacy Policy
                                </Link>
                                <span className="text-memer-light">|</span>
                                <TradingDisclaimerLink className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 mx-2">
                                    Trading Disclaimer
                                </TradingDisclaimerLink>
                                <span className="text-memer-light">|</span>
                                <TradingTierInfoLink className="text-memer-gold hover:text-memer-gold-light transition-colors duration-200 ml-2">
                                    Trading Tier Information
                                </TradingTierInfoLink>
                            </div>

                            {/* Legal Disclaimers */}
                            <div className="text-xs text-memer-light border-t border-memer-gray pt-4 max-w-2xl ml-auto">
                                <div className="mb-3">
                                    <strong className="text-white">Tax Information:</strong> MEMER DAO charitable activities are not tax-deductible. This website provides educational information only and is not tax advice. We are not financial advisors, tax accountants, or attorneys. Please consult qualified professionals for tax guidance.
                                </div>
                                <div className="mb-3">
                                    <strong className="text-white">Legal Status:</strong> $MEMER is a utility token for community governance, not a security or investment. DAO participation is civic engagement, not charitable giving for tax purposes.
                                </div>
                                <div>
                                    <strong className="text-white">3rd Party References:</strong> The DEXs, bridges, blockchain tools, and reference sites displayed on this platform are not official partners or sponsors of MEMER. We do not represent, endorse, or speak for these organizations in any capacity. Organization names, logos, and links are provided for educational and informational purposes only. Display of logos does not imply endorsement by these organizations of MEMER, our platform, or $MEMER token.
                                </div>
                            </div>
                        </div>
                    </div>

                    {/* MEMER Branding Section */}
                    <div className="border-t border-memer-gray mt-8 pt-6">
                        <div className="flex flex-col md:flex-row justify-center items-center gap-4 text-sm">
                            <div className="flex items-center gap-2">
                                <Image
                                    src="/MemerLogo.png"
                                    alt="MEMER Logo"
                                    width={24}
                                    height={24}
                                    className="rounded-full"
                                />
                                <span className="font-memer-serif font-bold text-memer-gold text-lg">MEMER 么么儿</span>
                            </div>
                            <span className="text-memer-light hidden md:inline">·</span>
                            <div className="text-memer-light">
                                A panda with purpose - Serving global mutual aid networks & philanthropic communities
                            </div>
                        </div>
                    </div>
                </div>
            </footer>
        </>
    );
};
