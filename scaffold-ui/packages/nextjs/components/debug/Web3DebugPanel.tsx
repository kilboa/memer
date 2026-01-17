"use client";

import { useEffect, useMemo, useState } from "react";
import { useAccount, useChainId, useConnect, useConnections } from "wagmi";
import { isIOSDevice, isMobileDevice, isWalletAppBrowser } from "~~/utils/mobileDetection";

type DebugEvent = {
    t: string;
    type: string;
    detail?: any;
};

const W3M_EVENT_TYPES = [
    "w3m:open",
    "w3m:close",
    "w3m:connecting",
    "w3m:connected",
    "w3m:error",
    // Some Web3Modal versions use these
    "w3m:disconnect",
    "w3m:account",
    "w3m:network",
] as const;

const nowTime = () => new Date().toISOString();

const safeJson = (value: any) => {
    try {
        const seen = new WeakSet();
        return JSON.stringify(
            value,
            (key, val) => {
                if (typeof val === "object" && val !== null) {
                    if (seen.has(val)) {
                        return "[Circular]";
                    }
                    seen.add(val);
                }
                // Skip functions
                if (typeof val === "function") {
                    return "[Function]";
                }
                return val;
            },
            2
        );
    } catch (e) {
        return `[Serialization error: ${String(e)}]`;
    }
};

const getWcStorageSnapshot = () => {
    if (typeof window === "undefined") return null;
    try {
        const keys = Object.keys(localStorage);
        const wcKeys = keys.filter(k => k.startsWith("wc@") || k.startsWith("W3M") || k.startsWith("wagmi"));
        const sample: Record<string, string> = {};
        wcKeys.slice(0, 50).forEach(k => {
            try {
                sample[k] = localStorage.getItem(k) ?? "";
            } catch {
                sample[k] = "<unreadable>";
            }
        });
        return {
            totalKeys: keys.length,
            wcKeysCount: wcKeys.length,
            wcKeys: wcKeys,
            sample,
        };
    } catch (e: any) {
        return { error: e?.message || String(e) };
    }
};

const getLocationSnapshot = () => {
    if (typeof window === "undefined") return null;
    return {
        href: window.location.href,
        origin: window.location.origin,
        pathname: window.location.pathname,
        search: window.location.search,
        hash: window.location.hash,
    };
};

export const Web3DebugPanel = () => {
    const [events, setEvents] = useState<DebugEvent[]>([]);
    const [open, setOpen] = useState(false);

    const enabled = useMemo(() => {
        if (typeof window === "undefined") return false;
        const params = new URLSearchParams(window.location.search);
        // Enable via ?debugWeb3=1 (recommended) or ?debug=1
        return params.get("debugWeb3") === "1" || params.get("debug") === "1";
    }, []);

    const platform = useMemo(
        () => ({
            isMobile: typeof window !== "undefined" ? isMobileDevice() : false,
            isIOS: typeof window !== "undefined" ? isIOSDevice() : false,
            isWalletBrowser: typeof window !== "undefined" ? isWalletAppBrowser() : false,
            userAgent: typeof window !== "undefined" ? navigator.userAgent : "server",
        }),
        [],
    );

    const appendEvent = (type: string, detail?: any) => {
        setEvents(prev => [{ t: nowTime(), type, detail }, ...prev].slice(0, 200));
    };

    useEffect(() => {
        if (!enabled) return;

        // Basic environment snapshot
        appendEvent("debug:enabled", {
            location: getLocationSnapshot(),
            platform,
            customElements: {
                w3mButtonDefined: typeof window !== "undefined" && customElements.get("w3m-button") ? true : false,
                w3mModalDefined: typeof window !== "undefined" && customElements.get("w3m-modal") ? true : false,
            },
        });

        // Capture runtime errors that iOS users can't easily see
        const onWindowError = (ev: any) => {
            appendEvent("window:error", {
                message: ev?.message,
                filename: ev?.filename,
                lineno: ev?.lineno,
                colno: ev?.colno,
                error: ev?.error ? String(ev.error) : undefined,
            });
        };

        const onUnhandledRejection = (ev: any) => {
            appendEvent("window:unhandledrejection", {
                reason: ev?.reason ? (ev.reason?.message || String(ev.reason)) : undefined,
            });
        };

        window.addEventListener("error", onWindowError);
        window.addEventListener("unhandledrejection", onUnhandledRejection);

        // Web3Modal events: listen on BOTH window and document (some builds dispatch on document)
        const targets: Array<Window | Document> = [window, document];
        const handlers = new Map<string, (e?: any) => void>();

        W3M_EVENT_TYPES.forEach(type => {
            const handler = (e?: any) => appendEvent(type, e?.detail ?? e);
            handlers.set(type, handler);
            targets.forEach(t => t.addEventListener(type, handler as any));
        });

        // Track visibility changes (iOS app-switching)
        const onVisibility = () => {
            appendEvent("document:visibility", {
                visibilityState: document.visibilityState,
            });

            // When user comes back from wallet/keys flow, capture a snapshot automatically
            if (document.visibilityState === "visible") {
                setTimeout(() => {
                    appendEvent("debug:auto_return_snapshot", {
                        location: getLocationSnapshot(),
                        storage: getWcStorageSnapshot(),
                    });
                }, 500);
            }
        };
        document.addEventListener("visibilitychange", onVisibility);

        return () => {
            window.removeEventListener("error", onWindowError);
            window.removeEventListener("unhandledrejection", onUnhandledRejection);
            handlers.forEach((handler, type) => {
                targets.forEach(t => t.removeEventListener(type, handler as any));
            });
            document.removeEventListener("visibilitychange", onVisibility);
        };
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [enabled]);

    if (!enabled) return null;

    const storageSnapshot = getWcStorageSnapshot();
    const locationSnapshot = getLocationSnapshot();

    const chainId = useChainId();
    const account = useAccount();
    const connections = useConnections();
    const connect = useConnect();

    const copyAll = async () => {
        const payload = {
            capturedAt: nowTime(),
            location: locationSnapshot,
            platform,
            wagmi: {
                chainId,
                account: {
                    address: account.address,
                    status: account.status,
                    isConnected: account.isConnected,
                    isConnecting: account.isConnecting,
                    isDisconnected: account.isDisconnected,
                    isReconnecting: account.isReconnecting,
                },
                connections: connections.map(c => ({
                    accounts: c.accounts,
                    chainId: c.chainId,
                    connector: c.connector ? { id: c.connector.id, name: c.connector.name, type: c.connector.type } : null,
                })),
                connectors: connect.connectors?.map(c => ({ id: c.id, name: c.name, type: c.type })) ?? [],
            },
            storage: storageSnapshot,
            events,
        };
        try {
            await navigator.clipboard.writeText(JSON.stringify(payload, null, 2));
            appendEvent("debug:copied");
            // visible feedback on mobile
            alert("Copied debug JSON to clipboard");
        } catch (e: any) {
            appendEvent("debug:copy_failed", e?.message || String(e));
            alert("Copy failed: " + (e?.message || String(e)));
        }
    };

    const clearWcStorage = () => {
        if (typeof window === "undefined") return;
        try {
            const keys = Object.keys(localStorage);
            const wcKeys = keys.filter(k => k.startsWith("wc@") || k.startsWith("W3M") || k.startsWith("wagmi"));
            wcKeys.forEach(k => localStorage.removeItem(k));
            appendEvent("debug:storage_cleared", { removed: wcKeys.length });
        } catch (e: any) {
            appendEvent("debug:storage_clear_failed", e?.message || String(e));
        }
    };

    const refreshSnapshot = () => {
        appendEvent("debug:refresh", {
            location: getLocationSnapshot(),
            wagmi: {
                chainId,
                account,
                connections,
                connectors: connect.connectors?.map(c => ({ id: c.id, name: c.name, type: c.type })) ?? [],
                status: connect.status,
                error: connect.error ? (connect.error.message || String(connect.error)) : null,
            },
            storage: getWcStorageSnapshot(),
            customElements: {
                w3mButtonDefined: typeof window !== "undefined" && customElements.get("w3m-button") ? true : false,
                w3mModalDefined: typeof window !== "undefined" && customElements.get("w3m-modal") ? true : false,
            },
        });

        try {
            document.documentElement.setAttribute("data-web3-debug-last-refresh", nowTime());
        } catch {
            // ignore
        }

        alert("Refreshed snapshot");
    };

    return (
        <div
            style={{
                position: "fixed",
                bottom: 12,
                left: 12,
                zIndex: 99999,
                fontFamily: "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, 'Liberation Mono', 'Courier New', monospace",
            }}
        >
            <button
                type="button"
                onClick={() => setOpen(v => !v)}
                style={{
                    padding: "10px 12px",
                    borderRadius: 10,
                    border: "1px solid rgba(0,0,0,0.2)",
                    background: "rgba(255,255,255,0.95)",
                    color: "#111",
                    fontSize: 12,
                    boxShadow: "0 6px 18px rgba(0,0,0,0.15)",
                }}
            >
                Web3 Debug {open ? "▲" : "▼"}
            </button>

            {open ? (
                <div
                    style={{
                        marginTop: 8,
                        width: "min(92vw, 520px)",
                        maxHeight: "70vh",
                        overflow: "auto",
                        borderRadius: 12,
                        border: "1px solid rgba(0,0,0,0.2)",
                        background: "rgba(255,255,255,0.98)",
                        padding: 12,
                        boxShadow: "0 10px 28px rgba(0,0,0,0.2)",
                    }}
                >
                    <div style={{ display: "flex", gap: 8, flexWrap: "wrap", marginBottom: 10 }}>
                        <button type="button" onClick={copyAll} style={{ padding: "8px 10px", borderRadius: 10, border: "1px solid rgba(0,0,0,0.2)", background: "#111", color: "#fff", fontSize: 12 }}>
                            Copy debug JSON
                        </button>
                        <button
                            type="button"
                            onClick={async () => {
                                alert("Manual connect clicked");
                                try {
                                    const connectorsList = connect.connectors?.map(c => ({ id: c.id, name: c.name, type: c.type })) ?? [];
                                    appendEvent("debug:manual_connect", {
                                        availableConnectors: connectorsList,
                                        connectStatus: connect.status,
                                    });

                                    // Try WalletConnect first
                                    const primary = connect.connectors?.find(c => c.id === "walletConnect") ?? connect.connectors?.[0];
                                    if (!primary) {
                                        alert("No connectors available");
                                        return;
                                    }

                                    const timeoutMs = 12000;
                                    const timeout = new Promise((_, reject) =>
                                        setTimeout(() => reject(new Error(`connectAsync timed out after ${timeoutMs}ms`)), timeoutMs),
                                    );

                                    alert(`Trying connector: ${primary.name} (${primary.id})`);
                                    await Promise.race([connect.connectAsync({ connector: primary }), timeout]);

                                    appendEvent("debug:manual_connect_ok");
                                    alert("connectAsync resolved");
                                } catch (e: any) {
                                    appendEvent("debug:manual_connect_error", {
                                        message: e?.message || String(e),
                                        name: e?.name,
                                        stack: e?.stack,
                                        connectError: connect.error ? (connect.error.message || String(connect.error)) : null,
                                    });
                                    alert("connectAsync error: " + (e?.message || String(e)));
                                }
                            }}
                            style={{ padding: "8px 10px", borderRadius: 10, border: "1px solid rgba(0,0,0,0.2)", background: "#fff", color: "#111", fontSize: 12 }}
                        >
                            Manual connect (WalletConnect)
                        </button>
                        <button
                            type="button"
                            onClick={async () => {
                                alert("Manual Coinbase connect clicked");
                                try {
                                    const cb = connect.connectors?.find(c => c.id === "coinbaseWalletSDK");
                                    appendEvent("debug:manual_connect_coinbase", {
                                        chosenConnector: cb ? { id: cb.id, name: cb.name, type: cb.type } : null,
                                    });
                                    if (!cb) {
                                        alert("Coinbase connector not available");
                                        return;
                                    }

                                    const timeoutMs = 12000;
                                    const timeout = new Promise((_, reject) =>
                                        setTimeout(() => reject(new Error(`coinbase connectAsync timed out after ${timeoutMs}ms`)), timeoutMs),
                                    );

                                    alert(`Trying connector: ${cb.name} (${cb.id})`);
                                    await Promise.race([connect.connectAsync({ connector: cb }), timeout]);

                                    appendEvent("debug:manual_connect_coinbase_ok");
                                    alert("coinbase connectAsync resolved");

                                    // After returning from keys.coinbase.com, force a refresh snapshot
                                    setTimeout(() => {
                                        try {
                                            refreshSnapshot();
                                        } catch {
                                            // ignore
                                        }
                                    }, 1500);
                                } catch (e: any) {
                                    appendEvent("debug:manual_connect_coinbase_error", {
                                        message: e?.message || String(e),
                                        name: e?.name,
                                        stack: e?.stack,
                                        connectError: connect.error ? (connect.error.message || String(connect.error)) : null,
                                    });
                                    alert("coinbase connectAsync error: " + (e?.message || String(e)));
                                }
                            }}
                            style={{ padding: "8px 10px", borderRadius: 10, border: "1px solid rgba(0,0,0,0.2)", background: "#fff", color: "#111", fontSize: 12 }}
                        >
                            Manual connect (Coinbase)
                        </button>
                        <button type="button" onClick={refreshSnapshot} style={{ padding: "8px 10px", borderRadius: 10, border: "1px solid rgba(0,0,0,0.2)", background: "#fff", color: "#111", fontSize: 12 }}>
                            Refresh snapshot
                        </button>
                        <div style={{ fontSize: 11, opacity: 0.8, alignSelf: "center" }}>
                            last refresh: {typeof document !== "undefined" ? document.documentElement.getAttribute("data-web3-debug-last-refresh") : ""}
                        </div>
                        <button type="button" onClick={clearWcStorage} style={{ padding: "8px 10px", borderRadius: 10, border: "1px solid rgba(0,0,0,0.2)", background: "#fff", color: "#111", fontSize: 12 }}>
                            Clear WC storage
                        </button>
                    </div>

                    <div style={{ fontSize: 12, marginBottom: 10 }}>
                        <div><strong>Origin</strong>: {locationSnapshot?.origin}</div>
                        <div><strong>Path</strong>: {locationSnapshot?.pathname}</div>
                        <div><strong>iOS</strong>: {String(platform.isIOS)} | <strong>Mobile</strong>: {String(platform.isMobile)} | <strong>Wallet browser</strong>: {String(platform.isWalletBrowser)}</div>
                    </div>

                    <details open>
                        <summary style={{ cursor: "pointer", fontSize: 12, marginBottom: 6 }}>
                            Wagmi state
                        </summary>
                        <pre style={{ whiteSpace: "pre-wrap", fontSize: 11, background: "rgba(0,0,0,0.04)", padding: 10, borderRadius: 10 }}>
                            {safeJson({ chainId, account, connections })}
                        </pre>
                    </details>

                    <details open>
                        <summary style={{ cursor: "pointer", fontSize: 12, marginBottom: 6 }}>
                            Storage snapshot (wc@ / W3M / wagmi)
                        </summary>
                        <pre style={{ whiteSpace: "pre-wrap", fontSize: 11, background: "rgba(0,0,0,0.04)", padding: 10, borderRadius: 10 }}>
                            {safeJson(storageSnapshot)}
                        </pre>
                    </details>

                    <details open>
                        <summary style={{ cursor: "pointer", fontSize: 12, margin: "10px 0 6px" }}>
                            Live events (newest first)
                        </summary>
                        <pre style={{ whiteSpace: "pre-wrap", fontSize: 11, background: "rgba(0,0,0,0.04)", padding: 10, borderRadius: 10 }}>
                            {safeJson(events)}
                        </pre>
                    </details>

                    {platform.isIOS && !platform.isWalletBrowser ? (
                        <div style={{ marginTop: 10, fontSize: 12, padding: 10, borderRadius: 10, background: "rgba(255, 230, 0, 0.25)", border: "1px solid rgba(0,0,0,0.15)" }}>
                            <strong>iOS note:</strong> Deep linking from Safari can be flaky. The most reliable path is opening this site inside the wallet app’s in-app browser (MetaMask → Browser).
                        </div>
                    ) : null}
                </div>
            ) : null}
        </div>
    );
};
