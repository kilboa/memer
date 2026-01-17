"use client";

import React, { useState } from "react";
import { TradingWarningModal } from "../token-holder/TradingWarningModal";

interface TradingTierInfoLinkProps {
    children: React.ReactNode;
    className?: string;
    style?: React.CSSProperties;
}

const TradingTierInfoLink: React.FC<TradingTierInfoLinkProps> = ({
    children,
    className,
    style
}) => {
    const [isModalOpen, setIsModalOpen] = useState(false);

    const handleClick = (e: React.MouseEvent) => {
        e.preventDefault();
        setIsModalOpen(true);
    };

    const handleClose = () => {
        setIsModalOpen(false);
    };

    const handleContinue = () => {
        setIsModalOpen(false);
        // Don't redirect anywhere, just close the modal
    };

    return (
        <>
            <a
                href="#"
                onClick={handleClick}
                className={className}
                style={style}
            >
                {children}
            </a>
            <TradingWarningModal
                isOpen={isModalOpen}
                onClose={handleClose}
                onContinue={handleContinue}
                dexName="Information"
            />
        </>
    );
};

export default TradingTierInfoLink;
