"use client";

import React, { useState } from "react";
import DisclaimerDialog from "./DisclaimerDialog";

interface TradingDisclaimerLinkProps {
    children: React.ReactNode;
    className?: string;
    style?: React.CSSProperties;
}

const TradingDisclaimerLink: React.FC<TradingDisclaimerLinkProps> = ({
    children,
    className,
    style
}) => {
    const [showModal, setShowModal] = useState(false);

    const handleClick = (e: React.MouseEvent) => {
        e.preventDefault();
        // Clear the localStorage to force the modal to show
        localStorage.removeItem("scaffoldDisclaimerAcknowledged");
        setShowModal(true);
    };

    const handleModalClose = () => {
        setShowModal(false);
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
            {showModal && (
                <DisclaimerDialog shouldShow={true} />
            )}
        </>
    );
};

export default TradingDisclaimerLink;
