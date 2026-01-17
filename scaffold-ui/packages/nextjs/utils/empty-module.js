// Empty module stub for webpack NormalModuleReplacementPlugin
// Used to replace optional dependencies that aren't needed (e.g., Porto, Gemini connectors)

// Stub connector function
export function porto() {
    throw new Error('Porto connector not available in this build');
}

export function gemini() {
    throw new Error('Gemini connector not available in this build');
}

// Default export for CJS compatibility
module.exports = { porto, gemini };
module.exports.porto = porto;
module.exports.gemini = gemini;
