"use client";

import Link from "next/link";
import { MemerH1, MemerH2, MemerBody, MemerAccentLine } from "~/components/ui/Typography";
import { MemerButton } from "~/components/ui/MemerButton";
import { MemerFeatureCard, MemerTrustCard } from "~/components/ui/MemerCard";
import { CoreValuesSection } from "~/components/ui/CoreValuesSection";
import { getFeatureFlags } from "~/utils/environment";

export default function Home() {
    const { showDebugInfo } = getFeatureFlags();
    return (
        <div className="min-h-screen bg-memer-bg-light">
            {/* Hero Section with Full-Width Image */}
            <section className="relative min-h-[400px] lg:min-h-[350px] flex items-center overflow-hidden bg-gray-900">
                {/* Hero Image */}
                <div className="absolute inset-0">
                    <img
                        src="/Memer_with_children_hero.png"
                        alt="MEMER Panda with children"
                        className="w-full h-full object-cover"
                    />
                </div>

                {/* Gradient Overlay - darker on left for desktop, even gradient for mobile */}
                <div className="absolute inset-0 bg-gradient-to-r from-black/80 via-black/40 to-black/20 lg:from-black/75 lg:via-black/35 lg:to-transparent"></div>

                {/* Content Container */}
                <div className="relative z-10 w-full max-w-7xl mx-auto px-6 py-12 lg:py-16 lg:px-12">
                    {/* Text Content - Centered on mobile, left-aligned on desktop */}
                    <div className="max-w-2xl lg:max-w-xl text-center lg:text-left mx-auto lg:mx-0">
                        <h1
                            className="font-memer-serif text-white font-bold mb-6 text-4xl leading-snug lg:text-5xl lg:leading-tight drop-shadow-[0_2px_10px_rgba(0,0,0,0.9)]"
                            style={{ fontFamily: 'var(--font-noto-serif-sc), "Noto Serif SC", "Times New Roman", Times, serif' }}
                        >
                            MEMER 么么儿<br />
                            A Panda with Purpose
                        </h1>
                        <p className="font-memer-sans text-white text-lg leading-relaxed lg:text-xl drop-shadow-[0_2px_8px_rgba(0,0,0,0.8)]">
                            Manage your $MEMER tokens and participate in building global mutual aid networks through our comprehensive token holder dashboard.
                        </p>
                    </div>
                </div>
            </section>

            {/* Wallet Dashboard CTA Section */}
            <section className="py-12 bg-white border-b border-gray-200">
                <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
                    <div className="flex flex-col sm:flex-row gap-4 justify-center items-center mb-8">
                        <Link href="/token-holder">
                            <MemerButton variant="primary" size="lg">
                                💼 Access Your Wallet Dashboard
                            </MemerButton>
                        </Link>
                        {showDebugInfo && (
                            <Link href="/debug">
                                <MemerButton variant="outline" size="lg">
                                    🔧 Debug Contracts
                                </MemerButton>
                            </Link>
                        )}
                    </div>

                    {/* Dashboard Features Grid */}
                    <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
                        <Link href="/token-holder/trading">
                            <MemerButton variant="secondary" size="md" className="w-full h-auto py-3 px-4 text-left">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">💱</span>
                                    <span className="font-semibold text-sm">Trading & Bridge</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/trading-tiers">
                            <MemerButton variant="primary" size="md" className="w-full h-auto py-3 px-4 text-left">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">🪜</span>
                                    <span className="font-semibold text-sm">Trading Tiers</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/memer-analytics">
                            <MemerButton variant="primary" size="md" className="w-full h-auto py-3 px-4 text-left !bg-purple-600 hover:!bg-purple-700 !text-white">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">📈</span>
                                    <span className="font-semibold text-sm">Block Explorer</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/advanced">
                            <MemerButton variant="primary" size="md" className="w-full h-auto py-3 px-4 text-left !bg-blue-600 hover:!bg-blue-700 !text-white">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">🔧</span>
                                    <span className="font-semibold text-sm">Dex Tools & Analytics</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/trust">
                            <MemerButton variant="primary" size="md" className="w-full h-auto py-3 px-4 text-left !bg-orange-600 hover:!bg-orange-700 !text-white">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">🔒</span>
                                    <span className="font-semibold text-sm">Trust, Vesting & Locking</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/dao">
                            <MemerButton variant="primary" size="md" className="w-full h-auto py-3 px-4 text-left !bg-indigo-600 hover:!bg-indigo-700 !text-white">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">🗳️</span>
                                    <span className="font-semibold text-sm">MEMER DAO</span>
                                </div>
                            </MemerButton>
                        </Link>

                        <Link href="/token-holder/charity" className="sm:col-span-2 lg:col-span-1">
                            <MemerButton variant="danger" size="md" className="w-full h-auto py-3 px-4 text-left">
                                <div className="flex flex-col items-start">
                                    <span className="text-lg mb-1">❤️</span>
                                    <span className="font-semibold text-sm">Mutual Aid & Philanthropy</span>
                                </div>
                            </MemerButton>
                        </Link>
                    </div>
                </div>
            </section>

            {/* MEMER.world Promotion Section */}
            <section className="py-16 bg-gradient-to-r from-memer-gold-light to-memer-bg-light">
                <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
                    <div className="text-center mb-12">
                        <MemerH2 className="mb-4">
                            Discover the MEMER 么么儿 Story
                        </MemerH2>
                        <div className="w-20 h-1 bg-gradient-to-r from-memer-gold to-memer-gold-hover mx-auto rounded-full mb-6"></div>
                        <MemerBody className="max-w-3xl mx-auto text-lg">
                            Visit{" "}
                            <a
                                href="https://www.memer.world"
                                target="_blank"
                                rel="noopener noreferrer"
                                className="text-memer-gold hover:text-memer-gold-hover underline font-semibold"
                            >
                                MEMER.world
                            </a>{" "}
                            to explore our comprehensive ecosystem, learn about our mission,
                            and discover how we're building the future of community-driven philanthropy.
                        </MemerBody>
                    </div>

                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-10">
                        <MemerFeatureCard
                            icon="📖"
                            title="Learn Our Story"
                            description="Discover the origin and mission of MEMER 么么儿, from panda meme to global mutual aid network."
                        />
                        <MemerFeatureCard
                            icon="💰"
                            title="Explore Tokenomics"
                            description="Detailed token distribution, vesting schedules, and economic model designed for sustainability."
                        />
                        <MemerFeatureCard
                            icon="🗺️"
                            title="View Our Roadmap"
                            description="Development phases, upcoming features, and our vision for the future of charitable giving."
                        />
                        <MemerFeatureCard
                            icon="📚"
                            title="Access Documentation"
                            description="Technical docs, governance guides, and everything you need to participate in the ecosystem."
                        />
                    </div>

                    <div className="text-center">
                        <a
                            href="https://www.memer.world"
                            target="_blank"
                            rel="noopener noreferrer"
                            className="inline-block"
                        >
                            <MemerButton variant="primary" size="lg">
                                Visit MEMER.world
                                <svg className="w-4 h-4 ml-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14" />
                                </svg>
                            </MemerButton>
                        </a>
                    </div>
                </div>
            </section>

            {/* Core Values Section - Rotating Cards */}
            <CoreValuesSection />

            <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
                {/* Call to Action Section */}
                <div className="bg-memer-bg-white rounded-memer-card p-8 text-center shadow-memer-card">
                    <MemerH2 className="mb-4">
                        Ready to Get Started?
                    </MemerH2>
                    <MemerBody className="mb-8 max-w-2xl mx-auto">
                        Connect your wallet to access the full MEMER 么么儿 ecosystem. Explore all dashboard features,
                        participate in governance, and contribute to global mutual aid networks.
                    </MemerBody>

                    {/* Primary Dashboard Button */}
                    <div>
                        <Link href="/token-holder">
                            <MemerButton variant="primary" size="lg">
                                💼  Launch Dashboard
                            </MemerButton>
                        </Link>
                    </div>
                </div>
            </div>
        </div>
    );
}
