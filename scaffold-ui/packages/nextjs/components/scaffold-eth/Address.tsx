"use client";

import { useEffect, useState } from "react";
import { formatAddress } from "../../utils/scaffold-eth";

type AddressProps = {
    address?: string;
    disableAddressLink?: boolean;
    format?: boolean;
};

/**
 * Display an address with a copy button and optional ENS lookup
 */
export const Address = ({ address, disableAddressLink, format = true }: AddressProps) => {
    const [displayAddress, setDisplayAddress] = useState<string>("");

    useEffect(() => {
        if (address && format) {
            setDisplayAddress(formatAddress(address));
        } else if (address) {
            setDisplayAddress(address);
        }
    }, [address, format]);

    if (!address) {
        return <span>No address</span>;
    }

    return (
        <div className="flex items-center">
            <span className="font-mono">{displayAddress}</span>
        </div>
    );
};
