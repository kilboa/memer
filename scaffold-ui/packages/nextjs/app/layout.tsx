import type { Viewport } from 'next';
import { Inter, Noto_Serif_SC } from 'next/font/google';
import { getMetadata } from "~/utils/scaffold-eth/getMetadata";
import { ScaffoldEthAppWithProviders } from "~/components/ScaffoldEthAppWithProviders";
import { ThemeProvider } from "~/components/ThemeProvider";
// import "@rainbow-me/rainbowkit/styles.css"; // Removed: Migrated to Reown AppKit
import "../styles/globals.css";
import "../styles/reown-overlay.css";

// Server component can export metadata
export const metadata = getMetadata({
    title: "MEMER 么么儿 App",
    description: "A philanthropic meme coin token holder dashboard on Base Layer 2 blockchain",
    imageRelativePath: "/Memer_with_children_hero.png",
});

// Viewport configuration for proper mobile scaling
export const viewport: Viewport = {
    width: 'device-width',
    initialScale: 1,
    viewportFit: 'cover',
};

const inter = Inter({
    subsets: ['latin'],
    variable: '--font-inter',
    display: 'swap',
});

const notoSerifSC = Noto_Serif_SC({
    subsets: ['latin'],
    weight: ['400', '700'],
    variable: '--font-noto-serif-sc',
    display: 'swap',
    preload: true,
});

export default function RootLayout({
    children,
}: {
    children: React.ReactNode;
}) {
    return (
        <html lang="en" className={`${inter.variable} ${notoSerifSC.variable}`} suppressHydrationWarning={true}>
            <head>
                <link rel="preconnect" href="https://fonts.googleapis.com" />
                <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
            </head>
            <body className="bg-memer-bg-light text-memer-dark font-sans">
                <ThemeProvider forcedTheme="light">
                    <ScaffoldEthAppWithProviders>
                        {children}
                    </ScaffoldEthAppWithProviders>
                </ThemeProvider>
            </body>
        </html>
    );
}
