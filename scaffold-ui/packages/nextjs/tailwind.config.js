/** @type {import('tailwindcss').Config} */
module.exports = {
    content: ["./app/**/*.{js,ts,jsx,tsx}", "./components/**/*.{js,ts,jsx,tsx}"],
    plugins: [require("daisyui")],
    darkMode: "class",
    theme: {
        extend: {
            colors: {
                // Existing DaisyUI colors
                "base-0": "oklch(var(--b0))",
                "base-100": "oklch(var(--b1))",
                "base-200": "oklch(var(--b2))",
                "base-300": "oklch(var(--b3))",
                "base-content": "oklch(var(--bc))",
                "primary": "oklch(var(--p))",
                "primary-content": "oklch(var(--pc))",
                "secondary": "oklch(var(--s))",
                "secondary-content": "oklch(var(--sc))",
                "accent": "oklch(var(--a))",
                "accent-content": "oklch(var(--ac))",
                "neutral": "oklch(var(--n))",
                "neutral-content": "oklch(var(--nc))",
                "info": "oklch(var(--in))",
                "info-content": "oklch(var(--inc))",
                "success": "oklch(var(--su))",
                "success-content": "oklch(var(--suc))",
                "warning": "oklch(var(--wa))",
                "warning-content": "oklch(var(--wac))",
                "error": "oklch(var(--er))",
                "error-content": "oklch(var(--erc))",

                // MEMER Brand Extensions
                "memer": {
                    "gold": "#D4AF37",
                    "gold-hover": "#FFB800",
                    "gold-dark": "#C19B2C",
                    "gold-light": "#FFF8E7",
                    "green": "#2E7D32",
                    "green-light": "#4caf50",
                    "dark": "#1A1A1A",
                    "medium": "#4A4A4A",
                    "light": "#6B6B6B",
                    "gray": "#666666",
                    "bg-light": "#FAFAFA",
                    "bg-white": "#FFFFFF",
                },

                // Semantic Color Aliases
                "brand-primary": "#D4AF37",
                "brand-secondary": "#2E7D32",
                "brand-accent": "#FFB800",
                "brand-text": "#1A1A1A",
                "brand-text-light": "#6B6B6B",
                "brand-bg": "#FAFAFA",
            },

            // MEMER Typography Extensions
            fontFamily: {
                "memer-serif": ['var(--font-noto-serif-sc)', '"Noto Serif SC"', '"Times New Roman"', 'Times', 'serif'],
                "memer-sans": ['var(--font-inter)', '"Roboto"', '"Helvetica Neue"', '"Arial"', 'sans-serif'],
                "sans": ['var(--font-inter)', '"Roboto"', '"Helvetica Neue"', '"Arial"', 'sans-serif'],
                "serif": ['var(--font-noto-serif-sc)', '"Noto Serif SC"', '"Times New Roman"', 'Times', 'serif'],
            },

            // MEMER Spacing System (matches landing-ui)
            spacing: {
                "memer-xs": "8px",
                "memer-sm": "16px",
                "memer-md": "24px",
                "memer-lg": "30px",
                "memer-xl": "40px",
            },

            // MEMER Border Radius System
            borderRadius: {
                "memer-card": "16px",
                "memer-button": "8px",
                "memer-input": "12px",
            },

            // MEMER Box Shadow System
            boxShadow: {
                "memer-card": "0 4px 12px rgba(0, 0, 0, 0.08)",
                "memer-card-hover": "0 12px 32px rgba(0, 0, 0, 0.15)",
                "memer-gold": "0 12px 20px -10px rgba(212, 175, 55, 0.28), 0 4px 20px 0px rgba(0, 0, 0, 0.12), 0 7px 8px -5px rgba(212, 175, 55, 0.2)",
            },

            // MEMER Animation System
            animation: {
                "memer-slide-in": "slideInUnderline 1s ease-out 0.5s both",
                "memer-deal-card": "dealCard 0.8s cubic-bezier(0.25, 0.46, 0.45, 0.94) forwards",
            },

            keyframes: {
                slideInUnderline: {
                    '0%': { width: '0', left: '50%', transform: 'translateX(-50%)' },
                    '100%': { width: '80px', left: '50%', transform: 'translateX(-50%)' },
                },
                dealCard: {
                    '0%': {
                        opacity: '0',
                        transform: 'translateX(-50vw) translateY(-20px) rotate(-15deg) scale(0.8)'
                    },
                    '60%': {
                        opacity: '1',
                        transform: 'translateX(10px) translateY(-5px) rotate(2deg) scale(1.05)'
                    },
                    '100%': {
                        opacity: '1',
                        transform: 'translateX(0) translateY(0) rotate(0deg) scale(1)'
                    },
                },
            },
        },
    },
    daisyui: {
        themes: [
            {
                light: {
                    // MEMER Brand Colors
                    "primary": "#D4AF37",           // MEMER Gold
                    "primary-content": "#1A1A1A",   // Dark text on gold
                    "secondary": "#2E7D32",         // MEMER Green (charity theme)
                    "secondary-content": "#ffffff",
                    "accent": "#FFB800",            // Gold hover state
                    "accent-content": "#1A1A1A",
                    "neutral": "#6B6B6B",           // MEMER body text
                    "neutral-content": "#ffffff",

                    // MEMER Background System
                    "base-100": "#FFFFFF",          // Card backgrounds
                    "base-200": "#FAFAFA",          // Section backgrounds  
                    "base-300": "#FFF8E7",          // Gold-tinted backgrounds
                    "base-content": "#1A1A1A",      // Primary text

                    // MEMER Status Colors
                    "info": "#D4AF37",              // Use gold for info
                    "info-content": "#1A1A1A",
                    "success": "#2E7D32",           // MEMER green
                    "success-content": "#ffffff",
                    "warning": "#FFB800",           // Gold warning
                    "warning-content": "#1A1A1A",
                    "error": "#ef4444",             // Keep standard red
                    "error-content": "#ffffff",
                },
                dark: {
                    // MEMER Dark Theme (Optional)
                    "primary": "#FFB800",           // Brighter gold for dark
                    "primary-content": "#1A1A1A",
                    "secondary": "#4caf50",         // Brighter green
                    "secondary-content": "#1A1A1A",
                    "accent": "#D4AF37",            // Standard gold
                    "accent-content": "#1A1A1A",
                    "neutral": "#9ca3af",
                    "neutral-content": "#1A1A1A",

                    "base-100": "#1f2937",          // Dark card backgrounds
                    "base-200": "#111827",          // Dark section backgrounds
                    "base-300": "#0f172a",          // Darker backgrounds
                    "base-content": "#f9fafb",      // Light text on dark

                    "info": "#FFB800",
                    "info-content": "#1A1A1A",
                    "success": "#4caf50",
                    "success-content": "#1A1A1A",
                    "warning": "#fbbf24",
                    "warning-content": "#1A1A1A",
                    "error": "#f87171",
                    "error-content": "#ffffff",
                },
            },
        ],
    },
};
