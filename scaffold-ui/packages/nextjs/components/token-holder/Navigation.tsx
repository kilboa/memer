import Link from "next/link";
import { usePathname } from "next/navigation";
import { TokenAddressCopy } from "~~/components/TokenAddressCopy";

const Navigation = () => {
    const pathname = usePathname();

    const isActive = (path: string) => {
        return pathname === path;
    };

    const navItems = [
        { name: "💼 Overview", path: "/token-holder" },
        { name: "💱 Trading & Bridge", path: "/token-holder/trading" },
        { name: "🪜 Trading Tiers", path: "/token-holder/trading-tiers" },
        { name: "📈 Base Blockchain Explorer", path: "/token-holder/memer-analytics" },
        { name: "🔧 Dex & Market Tools", path: "/token-holder/advanced" },
        { name: "🔒 Trust, Vesting & Locking", path: "/token-holder/trust" },
        { name: "🛡️ Security & Transparency", path: "/token-holder/security" },
        { name: "🗳️ MEMER DAO", path: "/token-holder/dao" },
        { name: "❤️ Mutual Aid & Philanthropy", path: "/token-holder/charity" },
    ];

    return (
        <div className="sticky top-[64px] z-10 bg-base-100 shadow-md mb-8">
            {/* Mobile Menu */}
            <div className="lg:hidden p-2 flex items-center justify-between">
                <div className="dropdown">
                    <label tabIndex={0} className="btn btn-ghost flex items-center gap-2">
                        <svg xmlns="http://www.w3.org/2000/svg" className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M4 6h16M4 12h8m-8 6h16" />
                        </svg>
                        <span className="text-sm font-bold uppercase tracking-wider text-primary">Wallet Menu</span>
                    </label>
                    <ul tabIndex={0} className="menu menu-sm dropdown-content mt-3 z-[1] p-2 shadow bg-base-100 rounded-box w-52">
                        {navItems.map((item) => (
                            <li key={item.path}>
                                <Link
                                    href={item.path}
                                    className={isActive(item.path) ? "active" : ""}
                                >
                                    {item.name}
                                </Link>
                            </li>
                        ))}
                    </ul>
                </div>
                <TokenAddressCopy variant="mobile-compact" />
            </div>

            {/* Desktop Menu - Wrapped in flex container */}
            <div className="hidden lg:flex lg:flex-wrap lg:justify-center lg:items-center lg:gap-1 p-2">
                {navItems.map((item) => (
                    <Link
                        key={item.path}
                        href={item.path}
                        className={`px-3 py-2 rounded-md text-sm font-medium whitespace-nowrap ${isActive(item.path)
                            ? "bg-primary text-primary-content"
                            : "hover:bg-base-200"
                            }`}
                    >
                        {item.name}
                    </Link>
                ))}
            </div>
        </div>
    );
};

export default Navigation;
