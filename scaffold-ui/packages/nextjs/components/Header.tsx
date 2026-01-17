"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useTheme } from "next-themes";
import { Bars3Icon, BugAntIcon, HomeIcon, CogIcon, GlobeAltIcon } from "@heroicons/react/24/outline";
import { Web3ModalConnectButton } from "~~/components/scaffold-eth/Web3ModalConnectButton";
import { TokenAddressCopy } from "~~/components/TokenAddressCopy";
import { useOutsideClick } from "~~/hooks/scaffold-eth";
import { getFeatureFlags } from "~~/utils/environment";

type HeaderMenuLink = {
    label: string;
    href: string;
    icon?: React.ReactNode;
};

const getAllMenuLinks = (): HeaderMenuLink[] => [
    {
        label: "Home",
        href: "/",
        icon: <HomeIcon className="h-4 w-4" />,
    },
    {
        label: "Dashboard",
        href: "/token-holder",
        icon: <CogIcon className="h-4 w-4" />,
    },
    {
        label: "MEMER.world",
        href: "https://www.memer.world",
        icon: <GlobeAltIcon className="h-4 w-4" />,
    },
    {
        label: "Debug Contracts",
        href: "/debug",
        icon: <BugAntIcon className="h-4 w-4" />,
    },
];

export const HeaderMenuLinks = () => {
    const pathname = usePathname();
    const { showDebugInfo } = getFeatureFlags();

    // Filter out debug contracts link if debug mode is disabled
    const menuLinks = getAllMenuLinks().filter(link =>
        link.href !== "/debug" || showDebugInfo
    );

    return (
        <>
            {menuLinks.map(({ label, href, icon }) => {
                const isActive = pathname === href;
                const isExternal = href.startsWith('http');

                return (
                    <li key={href}>
                        <Link
                            href={href}
                            passHref
                            target={isExternal ? "_blank" : undefined}
                            rel={isExternal ? "noopener noreferrer" : undefined}
                            className={`${isActive ? "bg-secondary shadow-md" : ""
                                } hover:bg-secondary hover:shadow-md focus:!bg-secondary active:!text-neutral py-1.5 px-3 text-sm rounded-full gap-2 grid grid-flow-col`}
                        >
                            {icon}
                            <span>{label}</span>
                            {isExternal && (
                                <svg className="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14" />
                                </svg>
                            )}
                        </Link>
                    </li>
                );
            })}
        </>
    );
};

/**
 * Site header
 */
export const Header = () => {
    const [isDrawerOpen, setIsDrawerOpen] = useState(false);
    const burgerMenuRef = useRef<HTMLDivElement>(null);
    useOutsideClick(
        burgerMenuRef,
        useCallback(() => setIsDrawerOpen(false), []),
    );

    return (
        <div className="sticky top-0 navbar bg-base-100 min-h-0 flex-shrink-0 justify-between z-20 shadow-md shadow-secondary px-0 sm:px-2">
            <div className="navbar-start w-auto lg:w-1/2">
                <div className="lg:hidden dropdown" ref={burgerMenuRef}>
                    <label
                        tabIndex={0}
                        className={`ml-1 btn btn-ghost flex items-center gap-2 ${isDrawerOpen ? "hover:bg-secondary" : "hover:bg-transparent"}`}
                        onClick={() => {
                            setIsDrawerOpen(prevIsOpenState => !prevIsOpenState);
                        }}
                    >
                        <Bars3Icon className="h-5 w-5" />
                        <span className="text-sm font-bold uppercase tracking-wider text-primary">Main Menu</span>
                    </label>
                    {isDrawerOpen && (
                        <ul
                            tabIndex={0}
                            className="menu menu-compact dropdown-content mt-3 p-2 shadow bg-base-100 rounded-box w-52"
                            onClick={() => {
                                setIsDrawerOpen(false);
                            }}
                        >
                            <HeaderMenuLinks />
                        </ul>
                    )}
                </div>
                <Link href="/" passHref className="hidden lg:flex items-center gap-3 ml-4 mr-6 shrink-0 hover:opacity-80 transition-opacity">
                    <div className="flex relative w-10 h-10">
                        <MemerLogo />
                    </div>
                    <div className="flex flex-col">
                        <span className="font-memer-serif font-bold leading-tight text-primary">MEMER 么么儿 App</span>
                    </div>
                </Link>
                <ul className="hidden lg:flex lg:flex-nowrap menu menu-horizontal px-1 gap-2">
                    <HeaderMenuLinks />
                </ul>
            </div>
            <div className="navbar-end flex-grow mr-4 gap-2">
                <TokenAddressCopy variant="full" className="hidden lg:flex" />
                <Web3ModalConnectButton />
            </div>
        </div>
    );
};

const MemerLogo = () => {
    const [isMounted, setIsMounted] = useState(false);
    useEffect(() => {
        setIsMounted(true);
    }, []);

    return isMounted ? (
        <Image
            alt="MEMER Logo"
            className="cursor-pointer rounded-full"
            fill
            src="/MemerLogo.png"
            style={{ objectFit: 'contain' }}
        />
    ) : (
        <div className="w-full h-full rounded-full bg-primary/10"></div>
    );
};
