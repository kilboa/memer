"use client";

import React, { useState, useEffect } from "react";
import { useVestingData, useBeneficiaryVesting } from "~~/hooks/memer/useVestingData";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

import { MemerCard, MemerCardBody, MemerCardHeader } from "../ui/MemerCard";
import { MemerH3 } from "../ui/Typography";

// Component to display a single beneficiary card
const BeneficiaryCard: React.FC<{ address: string; index: number }> = ({ address, index }) => {
    const { scheduleCount } = useBeneficiaryVesting(address);
    const { targetNetwork } = useTargetNetwork();
    const explorerUrl = targetNetwork.id === 8453 ? "https://basescan.org" : "https://basescan.org";

    // Shorten address for display
    const shortAddress = `${address.slice(0, 6)}...${address.slice(-4)}`;

    return (
        <div className="p-3 bg-gradient-to-r from-purple-50 to-pink-50 rounded-lg border border-purple-200">
            <div className="flex items-center justify-between mb-2">
                <div className="flex items-center space-x-2">
                    <span className="text-sm font-medium text-purple-800">#{index + 1}</span>
                    <span className="text-sm font-mono text-purple-700">{shortAddress}</span>
                </div>
                <span className="text-xs bg-purple-200 text-purple-800 px-2 py-1 rounded-full">
                    {scheduleCount} {scheduleCount === 1 ? "schedule" : "schedules"}
                </span>
            </div>
            <a
                href={`${explorerUrl}/address/${address}`}
                target="_blank"
                rel="noopener noreferrer"
                className="block text-xs text-purple-600 hover:text-purple-800 transition-colors"
            >
                View on Basescan →
            </a>
        </div>
    );
};

export const VestingSchedulePanel: React.FC = () => {
    const { data: vestingData, isLoading, error } = useVestingData();
    const [showAllBeneficiaries, setShowAllBeneficiaries] = useState(false);
    const [mounted, setMounted] = useState(false);

    useEffect(() => {
        setMounted(true);
    }, []);

    if (!mounted || isLoading) {
        return (
            <MemerCard className="h-full">
                <MemerCardBody>
                    <div className="text-center text-gray-600">Loading vesting data...</div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    if (error || !vestingData) {
        return (
            <MemerCard className="h-full border-yellow-200">
                <MemerCardHeader>
                    <MemerH3>🔒 Vesting Schedules</MemerH3>
                </MemerCardHeader>
                <MemerCardBody>
                    <div className="p-6 bg-yellow-50 rounded-lg border border-yellow-200 text-center">
                        <div className="text-4xl mb-3">⏳</div>
                        <div className="font-semibold text-yellow-800 mb-2">Contract Update Required</div>
                        <div className="text-sm text-yellow-700">
                            The vesting contract needs to be redeployed with new getter functions.
                            <br />
                            This panel will display live data once the upgrade is complete.
                        </div>
                    </div>
                </MemerCardBody>
            </MemerCard>
        );
    }

    const beneficiariesToShow = showAllBeneficiaries ? vestingData.beneficiaries : vestingData.beneficiaries.slice(0, 3);

    return (
        <MemerCard className="h-full">
            <MemerCardHeader>
                <MemerH3>🔒 Vesting Schedules</MemerH3>
            </MemerCardHeader>

            <MemerCardBody className="space-y-6">
                {/* Summary Metrics */}
                <div className="mb-6 grid grid-cols-2 gap-4">
                    <div className="p-4 bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg border border-blue-200">
                        <div className="text-center">
                            <div className="text-3xl font-bold text-blue-600 mb-1">{vestingData.totalSchedules}</div>
                            <div className="text-sm text-blue-800">Total Schedules</div>
                            <div className="text-xs text-blue-600 mt-1">{vestingData.totalBeneficiaries} beneficiaries</div>
                        </div>
                    </div>

                    <div className="p-4 bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg border border-green-200">
                        <div className="text-center">
                            <div className="text-3xl font-bold text-green-600 mb-1">
                                {parseFloat(vestingData.releasePercentage).toFixed(0)}%
                            </div>
                            <div className="text-sm text-green-800">Released</div>
                            <div className="text-xs text-green-600 mt-1">Of total vested</div>
                        </div>
                    </div>
                </div>

                {/* Progress Bar */}
                <div className="mb-6">
                    <h3 className="font-semibold text-gray-800 mb-3">📊 Vesting Progress</h3>
                    <div className="p-4 bg-gray-50 rounded-lg border border-gray-200">
                        <div className="flex justify-between items-center mb-2">
                            <span className="text-sm font-medium">Overall Release Progress</span>
                            <span className="text-sm text-blue-600">{vestingData.releasePercentage}%</span>
                        </div>
                        <div className="w-full bg-gray-200 rounded-full h-3 mb-2">
                            <div
                                className="bg-gradient-to-r from-blue-600 to-green-600 h-3 rounded-full transition-all duration-300"
                                style={{
                                    width: `${Math.min(parseFloat(vestingData.releasePercentage), 100)}%`,
                                }}
                            ></div>
                        </div>
                        <div className="grid grid-cols-3 gap-3 mt-3">
                            <div className="text-center p-2 bg-green-50 rounded">
                                <div className="text-xs text-green-700 mb-1">Released</div>
                                <div className="font-semibold text-green-800">{vestingData.totalReleasedFormatted}</div>
                            </div>
                            <div className="text-center p-2 bg-purple-50 rounded">
                                <div className="text-xs text-purple-700 mb-1">Remaining</div>
                                <div className="font-semibold text-purple-800">{vestingData.totalRemainingFormatted}</div>
                            </div>
                            <div className="text-center p-2 bg-blue-50 rounded">
                                <div className="text-xs text-blue-700 mb-1">Total</div>
                                <div className="font-semibold text-blue-800">{vestingData.totalVestedFormatted}</div>
                            </div>
                        </div>
                    </div>
                </div>

                {/* Beneficiaries Section */}
                {vestingData.beneficiaries.length > 0 && (
                    <div className="mb-6">
                        <h3 className="font-semibold text-gray-800 mb-3">👥 Vested Beneficiaries</h3>
                        <div className="grid grid-cols-1 gap-3 mb-3">
                            {beneficiariesToShow.map((address, index) => (
                                <BeneficiaryCard key={address} address={address} index={index} />
                            ))}
                        </div>

                        {vestingData.beneficiaries.length > 3 && (
                            <button
                                onClick={() => setShowAllBeneficiaries(!showAllBeneficiaries)}
                                className="w-full p-2 bg-purple-100 text-purple-800 rounded-lg hover:bg-purple-200 transition-colors text-sm font-medium"
                            >
                                {showAllBeneficiaries
                                    ? "Show Less"
                                    : `Show All ${vestingData.beneficiaries.length} Beneficiaries`}
                            </button>
                        )}
                    </div>
                )}

                {/* No Beneficiaries Message */}
                {vestingData.beneficiaries.length === 0 && (
                    <div className="p-6 bg-gray-50 rounded-lg border border-gray-200 text-center">
                        <div className="text-4xl mb-3">📭</div>
                        <div className="font-semibold text-gray-800 mb-2">No Vesting Schedules</div>
                        <div className="text-sm text-gray-600">No token vesting schedules have been created yet.</div>
                    </div>
                )}

                {/* Insights */}
                <div className="p-4 bg-gradient-to-r from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                    <h3 className="font-semibold text-indigo-800 mb-3">💡 Key Insights</h3>
                    <div className="space-y-2 text-sm text-indigo-700">
                        <div className="flex items-center">
                            <span className="mr-2">📈</span>
                            <span>
                                {vestingData.totalReleasedFormatted} MEMER released ({vestingData.releasePercentage}% of total)
                            </span>
                        </div>
                        <div className="flex items-center">
                            <span className="mr-2">🔒</span>
                            <span>{vestingData.totalRemainingFormatted} MEMER still locked</span>
                        </div>
                        <div className="flex items-center">
                            <span className="mr-2">📊</span>
                            <span>
                                Average {vestingData.averageVestingPerBeneficiary?.toLocaleString(undefined, { maximumFractionDigits: 0 }) || 0}{" "}
                                MEMER per beneficiary
                            </span>
                        </div>
                    </div>
                </div>
            </MemerCardBody>
        </MemerCard>
    );
};
