import React from "react";
import { MemerCard, MemerCardBody } from "./MemerCard";
import { cn } from "~~/utils/cn";

interface MemerLoadingCardProps {
    title?: string;
    className?: string;
}

export const MemerLoadingCard: React.FC<MemerLoadingCardProps> = ({
    title = "Loading...",
    className
}) => (
    <MemerCard className={cn("animate-pulse", className)} hover={false}>
        <MemerCardBody>
            <div className="text-center space-y-4">
                <div className="w-12 h-12 bg-memer-gold bg-opacity-20 rounded-full mx-auto animate-spin flex items-center justify-center">
                    <div className="w-6 h-6 border-2 border-memer-gold border-t-transparent rounded-full animate-spin"></div>
                </div>
                <div className="space-y-2">
                    <div className="h-4 bg-gray-200 rounded w-3/4 mx-auto"></div>
                    <div className="h-6 bg-gray-200 rounded w-1/2 mx-auto"></div>
                    <div className="h-3 bg-gray-200 rounded w-2/3 mx-auto"></div>
                </div>
                <p className="text-sm text-memer-gray">{title}</p>
            </div>
        </MemerCardBody>
    </MemerCard>
);

interface MemerErrorCardProps {
    title: string;
    message: string;
    onRetry?: () => void;
    className?: string;
}

export const MemerErrorCard: React.FC<MemerErrorCardProps> = ({
    title,
    message,
    onRetry,
    className
}) => (
    <MemerCard className={cn("border-red-200 bg-red-50", className)} hover={false}>
        <MemerCardBody>
            <div className="text-center space-y-4">
                <div className="w-12 h-12 bg-red-100 rounded-full mx-auto flex items-center justify-center">
                    <svg className="w-6 h-6 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                </div>
                <div>
                    <h3 className="font-semibold text-red-800 mb-2">{title}</h3>
                    <p className="text-sm text-red-600 mb-4">{message}</p>
                    {onRetry && (
                        <button
                            onClick={onRetry}
                            className="px-4 py-2 bg-red-500 text-white rounded-lg hover:bg-red-600 transition-colors text-sm"
                        >
                            Try Again
                        </button>
                    )}
                </div>
            </div>
        </MemerCardBody>
    </MemerCard>
);

interface MemerConnectPromptProps {
    message: string;
    feature: string;
    className?: string;
}

export const MemerConnectPrompt: React.FC<MemerConnectPromptProps> = ({
    message,
    feature,
    className
}) => (
    <MemerCard className={cn("border-memer-gold border-dashed bg-memer-gold bg-opacity-5", className)} hover={false}>
        <MemerCardBody>
            <div className="text-center space-y-4">
                <div className="w-12 h-12 bg-memer-gold bg-opacity-20 rounded-full mx-auto flex items-center justify-center">
                    <svg className="w-6 h-6 text-memer-gold" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M13 10V3L4 14h7v7l9-11h-7z" />
                    </svg>
                </div>
                <div>
                    <h3 className="font-semibold text-memer-dark mb-2">Connect Wallet</h3>
                    <p className="text-sm text-memer-gray mb-2">{message}</p>
                    <p className="text-xs text-memer-gold font-medium">Feature: {feature}</p>
                </div>
            </div>
        </MemerCardBody>
    </MemerCard>
);
