"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";

/**
 * Block Explorer page - DEPRECATED
 * Redirects to the new MEMER Analytics page
 */
export default function BlockExplorer() {
    const router = useRouter();

    useEffect(() => {
        // Redirect to new analytics page
        router.push("/token-holder/memer-analytics");
    }, [router]);

    return (
        <div className="container mx-auto my-10 text-center">
            <h1 className="text-4xl font-bold mb-8">Redirecting...</h1>
            <p className="text-lg mb-4">
                The Block Explorer has been moved to the MEMER Analytics page.
            </p>
            <p className="text-sm text-gray-600">
                If you are not redirected automatically,{" "}
                <a href="/token-holder/memer-analytics" className="text-blue-600 hover:underline">
                    click here
                </a>
                .
            </p>
        </div>
    );
}
