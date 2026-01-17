"use client";

import React, { Component, ErrorInfo, ReactNode } from "react";
import { MemerCard, MemerCardHeader, MemerCardBody } from "./MemerCard";
import { MemerH3, MemerBody } from "./Typography";

interface Props {
    children: ReactNode;
    fallback?: ReactNode;
    onError?: (error: Error, errorInfo: ErrorInfo) => void;
}

interface State {
    hasError: boolean;
    error?: Error;
    errorInfo?: ErrorInfo;
}

export class MemerErrorBoundary extends Component<Props, State> {
    constructor(props: Props) {
        super(props);
        this.state = { hasError: false };
    }

    static getDerivedStateFromError(error: Error): State {
        return { hasError: true, error };
    }

    componentDidCatch(error: Error, errorInfo: ErrorInfo) {
        console.error("MemerErrorBoundary caught an error:", error, errorInfo);

        this.setState({
            error,
            errorInfo,
        });

        // Call optional error handler
        if (this.props.onError) {
            this.props.onError(error, errorInfo);
        }

        // In production, you might want to log this to an error reporting service
        if (process.env.NODE_ENV === "production") {
            // Example: logErrorToService(error, errorInfo);
        }
    }

    handleRetry = () => {
        this.setState({ hasError: false, error: undefined, errorInfo: undefined });
    };

    render() {
        if (this.state.hasError) {
            // Custom fallback UI
            if (this.props.fallback) {
                return this.props.fallback;
            }

            // Default error UI
            return (
                <MemerCard className="border-red-200 bg-red-50">
                    <MemerCardHeader>
                        <MemerH3>🚨 Something went wrong</MemerH3>
                    </MemerCardHeader>
                    <MemerCardBody className="space-y-4">
                        <MemerBody>
                            We encountered an unexpected error. This has been logged and our team will investigate.
                        </MemerBody>

                        <div className="p-3 bg-red-100 rounded-lg border border-red-200">
                            <div className="text-sm text-red-800 font-medium mb-2">Error Details:</div>
                            <div className="text-xs text-red-700 font-mono bg-red-50 p-2 rounded">
                                {this.state.error?.message || "Unknown error occurred"}
                            </div>
                        </div>

                        {process.env.NODE_ENV === "development" && this.state.errorInfo && (
                            <details className="p-3 bg-gray-100 rounded-lg border border-gray-200">
                                <summary className="text-sm font-medium text-gray-800 cursor-pointer">
                                    Stack Trace (Development Only)
                                </summary>
                                <pre className="text-xs text-gray-600 mt-2 overflow-auto">
                                    {this.state.error?.stack}
                                    {this.state.errorInfo.componentStack}
                                </pre>
                            </details>
                        )}

                        <div className="flex gap-3">
                            <button
                                onClick={this.handleRetry}
                                className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                            >
                                🔄 Try Again
                            </button>

                            <button
                                onClick={() => window.location.reload()}
                                className="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 transition-colors"
                            >
                                🔃 Reload Page
                            </button>
                        </div>

                        <div className="p-3 bg-blue-50 rounded-lg border border-blue-200">
                            <div className="text-sm text-blue-800">
                                <strong>💡 Troubleshooting Tips:</strong>
                                <ul className="mt-2 space-y-1 text-xs">
                                    <li>• Check your wallet connection</li>
                                    <li>• Ensure you're on the correct network</li>
                                    <li>• Try refreshing the page</li>
                                    <li>• Clear your browser cache if issues persist</li>
                                </ul>
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>
            );
        }

        return this.props.children;
    }
}

// Hook version for functional components
export function useErrorHandler() {
    const [error, setError] = React.useState<Error | null>(null);

    const resetError = React.useCallback(() => {
        setError(null);
    }, []);

    const handleError = React.useCallback((error: Error) => {
        console.error("Error caught by useErrorHandler:", error);
        setError(error);
    }, []);

    // Reset error when component unmounts
    React.useEffect(() => {
        return () => setError(null);
    }, []);

    return {
        error,
        resetError,
        handleError,
        hasError: error !== null,
    };
}

// Higher-order component for wrapping components with error boundary
export function withErrorBoundary<P extends object>(
    Component: React.ComponentType<P>,
    fallback?: ReactNode,
    onError?: (error: Error, errorInfo: ErrorInfo) => void
) {
    const WrappedComponent = (props: P) => (
        <MemerErrorBoundary fallback={fallback} onError={onError}>
            <Component {...props} />
        </MemerErrorBoundary>
    );

    WrappedComponent.displayName = `withErrorBoundary(${Component.displayName || Component.name})`;

    return WrappedComponent;
}

// Async error boundary for handling promise rejections
export function AsyncErrorBoundary({ children }: { children: ReactNode }) {
    const { handleError } = useErrorHandler();

    React.useEffect(() => {
        const handleUnhandledRejection = (event: PromiseRejectionEvent) => {
            console.error("Unhandled promise rejection:", event.reason);
            handleError(new Error(event.reason));
        };

        window.addEventListener("unhandledrejection", handleUnhandledRejection);

        return () => {
            window.removeEventListener("unhandledrejection", handleUnhandledRejection);
        };
    }, [handleError]);

    return <>{children}</>;
}
