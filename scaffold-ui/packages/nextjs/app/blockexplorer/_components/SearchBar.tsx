"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { MagnifyingGlassIcon } from "@heroicons/react/24/outline";

/**
 * Search bar for the block explorer
 */
export const SearchBar = () => {
    const [searchInput, setSearchInput] = useState("");
    const router = useRouter();

    const handleSearch = (e: React.FormEvent) => {
        e.preventDefault();
        if (!searchInput) return;

        // Check if the search input is a valid address or transaction hash
        if (searchInput.startsWith("0x") && searchInput.length === 66) {
            // Transaction hash
            router.push(`/blockexplorer/transaction/${searchInput}`);
        } else if (searchInput.startsWith("0x") && searchInput.length === 42) {
            // Address
            router.push(`/blockexplorer/address/${searchInput}`);
        } else if (!isNaN(Number(searchInput))) {
            // Block number
            router.push(`/blockexplorer/block/${searchInput}`);
        } else {
            // Invalid input
            alert("Invalid search input. Please enter a valid address, transaction hash, or block number.");
        }
    };

    return (
        <form onSubmit={handleSearch} className="flex items-center mb-4">
            <div className="relative w-full">
                <div className="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                    <MagnifyingGlassIcon className="h-5 w-5 text-gray-400" />
                </div>
                <input
                    type="text"
                    className="input input-bordered w-full pl-10"
                    placeholder="Search by address, transaction hash, or block number"
                    value={searchInput}
                    onChange={(e) => setSearchInput(e.target.value)}
                />
            </div>
            <button type="submit" className="btn btn-primary ml-2">
                Search
            </button>
        </form>
    );
};
