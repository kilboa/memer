"use client";

import Link from "next/link";
import { ArrowLeftIcon } from "@heroicons/react/24/outline";

/**
 * Back button for the block explorer
 */
export const BackButton = () => {
    return (
        <Link href="/blockexplorer" className="btn btn-sm btn-ghost flex items-center gap-1 mb-4">
            <ArrowLeftIcon className="h-4 w-4" />
            Back
        </Link>
    );
};
