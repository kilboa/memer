"use client";

import { useEffect, useState } from "react";
import { ScaffoldEthAppWithProviders } from "~/components/ScaffoldEthAppWithProviders";
import { ThemeProvider } from "~/components/ThemeProvider";

export default function ClientLayout({
    children,
}: {
    children: React.ReactNode;
}) {
    const [mounted, setMounted] = useState(false);

    useEffect(() => {
        setMounted(true);
    }, []);

    return (
        <>
            {mounted ? (
                <ThemeProvider forcedTheme="light">
                    <ScaffoldEthAppWithProviders>
                        {children}
                    </ScaffoldEthAppWithProviders>
                </ThemeProvider>
            ) : null}
        </>
    );
}
