"use client";

import Navigation from "../../components/token-holder/Navigation";

export default function TokenHolderLayout({
    children,
}: {
    children: React.ReactNode;
}) {
    return (
        <div className="flex flex-col min-h-screen">
            <Navigation />
            <main className="flex-grow container mx-auto px-4">
                {children}
            </main>
        </div>
    );
}
