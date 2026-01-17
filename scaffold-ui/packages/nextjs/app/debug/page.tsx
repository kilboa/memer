import { DebugContracts } from "./_components/DebugContracts";
import type { NextPage } from "next";
import { getMetadata } from "~~/utils/scaffold-eth/getMetadata";
import { getFeatureFlags } from "~~/utils/environment";

export const metadata = getMetadata({
    title: "Debug Contracts",
    description: "Debug your deployed 🏗 Scaffold-ETH 2 contracts in an easy way",
});

const Debug: NextPage = () => {
    const { showDebugInfo } = getFeatureFlags();

    // Redirect or show error if debug mode is disabled
    if (!showDebugInfo) {
        return (
            <div className="min-h-screen bg-memer-bg-light flex items-center justify-center">
                <div className="bg-memer-bg-white rounded-memer-card p-8 text-center shadow-memer-card max-w-md">
                    <h1 className="text-2xl font-bold mb-4 text-red-600">Access Denied</h1>
                    <p className="text-gray-600 mb-4">
                        Debug mode is disabled in this environment. This feature is only available in development.
                    </p>
                    <a
                        href="/"
                        className="inline-block bg-blue-500 text-white px-4 py-2 rounded hover:bg-blue-600 transition-colors"
                    >
                        Return to Dashboard
                    </a>
                </div>
            </div>
        );
    }

    return (
        <>
            <DebugContracts />
            <div className="text-center mt-8 bg-secondary p-10">
                <h1 className="text-4xl my-0">Debug Contracts</h1>
                <p className="text-neutral">
                    You can debug & interact with your deployed contracts here.
                    <br /> Check{" "}
                    <code className="italic bg-base-300 text-base font-bold [word-spacing:-0.5rem] px-1">
                        packages / nextjs / app / debug / page.tsx
                    </code>{" "}
                </p>
            </div>
        </>
    );
};

export default Debug;
