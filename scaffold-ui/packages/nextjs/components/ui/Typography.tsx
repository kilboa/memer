import React from 'react';
import { cn } from '~/utils/cn';

interface TypographyProps {
    children: React.ReactNode;
    className?: string;
    style?: React.CSSProperties;
}

// MEMER Heading Components
export const MemerH1: React.FC<TypographyProps> = ({ children, className, style }) => (
    <h1
        className={cn(
            "font-memer-serif text-4xl md:text-5xl lg:text-6xl font-bold text-memer-dark leading-tight mb-6",
            className
        )}
        style={{ fontFamily: 'var(--font-noto-serif-sc), "Noto Serif SC", "Times New Roman", Times, serif', ...style }}
    >
        {children}
    </h1>
);

export const MemerH2: React.FC<TypographyProps> = ({ children, className, style }) => (
    <h2
        className={cn(
            "font-memer-serif text-3xl md:text-4xl lg:text-5xl font-bold text-memer-dark leading-tight mb-5",
            className
        )}
        style={{ fontFamily: 'var(--font-noto-serif-sc), "Noto Serif SC", "Times New Roman", Times, serif', ...style }}
    >
        {children}
    </h2>
);

export const MemerH3: React.FC<TypographyProps> = ({ children, className }) => (
    <h3 className={cn(
        "font-memer-serif text-2xl md:text-3xl font-bold text-memer-dark leading-tight mb-4",
        className
    )}>
        {children}
    </h3>
);

export const MemerH4: React.FC<TypographyProps> = ({ children, className }) => (
    <h4 className={cn(
        "font-memer-serif text-xl md:text-2xl font-bold text-memer-dark leading-tight mb-3",
        className
    )}>
        {children}
    </h4>
);

// MEMER Body Text Components
export const MemerBodyLarge: React.FC<TypographyProps> = ({ children, className }) => (
    <p className={cn(
        "font-memer-sans text-lg md:text-xl text-memer-light leading-relaxed mb-4",
        className
    )}>
        {children}
    </p>
);

export const MemerBody: React.FC<TypographyProps> = ({ children, className }) => (
    <p className={cn(
        "font-memer-sans text-base text-memer-light leading-relaxed mb-4",
        className
    )}>
        {children}
    </p>
);

export const MemerBodySmall: React.FC<TypographyProps> = ({ children, className }) => (
    <p className={cn(
        "font-memer-sans text-sm text-memer-gray leading-relaxed mb-3",
        className
    )}>
        {children}
    </p>
);

// MEMER Accent Components
export const MemerAccentLine: React.FC<{ className?: string }> = ({ className }) => (
    <div className={cn(
        "w-20 h-1 bg-gradient-to-r from-memer-gold via-memer-gold-hover to-memer-gold rounded-full mx-auto mb-6",
        className
    )} />
);

export const MemerGoldText: React.FC<TypographyProps> = ({ children, className }) => (
    <span className={cn("text-memer-gold font-semibold", className)}>
        {children}
    </span>
);
