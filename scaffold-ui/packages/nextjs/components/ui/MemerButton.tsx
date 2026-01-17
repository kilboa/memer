import React from 'react';
import { cn } from '~/utils/cn';

interface MemerButtonProps {
    children: React.ReactNode;
    className?: string;
    variant?: 'primary' | 'secondary' | 'outline' | 'ghost' | 'security' | 'danger';
    size?: 'sm' | 'md' | 'lg';
    disabled?: boolean;
    loading?: boolean;
    onClick?: () => void;
    type?: 'button' | 'submit' | 'reset';
}

export const MemerButton: React.FC<MemerButtonProps> = ({
    children,
    className,
    variant = 'primary',
    size = 'md',
    disabled = false,
    loading = false,
    onClick,
    type = 'button'
}) => {
    const baseClasses = cn(
        // Base button styling
        "font-memer-sans font-semibold rounded-memer-button transition-all duration-300 ease-in-out",
        "focus:outline-none focus:ring-2 focus:ring-memer-gold focus:ring-opacity-50",
        "disabled:opacity-50 disabled:cursor-not-allowed",

        // Size variants
        size === 'sm' && "px-4 py-2 text-sm",
        size === 'md' && "px-6 py-3 text-base",
        size === 'lg' && "px-8 py-4 text-lg",

        // Variant styles
        variant === 'primary' && [
            "bg-memer-gold text-memer-dark",
            "hover:bg-memer-gold-dark hover:-translate-y-0.5",
            "active:translate-y-0 active:bg-memer-gold-dark",
            "shadow-lg hover:shadow-memer-gold"
        ],

        variant === 'secondary' && [
            "bg-memer-green text-white",
            "hover:bg-memer-green-light hover:-translate-y-0.5",
            "active:translate-y-0",
            "shadow-lg hover:shadow-xl"
        ],

        variant === 'outline' && [
            "border-2 border-memer-gold text-memer-gold bg-transparent",
            "hover:bg-memer-gold hover:text-memer-dark hover:-translate-y-0.5",
            "active:translate-y-0"
        ],

        variant === 'ghost' && [
            "text-memer-gold bg-transparent",
            "hover:bg-memer-gold-light hover:text-memer-dark",
            "active:bg-memer-gold-light"
        ],

        // Landing-ui inspired variants
        variant === 'security' && [
            "bg-memer-green text-white",
            "hover:bg-green-600 hover:-translate-y-0.5",
            "active:translate-y-0 active:bg-green-700",
            "shadow-lg hover:shadow-xl"
        ],

        variant === 'danger' && [
            "bg-red-600 text-white",
            "hover:bg-red-700 hover:-translate-y-0.5",
            "active:translate-y-0 active:bg-red-800",
            "shadow-lg hover:shadow-xl"
        ],

        className
    );

    return (
        <button
            type={type}
            className={baseClasses}
            onClick={onClick}
            disabled={disabled || loading}
        >
            {loading ? (
                <div className="flex items-center justify-center">
                    <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-current mr-2"></div>
                    Loading...
                </div>
            ) : (
                children
            )}
        </button>
    );
};

// Specialized button variants
export const MemerConnectButton: React.FC<{
    isConnected: boolean;
    onConnect: () => void;
    onDisconnect: () => void;
    address?: string;
}> = ({ isConnected, onConnect, onDisconnect, address }) => (
    <MemerButton
        variant={isConnected ? "outline" : "primary"}
        onClick={isConnected ? onDisconnect : onConnect}
        className="min-w-[160px]"
    >
        {isConnected ? (
            <span>
                {address ? `${address.slice(0, 6)}...${address.slice(-4)}` : 'Connected'}
            </span>
        ) : (
            'Connect Wallet'
        )}
    </MemerButton>
);

export const MemerActionButton: React.FC<{
    action: string;
    loading?: boolean;
    disabled?: boolean;
    onClick: () => void;
}> = ({ action, loading, disabled, onClick }) => (
    <MemerButton
        variant="primary"
        size="lg"
        loading={loading}
        disabled={disabled}
        onClick={onClick}
        className="w-full"
    >
        {action}
    </MemerButton>
);
