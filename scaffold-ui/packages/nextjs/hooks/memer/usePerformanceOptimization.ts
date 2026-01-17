import React, { useCallback, useMemo, useRef } from "react";
import { useQueryClient } from "@tanstack/react-query";

// Performance monitoring hook
export function usePerformanceMonitor() {
    const performanceRef = useRef<{
        componentMounts: number;
        rerenders: number;
        lastRenderTime: number;
    }>({
        componentMounts: 0,
        rerenders: 0,
        lastRenderTime: Date.now(),
    });

    // Track component mounts
    const trackMount = useCallback(() => {
        performanceRef.current.componentMounts++;
        performanceRef.current.lastRenderTime = Date.now();
    }, []);

    // Track rerenders
    const trackRerender = useCallback(() => {
        performanceRef.current.rerenders++;
        performanceRef.current.lastRenderTime = Date.now();
    }, []);

    // Get performance metrics
    const getMetrics = useCallback(() => {
        return {
            ...performanceRef.current,
            timeSinceLastRender: Date.now() - performanceRef.current.lastRenderTime,
        };
    }, []);

    return {
        trackMount,
        trackRerender,
        getMetrics,
    };
}

// Debounced contract calls to prevent excessive requests
export function useDebounce<T>(value: T, delay: number): T {
    const [debouncedValue, setDebouncedValue] = React.useState<T>(value);

    React.useEffect(() => {
        const handler = setTimeout(() => {
            setDebouncedValue(value);
        }, delay);

        return () => {
            clearTimeout(handler);
        };
    }, [value, delay]);

    return debouncedValue;
}

// Optimized contract call batching
export function useContractCallBatching() {
    const batchRef = useRef<{
        calls: Array<() => Promise<any>>;
        timeout: NodeJS.Timeout | null;
    }>({
        calls: [],
        timeout: null,
    });

    const addToBatch = useCallback((call: () => Promise<any>) => {
        batchRef.current.calls.push(call);

        // Clear existing timeout
        if (batchRef.current.timeout) {
            clearTimeout(batchRef.current.timeout);
        }

        // Set new timeout to execute batch
        batchRef.current.timeout = setTimeout(async () => {
            const calls = [...batchRef.current.calls];
            batchRef.current.calls = [];

            try {
                // Execute all calls in parallel
                await Promise.allSettled(calls.map(call => call()));
            } catch (error) {
                console.error("Batch contract call error:", error);
            }
        }, 100); // 100ms batch window
    }, []);

    return { addToBatch };
}

// Smart cache invalidation
export function useSmartCacheInvalidation() {
    const queryClient = useQueryClient();

    const invalidateByPattern = useCallback((pattern: string) => {
        queryClient.invalidateQueries({
            predicate: (query) => {
                return query.queryKey.some(key =>
                    typeof key === 'string' && key.includes(pattern)
                );
            },
        });
    }, [queryClient]);

    const invalidateUserData = useCallback((address: string) => {
        const patterns = [
            'memerBalance',
            'tierInfo',
            'votingPower',
            'donationStats',
            'graduationProgress',
            'tierLimits',
            'daoProposals',
            'charityData',
            'vestingData',
            'trustData',
        ];

        patterns.forEach(pattern => {
            queryClient.invalidateQueries({
                queryKey: [pattern, address],
            });
        });
    }, [queryClient]);

    const prefetchUserData = useCallback(async (address: string) => {
        // Prefetch commonly used data
        const prefetchPromises = [
            queryClient.prefetchQuery({
                queryKey: ['memerBalance', address],
                staleTime: 30000, // 30 seconds
            }),
            queryClient.prefetchQuery({
                queryKey: ['tierInfo', address],
                staleTime: 60000, // 1 minute
            }),
        ];

        try {
            await Promise.allSettled(prefetchPromises);
        } catch (error) {
            console.warn("Prefetch failed:", error);
        }
    }, [queryClient]);

    return {
        invalidateByPattern,
        invalidateUserData,
        prefetchUserData,
    };
}

// Memory usage optimization
export function useMemoryOptimization() {
    const cleanupRef = useRef<Array<() => void>>([]);

    const addCleanup = useCallback((cleanup: () => void) => {
        cleanupRef.current.push(cleanup);
    }, []);

    const runCleanup = useCallback(() => {
        cleanupRef.current.forEach(cleanup => {
            try {
                cleanup();
            } catch (error) {
                console.warn("Cleanup error:", error);
            }
        });
        cleanupRef.current = [];
    }, []);

    // Auto cleanup on unmount
    React.useEffect(() => {
        return () => {
            runCleanup();
        };
    }, [runCleanup]);

    return {
        addCleanup,
        runCleanup,
    };
}

// Optimized re-render prevention
export function useStableCallback<T extends (...args: any[]) => any>(
    callback: T,
    deps: React.DependencyList
): T {
    const callbackRef = useRef<T>(callback);
    const depsRef = useRef(deps);

    // Update callback if dependencies changed
    if (!depsRef.current || deps.some((dep, i) => dep !== depsRef.current[i])) {
        callbackRef.current = callback;
        depsRef.current = deps;
    }

    return useCallback((...args: Parameters<T>) => {
        return callbackRef.current(...args);
    }, []) as T;
}

// Intersection observer for lazy loading
export function useIntersectionObserver(
    elementRef: React.RefObject<Element>,
    options: IntersectionObserverInit = {}
) {
    const [isIntersecting, setIsIntersecting] = React.useState(false);
    const [hasIntersected, setHasIntersected] = React.useState(false);

    React.useEffect(() => {
        const element = elementRef.current;
        if (!element) return;

        const observer = new IntersectionObserver(
            ([entry]) => {
                setIsIntersecting(entry.isIntersecting);
                if (entry.isIntersecting && !hasIntersected) {
                    setHasIntersected(true);
                }
            },
            {
                threshold: 0.1,
                ...options,
            }
        );

        observer.observe(element);

        return () => {
            observer.unobserve(element);
        };
    }, [elementRef, options, hasIntersected]);

    return { isIntersecting, hasIntersected };
}

// Bundle size optimization - lazy component loading
export function useLazyComponent<T extends React.ComponentType<any>>(
    importFn: () => Promise<{ default: T }>,
    fallback?: React.ComponentType
) {
    const [Component, setComponent] = React.useState<T | null>(null);
    const [loading, setLoading] = React.useState(false);
    const [error, setError] = React.useState<Error | null>(null);

    const loadComponent = useCallback(async () => {
        if (Component || loading) return;

        setLoading(true);
        setError(null);

        try {
            const module = await importFn();
            setComponent(() => module.default);
        } catch (err) {
            setError(err as Error);
        } finally {
            setLoading(false);
        }
    }, [Component, loading, importFn]);

    return {
        Component,
        loading,
        error,
        loadComponent,
        LazyComponent: Component || fallback || (() => null),
    };
}

// Network status optimization
export function useNetworkOptimization() {
    const [isOnline, setIsOnline] = React.useState(
        typeof navigator !== 'undefined' ? navigator.onLine : true
    );
    const [connectionType, setConnectionType] = React.useState<string>('unknown');

    React.useEffect(() => {
        const handleOnline = () => setIsOnline(true);
        const handleOffline = () => setIsOnline(false);

        window.addEventListener('online', handleOnline);
        window.addEventListener('offline', handleOffline);

        // Check connection type if available
        if ('connection' in navigator) {
            const connection = (navigator as any).connection;
            setConnectionType(connection.effectiveType || 'unknown');

            const handleConnectionChange = () => {
                setConnectionType(connection.effectiveType || 'unknown');
            };

            connection.addEventListener('change', handleConnectionChange);

            return () => {
                window.removeEventListener('online', handleOnline);
                window.removeEventListener('offline', handleOffline);
                connection.removeEventListener('change', handleConnectionChange);
            };
        }

        return () => {
            window.removeEventListener('online', handleOnline);
            window.removeEventListener('offline', handleOffline);
        };
    }, []);

    const isSlowConnection = useMemo(() => {
        return connectionType === 'slow-2g' || connectionType === '2g';
    }, [connectionType]);

    const shouldReduceRequests = useMemo(() => {
        return !isOnline || isSlowConnection;
    }, [isOnline, isSlowConnection]);

    return {
        isOnline,
        connectionType,
        isSlowConnection,
        shouldReduceRequests,
    };
}

// Performance-aware refresh intervals
export function useAdaptiveRefreshInterval(
    baseInterval: number,
    isVisible: boolean = true
) {
    const { shouldReduceRequests } = useNetworkOptimization();
    const [isTabVisible, setIsTabVisible] = React.useState(true);

    React.useEffect(() => {
        const handleVisibilityChange = () => {
            setIsTabVisible(!document.hidden);
        };

        document.addEventListener('visibilitychange', handleVisibilityChange);

        return () => {
            document.removeEventListener('visibilitychange', handleVisibilityChange);
        };
    }, []);

    const adaptiveInterval = useMemo(() => {
        let interval = baseInterval;

        // Increase interval if tab is not visible
        if (!isTabVisible) {
            interval *= 4; // 4x slower when tab is hidden
        }

        // Increase interval if component is not visible
        if (!isVisible) {
            interval *= 2; // 2x slower when component is not visible
        }

        // Increase interval on slow connections
        if (shouldReduceRequests) {
            interval *= 3; // 3x slower on slow connections
        }

        return Math.min(interval, 300000); // Max 5 minutes
    }, [baseInterval, isTabVisible, isVisible, shouldReduceRequests]);

    return adaptiveInterval;
}

// Global performance context
interface PerformanceContextType {
    isOptimizationEnabled: boolean;
    enableOptimization: () => void;
    disableOptimization: () => void;
    metrics: {
        totalComponents: number;
        totalRerenders: number;
        averageRenderTime: number;
    };
}

const PerformanceContext = React.createContext<PerformanceContextType | null>(null);

export function PerformanceProvider({ children }: { children: React.ReactNode }) {
    const [isOptimizationEnabled, setIsOptimizationEnabled] = React.useState(true);
    const metricsRef = useRef({
        totalComponents: 0,
        totalRerenders: 0,
        renderTimes: [] as number[],
    });

    const enableOptimization = useCallback(() => {
        setIsOptimizationEnabled(true);
    }, []);

    const disableOptimization = useCallback(() => {
        setIsOptimizationEnabled(false);
    }, []);

    const metrics = useMemo(() => {
        const { totalComponents, totalRerenders, renderTimes } = metricsRef.current;
        const averageRenderTime = renderTimes.length > 0
            ? renderTimes.reduce((a, b) => a + b, 0) / renderTimes.length
            : 0;

        return {
            totalComponents,
            totalRerenders,
            averageRenderTime,
        };
    }, []);

    const contextValue = useMemo(() => ({
        isOptimizationEnabled,
        enableOptimization,
        disableOptimization,
        metrics,
    }), [isOptimizationEnabled, enableOptimization, disableOptimization, metrics]);

    return React.createElement(
        PerformanceContext.Provider,
        { value: contextValue },
        children
    );
}

export function usePerformanceContext() {
    const context = React.useContext(PerformanceContext);
    if (!context) {
        throw new Error('usePerformanceContext must be used within a PerformanceProvider');
    }
    return context;
}
