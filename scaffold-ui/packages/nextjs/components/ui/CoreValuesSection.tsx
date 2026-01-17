"use client";

import React, { useState, useEffect, useRef } from "react";
import { cn } from "~/utils/cn";

const differentiationCards = [
    {
        number: "1",
        title: "Community-Powered Giving Platform",
        emoji: "🎯",
        subtitle: "Democratized Philanthropy with Automatic Matching",
        description: "In Phase 2, MEMER 么么儿 will operate a DAO-governed giving platform where token holders vote on verified charity recipients. $MEMER donations will be automatically matched from our treasury, doubling impact.",
        details: [
            "Community votes on charity recipients through the DAO",
            "Donate $MEMER tokens → MemerDonationMatch contract automatically matches donations",
            "Accept stablecoin donations for immediate utility",
            "100% transparent, on-chain impact tracking"
        ],
        result: "Viral community building meets verified social impact, creating a mutual aid network powered by meme culture."
    },
    {
        number: "2",
        title: "The Meme Coin Market is Vibrant",
        emoji: "📈",
        subtitle: "$6 Billion Daily Trading Volume Confirms Cultural Value",
        description: "Fad or not, Meme coins currently are a legitimate asset class capturing cultural movements and community value.",
        details: [
            "$6+ billion in daily trading volume globally in 2025",
            "Major exchanges now list leading meme coins",
            "Proven staying power: Dogecoin thriving for 11+ years",
            "Base ecosystem seeing record activity driven by meme tokens"
        ],
        result: "MEMER 么么儿 embraces the \"utility meme coin\" evolution with plans to harness this massive cultural and financial energy for positive impact."
    },
    {
        number: "3",
        title: "Built for Sustainability",
        emoji: "🌱",
        subtitle: "Breaking the Meme Coin Death Spiral",
        description: "Most meme coins follow a predictable pattern: explosive growth → hype fades → price crashes → project dies a slow asymptotic death. With $MEMER we believe we can break this cycle through regenerative economics.",
        details: [
            "Real Utility: Governance rights, donation matching",
            "Purpose-Driven Community: Rally around charitable impact, not just 'number go up'",
            "Regenerative Model: Incentives to do good reward community and fund charity",
            "Long-term Incentives: Tier progression rewards holding over speculation"
        ],
        result: "A community that grows stronger over time, not weaker."
    },
    {
        number: "4",
        title: "Trust-First Security",
        emoji: "🛡️",
        subtitle: "Industry-Leading Protection Against Rug Pulls",
        description: "MEMER 么么儿 eliminates the two biggest risks in meme coin investing: team token dumps and liquidity removal.",
        details: [
            "Team Token Security: 15% total allocation (10% team + 5% contributors) locked in vesting contract",
            "3-month pure cliff → zero team tokens accessible at launch",
            "Discrete monthly releases → predictable, transparent unlock schedule",
            "Liquidity Protection: 100% LP tokens locked (not burned) for 5-8 months",
            "Phased unlock system → gradual release prevents sudden liquidity shocks"
        ],
        result: "Maximum security today, treasury flexibility tomorrow. No rug pulls, no team dumps."
    },
    {
        number: "5",
        title: "Built on ERC20 Standard",
        emoji: "⚙️",
        subtitle: "Battle-Tested Token Infrastructure",
        description: "$MEMER leverages the proven and widely adopted token standard in cryptocurrency.",
        details: [
            "ERC20 Token Standard → most widely adopted and thoroughly tested in crypto",
            "OpenZeppelin Contracts → audit-centric security frameworks from industry leaders",
            "Solidity on EVM → robust development environment with massive ecosystem",
            "Proven Architecture → built using security-first libraries with extensive audit history"
        ],
        result: "Maximum compatibility and security through industry-standard infrastructure."
    },
    {
        number: "6",
        title: "Powered by Base L2",
        emoji: "⚙️",
        subtitle: "Ethereum Security with Consumer Accessibility",
        description: "MEMER 么么儿 operates on Base L2, solving Ethereum's cost problem while maintaining its security.",
        details: [
            "Ethereum Security → inherits industry-leading security and decentralization",
            "Low Transaction Costs → makes micro-donations and frequent transactions viable",
            "Coinbase Integration → native access to 100+ million user ecosystem",
            "Future-Ready → positioned for direct Coinbase Wallet trading integration",
            "Base Meme Coin Success → Predecessors BRETT ($878M), DEGEN ($194M) and SKI ($279M) have formidable market caps"
        ],
        result: "Secured by Ethereum, empowered by Coinbase - institutional security with consumer accessibility."
    },
    {
        number: "7",
        title: "Clear Market Differentiation",
        emoji: "⚡",
        subtitle: "How MEMER 么么儿 Compares",
        description: "MEMER can stand apart from traditional meme coins through its utility - community-driven philanthropy. Coins like $FLOKI and DAOs like BIG GREEN DAO have paved the way, paying it forward. We follow in their footsteps with a focus on sustainable impact.",
        details: [
            "vs. Pure Speculation: 'Impact go up' mentality over 'Number go up'",
            "vs. Extractive Economics: Regenerative model that strengthens community",
            "vs. Charity Tokens: Peer-to-peer mutual aid with viral community culture",
            "vs. Anonymous Projects: Transparent team with clear vesting schedules"
        ],
        result: "The evolution beyond speculation into sustainable community impact."
    },
    {
        number: "8",
        title: "The Road Ahead",
        emoji: "🚀",
        subtitle: "We're Building Something Bigger",
        description: "MEMER 么么儿 isn't just launching a token—we're creating infrastructure for the future of community-driven philanthropy. We have a clear roadmap, but success depends on you.",
        details: [
            "Phase 1: Token launch with core trading features",
            "Phase 2: DAO activation and governance systems",
            "Phase 3: Full charity infrastructure and matching system",
            "Beyond: Global mutual aid network powered by viral culture"
        ],
        result: "Transform meme culture into a force for global mutual aid. Ready to be part of the evolution?"
    }
];

interface CoreValuesSectionProps {
    className?: string;
}

export const CoreValuesSection: React.FC<CoreValuesSectionProps> = ({ className }) => {
    const [currentSlide, setCurrentSlide] = useState(0);
    const [isPlaying, setIsPlaying] = useState(true);
    const [isPaused, setIsPaused] = useState(false);
    const intervalRef = useRef<NodeJS.Timeout | null>(null);

    // Auto-advance slides
    useEffect(() => {
        if (isPlaying && !isPaused) {
            intervalRef.current = setInterval(() => {
                setCurrentSlide((prev) => (prev + 1) % differentiationCards.length);
            }, 5000); // 5 seconds per slide
        } else {
            if (intervalRef.current) {
                clearInterval(intervalRef.current);
            }
        }

        return () => {
            if (intervalRef.current) {
                clearInterval(intervalRef.current);
            }
        };
    }, [isPlaying, isPaused]);

    const nextSlide = () => {
        setCurrentSlide((prev) => (prev + 1) % differentiationCards.length);
    };

    const prevSlide = () => {
        setCurrentSlide((prev) => (prev - 1 + differentiationCards.length) % differentiationCards.length);
    };

    const goToSlide = (index: number) => {
        setCurrentSlide(index);
    };

    const togglePlayPause = () => {
        setIsPlaying(!isPlaying);
    };

    const handleMouseEnter = () => {
        setIsPaused(true);
    };

    const handleMouseLeave = () => {
        setIsPaused(false);
    };

    return (
        <section className={cn("py-12 bg-memer-bg-light", className)}>
            <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
                {/* Section Title */}
                <div className="text-center mb-12">
                    <h2 className="font-memer-serif text-4xl font-bold text-memer-dark mb-4">
                        Why MEMER 么么儿 Stands Apart
                    </h2>
                    <div className="w-20 h-1 bg-gradient-to-r from-memer-gold to-memer-gold-hover mx-auto rounded-full mb-6"></div>
                    <p className="text-xl text-memer-medium max-w-3xl mx-auto leading-relaxed">
                        Most meme coins collapse because they're built for hype, not for longevity.
                        We're building MEMER 么么儿 differently through sustainable utility and community governance.
                    </p>
                </div>

                {/* Main Card Container */}
                <div
                    className="relative"
                    onMouseEnter={handleMouseEnter}
                    onMouseLeave={handleMouseLeave}
                >
                    {/* Card Display */}
                    <div className="bg-memer-bg-white rounded-memer-card shadow-memer-card border-2 border-memer-gold-light overflow-hidden">
                        {differentiationCards.map((card, index) => (
                            <div
                                key={index}
                                className={cn(
                                    "transition-all duration-500 ease-in-out",
                                    index === currentSlide ? "opacity-100 block" : "opacity-0 hidden"
                                )}
                            >
                                <div className="p-8 md:p-12">
                                    {/* Card Header */}
                                    <div className="flex items-center mb-6">
                                        <div className="flex items-center justify-center w-12 h-12 bg-memer-gold rounded-full text-memer-dark font-bold text-lg mr-4">
                                            {card.number}
                                        </div>
                                        <div className="text-4xl mr-4">
                                            {card.emoji}
                                        </div>
                                        <div className="flex-1">
                                            <h3 className="font-memer-serif text-2xl md:text-3xl font-bold text-memer-dark leading-tight">
                                                {card.title}
                                            </h3>
                                        </div>
                                    </div>

                                    {/* Subtitle */}
                                    <h4 className="text-xl font-semibold text-memer-gold mb-6">
                                        {card.subtitle}
                                    </h4>

                                    {/* Description */}
                                    <p className="text-lg text-memer-medium leading-relaxed mb-8">
                                        {card.description}
                                    </p>

                                    {/* Details List */}
                                    <div className="mb-8">
                                        <ul className="space-y-3">
                                            {card.details.map((detail, detailIndex) => (
                                                <li key={detailIndex} className="flex items-start">
                                                    <span className="text-memer-gold font-bold text-lg mr-3 mt-1">•</span>
                                                    <span className="text-memer-medium leading-relaxed">{detail}</span>
                                                </li>
                                            ))}
                                        </ul>
                                    </div>

                                    {/* Result */}
                                    <div className="border-l-4 border-memer-green pl-6 py-2 bg-memer-gold-light rounded-r-lg">
                                        <p className="text-lg font-semibold text-memer-green leading-relaxed">
                                            <strong>The Result:</strong> {card.result}
                                        </p>
                                    </div>
                                </div>
                            </div>
                        ))}
                    </div>

                    {/* Navigation Controls */}
                    <div className="flex justify-center items-center mt-8 space-x-6">
                        {/* Previous Button */}
                        <button
                            onClick={prevSlide}
                            className="flex items-center justify-center w-10 h-10 bg-memer-bg-white border-2 border-memer-gold rounded-full text-memer-gold hover:bg-memer-gold hover:text-memer-dark transition-all duration-300 shadow-lg hover:shadow-memer-gold"
                            aria-label="Previous slide"
                        >
                            <svg className="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 19l-7-7 7-7" />
                            </svg>
                        </button>

                        {/* Dot Indicators */}
                        <div className="flex space-x-3">
                            {differentiationCards.map((_, index) => (
                                <button
                                    key={index}
                                    onClick={() => goToSlide(index)}
                                    className={cn(
                                        "transition-all duration-300 rounded-full",
                                        index === currentSlide
                                            ? "w-8 h-3 bg-memer-gold"
                                            : "w-3 h-3 bg-gray-300 hover:bg-memer-gold-hover"
                                    )}
                                    aria-label={`Go to slide ${index + 1}`}
                                />
                            ))}
                        </div>

                        {/* Next Button */}
                        <button
                            onClick={nextSlide}
                            className="flex items-center justify-center w-10 h-10 bg-memer-bg-white border-2 border-memer-gold rounded-full text-memer-gold hover:bg-memer-gold hover:text-memer-dark transition-all duration-300 shadow-lg hover:shadow-memer-gold"
                            aria-label="Next slide"
                        >
                            <svg className="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                            </svg>
                        </button>

                        {/* Play/Pause Button */}
                        <button
                            onClick={togglePlayPause}
                            className="flex items-center justify-center w-10 h-10 bg-memer-green rounded-full text-white hover:bg-memer-green-light transition-all duration-300 shadow-lg ml-4"
                            aria-label={isPlaying ? "Pause slideshow" : "Play slideshow"}
                        >
                            {isPlaying ? (
                                <svg className="w-5 h-5" fill="currentColor" viewBox="0 0 24 24">
                                    <path d="M6 4h4v16H6V4zm8 0h4v16h-4V4z" />
                                </svg>
                            ) : (
                                <svg className="w-5 h-5" fill="currentColor" viewBox="0 0 24 24">
                                    <path d="M8 5v14l11-7z" />
                                </svg>
                            )}
                        </button>
                    </div>

                    {/* Progress Indicator */}
                    <div className="mt-4 text-center">
                        <span className="text-sm text-memer-gray">
                            {currentSlide + 1} of {differentiationCards.length}
                        </span>
                    </div>
                </div>
            </div>
        </section>
    );
};

export default CoreValuesSection;
