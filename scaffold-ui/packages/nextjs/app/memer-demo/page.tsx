"use client";

import React from 'react';
import { MemerH1, MemerH2, MemerH3, MemerBody, MemerBodyLarge, MemerAccentLine, MemerGoldText } from '~/components/ui/Typography';
import { MemerCard, MemerCardHeader, MemerCardBody, MemerStatsCard } from '~/components/ui/MemerCard';
import { MemerButton, MemerConnectButton, MemerActionButton } from '~/components/ui/MemerButton';

export default function MemerDemo() {
    return (
        <div className="min-h-screen bg-memer-bg-light">
            <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
                {/* Hero Section */}
                <div className="text-center mb-12">
                    <MemerH1>MEMER 么么儿 Component Demo</MemerH1>
                    <MemerAccentLine />
                    <MemerBodyLarge className="max-w-2xl mx-auto">
                        A showcase of the <MemerGoldText>MEMER brand styling system</MemerGoldText> for the scaffold-ui.
                        This demonstrates the consistent design language that matches our landing page.
                    </MemerBodyLarge>
                </div>

                {/* Typography Section */}
                <MemerCard className="mb-8">
                    <MemerCardHeader>
                        <MemerH2 className="mb-0">Typography System</MemerH2>
                    </MemerCardHeader>
                    <MemerCardBody>
                        <div className="space-y-6">
                            <div>
                                <MemerH3>Headings</MemerH3>
                                <MemerH1 className="mb-2">H1: Main Page Title</MemerH1>
                                <MemerH2 className="mb-2">H2: Section Heading</MemerH2>
                                <MemerH3 className="mb-2">H3: Subsection Heading</MemerH3>
                            </div>
                            <div>
                                <MemerH3>Body Text</MemerH3>
                                <MemerBodyLarge>Large body text for important descriptions and introductions.</MemerBodyLarge>
                                <MemerBody>Regular body text for general content and paragraphs.</MemerBody>
                                <MemerBody>
                                    Text with <MemerGoldText>gold highlights</MemerGoldText> for emphasis and branding.
                                </MemerBody>
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>

                {/* Button Variants */}
                <MemerCard className="mb-8">
                    <MemerCardHeader>
                        <MemerH2 className="mb-0">Button Components</MemerH2>
                    </MemerCardHeader>
                    <MemerCardBody>
                        <div className="space-y-6">
                            <div>
                                <MemerH3>Button Variants</MemerH3>
                                <div className="flex flex-wrap gap-4">
                                    <MemerButton variant="primary">Primary Button</MemerButton>
                                    <MemerButton variant="secondary">Secondary Button</MemerButton>
                                    <MemerButton variant="outline">Outline Button</MemerButton>
                                    <MemerButton variant="ghost">Ghost Button</MemerButton>
                                </div>
                            </div>
                            <div>
                                <MemerH3>Button Sizes</MemerH3>
                                <div className="flex flex-wrap items-center gap-4">
                                    <MemerButton size="sm">Small</MemerButton>
                                    <MemerButton size="md">Medium</MemerButton>
                                    <MemerButton size="lg">Large</MemerButton>
                                </div>
                            </div>
                            <div>
                                <MemerH3>Specialized Buttons</MemerH3>
                                <div className="flex flex-wrap gap-4">
                                    <MemerConnectButton
                                        isConnected={false}
                                        onConnect={() => console.log('Connect')}
                                        onDisconnect={() => console.log('Disconnect')}
                                    />
                                    <MemerConnectButton
                                        isConnected={true}
                                        onConnect={() => console.log('Connect')}
                                        onDisconnect={() => console.log('Disconnect')}
                                        address="0x1234...5678"
                                    />
                                </div>
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>

                {/* Stats Cards */}
                <div className="mb-8">
                    <MemerH2 className="text-center mb-6">Stats Card Components</MemerH2>
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
                        <MemerStatsCard
                            title="Total MEMER Supply"
                            value="1,000,000,000"
                            subtitle="MEMER tokens"
                            trend="neutral"
                        />
                        <MemerStatsCard
                            title="Active Holders"
                            value="12,345"
                            subtitle="Wallet addresses"
                            trend="up"
                        />
                        <MemerStatsCard
                            title="Charity Donations"
                            value="$67,890"
                            subtitle="Total donated"
                            trend="up"
                        />
                    </div>
                </div>

                {/* Card Variants */}
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
                    <MemerCard>
                        <MemerCardHeader>
                            <MemerH3 className="mb-0">Standard Card</MemerH3>
                        </MemerCardHeader>
                        <MemerCardBody>
                            <MemerBody>
                                This is a standard MEMER card with the signature gold accent line in the header.
                                It features the consistent spacing, shadows, and hover effects.
                            </MemerBody>
                            <MemerActionButton
                                action="Take Action"
                                onClick={() => console.log('Action clicked')}
                            />
                        </MemerCardBody>
                    </MemerCard>

                    <MemerCard goldBorder>
                        <MemerCardHeader>
                            <MemerH3 className="mb-0">Gold Border Card</MemerH3>
                        </MemerCardHeader>
                        <MemerCardBody>
                            <MemerBody>
                                This card variant features a <MemerGoldText>gold border</MemerGoldText> for
                                highlighting important content or featured sections.
                            </MemerBody>
                            <div className="flex gap-3">
                                <MemerButton variant="primary" size="sm">Primary</MemerButton>
                                <MemerButton variant="outline" size="sm">Secondary</MemerButton>
                            </div>
                        </MemerCardBody>
                    </MemerCard>
                </div>

                {/* Color Palette Display */}
                <MemerCard>
                    <MemerCardHeader>
                        <MemerH2 className="mb-0">MEMER Color Palette</MemerH2>
                    </MemerCardHeader>
                    <MemerCardBody>
                        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
                            <div className="text-center">
                                <div className="w-full h-16 bg-memer-gold rounded-lg mb-2"></div>
                                <MemerBody className="mb-0 text-sm">Gold Primary</MemerBody>
                            </div>
                            <div className="text-center">
                                <div className="w-full h-16 bg-memer-gold-hover rounded-lg mb-2"></div>
                                <MemerBody className="mb-0 text-sm">Gold Hover</MemerBody>
                            </div>
                            <div className="text-center">
                                <div className="w-full h-16 bg-memer-green rounded-lg mb-2"></div>
                                <MemerBody className="mb-0 text-sm">Green Secondary</MemerBody>
                            </div>
                            <div className="text-center">
                                <div className="w-full h-16 bg-memer-dark rounded-lg mb-2"></div>
                                <MemerBody className="mb-0 text-sm">Dark Text</MemerBody>
                            </div>
                        </div>
                    </MemerCardBody>
                </MemerCard>
            </div>
        </div>
    );
}
