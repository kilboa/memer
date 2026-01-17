"use client";

import React from "react";
import { cn } from "~/utils/cn";

interface ComingSoonWrapperProps {
    children: React.ReactNode;
    message?: string;
    opacity?: number;
    showOverlay?: boolean;
    className?: string;
    overlayClassName?: string;
    disabled?: boolean;
}

export const ComingSoonWrapper: React.FC<ComingSoonWrapperProps> = ({
    children,
    message = "Coming Soon",
    opacity = 0.3,
    showOverlay = true,
    className,
    overlayClassName,
    disabled = true,
}) => {
    if (!disabled) {
        // If not disabled, render children normally without any wrapper
        return <>{children}</>;
    }

    return (
        <div className={cn("relative", className)}>
            {/* Content with reduced opacity */}
            <div
                className="transition-opacity duration-300"
                style={{ opacity }}
            >
                {children}
            </div>

            {/* Overlay */}
            {showOverlay && (
                <div className={cn(
                    "absolute inset-0 flex items-center justify-center",
                    "bg-white bg-opacity-60 backdrop-blur-[2.0px]",
                    "rounded-memer-card",
                    "pointer-events-none",
                    overlayClassName
                )}>
                    <div className="text-center p-4">
                        <div className="inline-flex items-center gap-2 px-4 py-2 bg-memer-gold bg-opacity-60 rounded-full shadow-lg">
                            <span className="text-2xl animate-pulse">🚧</span>
                            <span className="font-memer-sans font-semibold text-memer-dark text-sm md:text-base">
                                {message}
                            </span>
                        </div>
                    </div>
                </div>
            )}

            {/* Prevent interactions */}
            {disabled && (
                <div className="absolute inset-0 cursor-not-allowed" />
            )}
        </div>
    );
};

// Specialized wrapper for cards
export const ComingSoonCard: React.FC<ComingSoonWrapperProps> = (props) => (
    <ComingSoonWrapper
        {...props}
        className={cn("rounded-memer-card", props.className)}
    />
);

// Specialized wrapper for buttons
export const ComingSoonButton: React.FC<ComingSoonWrapperProps> = (props) => (
    <ComingSoonWrapper
        {...props}
        message={props.message || "Feature Coming Soon"}
        opacity={0.25}
        overlayClassName={cn(
            "rounded-memer-button",
            "bg-white bg-opacity-40 backdrop-blur-[0.5px]",
            props.overlayClassName
        )}
    />
);

// Specialized wrapper for sections
export const ComingSoonSection: React.FC<ComingSoonWrapperProps> = (props) => (
    <ComingSoonWrapper
        {...props}
        message={props.message || "This section is coming soon"}
        opacity={0.4}
        overlayClassName={cn(
            "bg-gradient-to-br from-white via-memer-gold-light to-white bg-opacity-90",
            props.overlayClassName
        )}
    />
);
