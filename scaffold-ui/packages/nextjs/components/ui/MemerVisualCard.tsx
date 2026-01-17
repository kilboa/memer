import React from 'react';
import { cn } from '~/utils/cn';
import { MemerH3, MemerBody } from './Typography';

interface MemerVisualCardProps {
    title: string;
    subtitle?: string;
    backgroundImage?: string;
    overlayOpacity?: number;
    className?: string;
    children?: React.ReactNode;
    height?: 'sm' | 'md' | 'lg';
}

// Background image overlay card (matches landing-ui visual sections)
export const MemerVisualCard: React.FC<MemerVisualCardProps> = ({
    title,
    subtitle,
    backgroundImage,
    overlayOpacity = 0.7,
    className,
    children,
    height = 'md'
}) => (
    <div className={cn(
        "relative rounded-memer-card overflow-hidden shadow-memer-card",
        height === 'sm' && "h-64",
        height === 'md' && "h-80",
        height === 'lg' && "h-96",
        className
    )}>
        {/* Background Image */}
        {backgroundImage && (
            <div
                className="absolute inset-0 bg-cover bg-center"
                style={{ backgroundImage: `url(${backgroundImage})` }}
            />
        )}

        {/* Overlay */}
        <div
            className="absolute inset-0 bg-memer-dark rounded-memer-card"
            style={{ opacity: overlayOpacity }}
        />

        {/* Content */}
        <div className="relative h-full flex items-center justify-center p-6 text-center">
            <div className="text-white max-w-md">
                <MemerH3 className="text-white mb-2">
                    {title}
                </MemerH3>
                {subtitle && (
                    <MemerBody className="text-gray-200 mb-0">
                        {subtitle}
                    </MemerBody>
                )}
                {children}
            </div>
        </div>
    </div>
);

// Split content card (matches landing-ui grid sections)
export const MemerSplitCard: React.FC<{
    title: string;
    description: string;
    buttonText?: string;
    buttonVariant?: 'primary' | 'secondary' | 'security' | 'danger';
    onButtonClick?: () => void;
    visualContent: React.ReactNode;
    imagePosition?: 'left' | 'right';
    className?: string;
}> = ({
    title,
    description,
    buttonText,
    buttonVariant = 'primary',
    onButtonClick,
    visualContent,
    imagePosition = 'right',
    className
}) => (
        <div className={cn(
            "grid grid-cols-1 md:grid-cols-2 gap-8 items-center",
            className
        )}>
            {/* Content Section */}
            <div className={cn(
                "space-y-6",
                imagePosition === 'left' && "md:order-2"
            )}>
                <MemerH3 className="text-memer-dark">
                    {title}
                </MemerH3>
                <MemerBody className="text-memer-medium leading-relaxed">
                    {description}
                </MemerBody>
                {buttonText && onButtonClick && (
                    <button
                        onClick={onButtonClick}
                        className={cn(
                            "px-6 py-3 rounded-memer-button font-semibold transition-all duration-300",
                            buttonVariant === 'primary' && "bg-memer-gold text-memer-dark hover:bg-memer-gold-dark",
                            buttonVariant === 'secondary' && "bg-memer-green text-white hover:bg-green-600",
                            buttonVariant === 'security' && "bg-memer-green text-white hover:bg-green-600",
                            buttonVariant === 'danger' && "bg-red-600 text-white hover:bg-red-700"
                        )}
                    >
                        {buttonText}
                    </button>
                )}
            </div>

            {/* Visual Section */}
            <div className={cn(
                imagePosition === 'left' && "md:order-1"
            )}>
                {visualContent}
            </div>
        </div>
    );

// Feature grid section (matches landing-ui core features)
export const MemerFeatureGrid: React.FC<{
    title: string;
    subtitle?: string;
    features: Array<{
        title: string;
        description: string;
        icon: React.ReactNode;
        iconColor?: 'gold' | 'green' | 'red' | 'blue';
    }>;
    backgroundColor?: 'light' | 'gold' | 'white';
    className?: string;
}> = ({ title, subtitle, features, backgroundColor = 'gold', className }) => (
    <div className={cn(
        "rounded-memer-card p-8 shadow-memer-card",
        backgroundColor === 'light' && "bg-memer-bg-light",
        backgroundColor === 'gold' && "bg-memer-gold-light",
        backgroundColor === 'white' && "bg-memer-bg-white",
        className
    )}>
        {/* Header */}
        <div className="text-center mb-8">
            <MemerH3 className="text-memer-dark mb-4">
                {title}
            </MemerH3>
            {subtitle && (
                <MemerBody className="text-memer-medium max-w-2xl mx-auto">
                    {subtitle}
                </MemerBody>
            )}
        </div>

        {/* Features Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {features.map((feature, index) => (
                <div key={index} className="text-center">
                    {/* Icon */}
                    <div className={cn(
                        "w-16 h-16 rounded-full flex items-center justify-center mx-auto mb-4 shadow-lg transition-all duration-300 hover:scale-110",
                        feature.iconColor === 'gold' && "bg-memer-gold text-memer-dark",
                        feature.iconColor === 'green' && "bg-memer-green text-white",
                        feature.iconColor === 'red' && "bg-red-500 text-white",
                        feature.iconColor === 'blue' && "bg-blue-500 text-white",
                        !feature.iconColor && "bg-memer-gold text-memer-dark"
                    )}>
                        <div className="text-2xl">
                            {feature.icon}
                        </div>
                    </div>

                    {/* Content */}
                    <h4 className="font-memer-serif text-lg font-bold text-memer-dark mb-2">
                        {feature.title}
                    </h4>
                    <p className="font-memer-sans text-memer-medium leading-relaxed text-sm">
                        {feature.description}
                    </p>
                </div>
            ))}
        </div>
    </div>
);
