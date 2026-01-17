import React from 'react';
import { cn } from '~/utils/cn';

interface TypographyProps {
    children: React.ReactNode;
    className?: string;
}

interface MemerCardProps {
    children: React.ReactNode;
    className?: string;
    hover?: boolean;
    goldBorder?: boolean;
    onClick?: () => void;
}

export const MemerCard: React.FC<MemerCardProps> = ({
    children,
    className,
    hover = true,
    goldBorder = false,
    onClick
}) => (
    <div
        className={cn(
            // Base card styling
            "bg-memer-bg-white rounded-memer-card p-memer-lg shadow-memer-card",
            "transition-all duration-300 ease-in-out",

            // Hover effects
            hover && "hover:shadow-memer-card-hover hover:-translate-y-1 hover:scale-[1.02]",

            // Gold border variant
            goldBorder && "border-2 border-memer-gold",

            // Interactive cursor
            onClick && "cursor-pointer",

            className
        )}
        onClick={onClick}
    >
        {children}
    </div>
);

export const MemerCardHeader: React.FC<TypographyProps> = ({ children, className }) => (
    <div className={cn(
        "border-b border-gray-100 pb-4 mb-6 relative",
        "after:content-[''] after:absolute after:bottom-0 after:left-0 after:w-20 after:h-1",
        "after:bg-gradient-to-r after:from-memer-gold after:to-memer-gold-hover after:rounded-full",
        className
    )}>
        {children}
    </div>
);

export const MemerCardBody: React.FC<TypographyProps> = ({ children, className }) => (
    <div className={cn("space-y-4", className)}>
        {children}
    </div>
);

export const MemerCardFooter: React.FC<TypographyProps> = ({ children, className }) => (
    <div className={cn(
        "border-t border-gray-100 pt-4 mt-6 flex justify-between items-center",
        className
    )}>
        {children}
    </div>
);

// Specialized card variants
export const MemerStatsCard: React.FC<{
    title: string;
    value: string;
    subtitle?: string;
    icon?: React.ReactNode;
    trend?: 'up' | 'down' | 'neutral';
    additionalInfo?: string;
}> = ({ title, value, subtitle, icon, trend, additionalInfo }) => (
    <MemerCard className="text-center">
        {icon && (
            <div className="flex justify-center mb-4 text-memer-gold text-3xl">
                {icon}
            </div>
        )}
        <h3 className="font-memer-serif text-sm font-bold text-memer-medium mb-2">
            {title}
        </h3>
        <div className="text-lg font-bold text-memer-dark mb-1">
            {value}
        </div>
        {subtitle && (
            <p className="text-sm text-memer-gray">
                {subtitle}
            </p>
        )}
        {additionalInfo && (
            <div className="mt-3 p-2 bg-gray-50 rounded text-xs text-gray-600 border border-gray-200">
                {additionalInfo}
            </div>
        )}
    </MemerCard>
);

// Trust/Security card variant (matches landing-ui trust patterns)
export const MemerTrustCard: React.FC<{
    title: string;
    features: string[];
    icon?: React.ReactNode;
    className?: string;
}> = ({ title, features, icon, className }) => (
    <div className={cn(
        "bg-memer-gold-light border-2 border-memer-green rounded-memer-card p-6",
        "shadow-lg hover:shadow-xl transition-all duration-300",
        className
    )}>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            {/* Features List */}
            <div>
                <h3 className="font-memer-serif text-xl font-bold text-memer-dark mb-4">
                    {title}
                </h3>
                <ul className="space-y-2">
                    {features.map((feature, index) => (
                        <li key={index} className="flex items-start gap-2 text-memer-dark">
                            <span className="text-memer-green font-bold text-lg leading-none">✅</span>
                            <span className="font-memer-sans leading-relaxed">{feature}</span>
                        </li>
                    ))}
                </ul>
            </div>

            {/* Icon Section */}
            {icon && (
                <div className="text-center">
                    <div className="w-16 h-16 bg-memer-green rounded-full flex items-center justify-center mx-auto mb-4 shadow-lg">
                        <div className="text-white text-2xl">
                            {icon}
                        </div>
                    </div>
                    <p className="text-sm text-memer-medium font-semibold">
                        Verified Secure
                    </p>
                </div>
            )}
        </div>
    </div>
);

// Feature highlight card (matches landing-ui ProductSection InfoArea)
export const MemerFeatureCard: React.FC<{
    title: string;
    description: string;
    icon: React.ReactNode;
    iconColor?: 'gold' | 'green' | 'red' | 'blue';
    className?: string;
}> = ({ title, description, icon, iconColor = 'gold', className }) => (
    <MemerCard className={cn("text-center", className)}>
        {/* Icon */}
        <div className={cn(
            "w-16 h-16 rounded-full flex items-center justify-center mx-auto mb-4 shadow-lg transition-all duration-300 hover:scale-110",
            iconColor === 'gold' && "bg-memer-gold text-memer-dark",
            iconColor === 'green' && "bg-memer-green text-white",
            iconColor === 'red' && "bg-red-500 text-white",
            iconColor === 'blue' && "bg-blue-500 text-white"
        )}>
            <div className="text-2xl">
                {icon}
            </div>
        </div>

        {/* Content */}
        <h4 className="font-memer-serif text-lg font-bold text-memer-dark mb-2">
            {title}
        </h4>
        <p className="font-memer-sans text-memer-medium leading-relaxed">
            {description}
        </p>
    </MemerCard>
);
