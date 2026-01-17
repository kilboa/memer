import React from 'react';
import { cn } from '~/utils/cn';

interface MemerInfoAreaProps {
    title: string;
    description: string;
    icon: React.ReactNode;
    iconColor?: 'gold' | 'green' | 'red' | 'blue';
    vertical?: boolean;
    className?: string;
}

export const MemerInfoArea: React.FC<MemerInfoAreaProps> = ({
    title,
    description,
    icon,
    iconColor = 'gold',
    vertical = true,
    className
}) => (
    <div className={cn(
        "flex gap-4",
        vertical ? "flex-col text-center" : "flex-row text-left",
        className
    )}>
        {/* Icon Container - matches landing-ui InfoArea styling */}
        <div className={cn(
            "flex items-center justify-center rounded-full flex-shrink-0 transition-all duration-300",
            vertical ? "w-16 h-16 mx-auto mb-4" : "w-12 h-12",

            // Icon color variants matching landing-ui patterns
            iconColor === 'gold' && "bg-memer-gold text-memer-dark shadow-lg",
            iconColor === 'green' && "bg-memer-green text-white shadow-lg",
            iconColor === 'red' && "bg-red-500 text-white shadow-lg",
            iconColor === 'blue' && "bg-blue-500 text-white shadow-lg",

            // Hover effects
            "hover:scale-110 hover:shadow-xl"
        )}>
            <div className="text-2xl">
                {icon}
            </div>
        </div>

        {/* Content Container */}
        <div className={cn(
            "flex-1",
            vertical ? "space-y-2" : "space-y-1"
        )}>
            <h4 className={cn(
                "font-memer-serif font-bold text-memer-dark leading-tight",
                vertical ? "text-lg mb-2" : "text-base mb-1"
            )}>
                {title}
            </h4>
            <p className={cn(
                "font-memer-sans text-memer-medium leading-relaxed",
                vertical ? "text-base" : "text-sm"
            )}>
                {description}
            </p>
        </div>
    </div>
);

// Specialized variant for feature highlights (matches landing-ui ProductSection)
export const MemerFeatureHighlight: React.FC<{
    title: string;
    description: string;
    icon: React.ReactNode;
    iconColor?: 'gold' | 'green' | 'red' | 'blue';
    className?: string;
}> = ({ title, description, icon, iconColor = 'gold', className }) => (
    <div className={cn(
        "bg-memer-bg-white rounded-memer-card p-6 shadow-memer-card",
        "hover:shadow-memer-card-hover hover:-translate-y-1 transition-all duration-300",
        className
    )}>
        <MemerInfoArea
            title={title}
            description={description}
            icon={icon}
            iconColor={iconColor}
            vertical={true}
        />
    </div>
);

// Trust/Security section variant (matches landing-ui trust patterns)
export const MemerTrustSection: React.FC<{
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

// Checkmark list component (matches landing-ui transparency section)
export const MemerCheckmarkList: React.FC<{
    items: string[];
    columns?: 1 | 2;
    className?: string;
}> = ({ items, columns = 1, className }) => (
    <div className={cn(
        "grid gap-2",
        columns === 1 ? "grid-cols-1" : "grid-cols-1 md:grid-cols-2",
        className
    )}>
        {items.map((item, index) => (
            <div key={index} className="flex items-start gap-2">
                <span className="text-memer-green font-bold text-lg leading-none">✅</span>
                <span className="font-memer-sans text-memer-dark leading-relaxed">
                    {item}
                </span>
            </div>
        ))}
    </div>
);
