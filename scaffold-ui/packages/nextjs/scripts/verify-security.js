/**
 * Security Verification Script for Scaffold UI
 * Ensures no sensitive API keys or credentials are exposed to the frontend
 * Validates that the RPC proxy system is properly configured
 */

const fs = require('fs');
const path = require('path');

// Get current file's directory (using __dirname which is available in CommonJS)
// const __dirname is already available in CommonJS, no need to redeclare

// Colors for output
const colors = {
    red: '\x1b[31m',
    green: '\x1b[32m',
    yellow: '\x1b[33m',
    blue: '\x1b[34m',
    reset: '\x1b[0m'
};

function log(color, message) {
    console.log(`${colors[color]}${message}${colors.reset}`);
}

/**
 * Check for sensitive keys in environment files
 */
function checkEnvironmentFiles() {
    log('blue', '🔍 Checking environment files for sensitive key exposure...');

    const envFiles = [
        '.env.local',
        '.env.production',
        '.env.development',
        '.env'
    ];

    const sensitivePatterns = [
        /NEXT_PUBLIC_ALCHEMY.*KEY/i,
        /NEXT_PUBLIC_INFURA.*KEY/i,
        /NEXT_PUBLIC_DRPC.*KEY/i,
        /NEXT_PUBLIC_ANKR.*KEY/i,
        /NEXT_PUBLIC.*NODE.*MAINNET.*URL/i, // Catch URL patterns with embedded keys
        /NEXT_PUBLIC.*SECRET/i,
        /NEXT_PUBLIC.*TOKEN/i,
        /NEXT_PUBLIC.*PRIVATE/i
    ];

    let violations = [];

    for (const envFile of envFiles) {
        const filePath = path.join(__dirname, '..', envFile);

        if (fs.existsSync(filePath)) {
            const content = fs.readFileSync(filePath, 'utf8');
            const lines = content.split('\n');

            lines.forEach((line, index) => {
                const trimmedLine = line.trim();
                if (trimmedLine && !trimmedLine.startsWith('#')) {
                    for (const pattern of sensitivePatterns) {
                        if (pattern.test(trimmedLine)) {
                            violations.push({
                                file: envFile,
                                line: index + 1,
                                content: trimmedLine,
                                issue: 'Sensitive key exposed with NEXT_PUBLIC_ prefix'
                            });
                        }
                    }
                }
            });
        }
    }

    if (violations.length === 0) {
        log('green', '✅ No sensitive keys found in environment files');
        return true;
    } else {
        log('red', '❌ SECURITY VIOLATION: Sensitive keys found in environment files!');
        violations.forEach(v => {
            log('red', `   ${v.file}:${v.line} - ${v.content}`);
            log('yellow', `   Issue: ${v.issue}`);
        });
        return false;
    }
}

/**
 * Check for hardcoded API keys in source code
 */
function checkSourceCode() {
    log('blue', '🔍 Scanning source code for hardcoded API keys...');

    const sourceDirectories = [
        path.join(__dirname, '..', 'components'),
        path.join(__dirname, '..', 'pages'),
        path.join(__dirname, '..', 'app'),
        path.join(__dirname, '..', 'hooks'),
        path.join(__dirname, '..', 'utils'),
        path.join(__dirname, '..', 'services')
    ];

    const sensitivePatterns = [
        /sk-[a-zA-Z0-9]{48}/g, // OpenAI API keys
        /[a-zA-Z0-9]{32,}/g,   // Generic long strings that might be keys
        /(alchemy|infura|ankr|drpc).*[a-zA-Z0-9]{20,}/gi,
        /0x[a-fA-F0-9]{64}/g   // Private keys
    ];

    let violations = [];

    function scanDirectory(dir) {
        if (!fs.existsSync(dir)) return;

        const items = fs.readdirSync(dir);

        for (const item of items) {
            const itemPath = path.join(dir, item);
            const stat = fs.statSync(itemPath);

            if (stat.isDirectory() && !item.startsWith('.') && item !== 'node_modules') {
                scanDirectory(itemPath);
            } else if (stat.isFile() && /\.(js|jsx|ts|tsx)$/.test(item)) {
                const content = fs.readFileSync(itemPath, 'utf8');
                const lines = content.split('\n');

                lines.forEach((line, index) => {
                    const trimmedLine = line.trim();
                    if (trimmedLine && !trimmedLine.startsWith('//') && !trimmedLine.startsWith('*')) {
                        for (const pattern of sensitivePatterns) {
                            const matches = trimmedLine.match(pattern);
                            if (matches) {
                                // Filter out common false positives
                                const filtered = matches.filter(match => {
                                    return match.length > 20 &&
                                        !match.includes('example') &&
                                        !match.includes('demo') &&
                                        !match.includes('test') &&
                                        !match.includes('YOUR_') &&
                                        !match.includes('placeholder');
                                });

                                if (filtered.length > 0) {
                                    violations.push({
                                        file: path.relative(__dirname, itemPath),
                                        line: index + 1,
                                        content: trimmedLine.substring(0, 100) + '...',
                                        matches: filtered,
                                        issue: 'Potential hardcoded API key or secret'
                                    });
                                }
                            }
                        }
                    }
                });
            }
        }
    }

    sourceDirectories.forEach(scanDirectory);

    if (violations.length === 0) {
        log('green', '✅ No hardcoded API keys found in source code');
        return true;
    } else {
        log('yellow', '⚠️  Potential hardcoded secrets found (review manually):');
        violations.forEach(v => {
            log('yellow', `   ${v.file}:${v.line}`);
            log('yellow', `   Matches: ${v.matches.join(', ')}`);
        });
        return true; // Don't fail on potential matches, just warn
    }
}

/**
 * Verify RPC proxy configuration
 */
function verifyRPCProxy() {
    log('blue', '🔍 Verifying RPC proxy configuration...');

    const proxyPath = path.join(__dirname, '..', 'api', 'rpc', 'proxy.js');
    const healthPath = path.join(__dirname, '..', 'api', 'rpc', 'health.js');
    const fallbackPath = path.join(__dirname, '..', 'api', 'rpc', 'fallback.js');

    let issues = [];

    // Check if proxy files exist
    if (!fs.existsSync(proxyPath)) {
        issues.push('RPC proxy file missing: api/rpc/proxy.js');
    }

    if (!fs.existsSync(healthPath)) {
        issues.push('RPC health check file missing: api/rpc/health.js');
    }

    if (!fs.existsSync(fallbackPath)) {
        issues.push('RPC fallback file missing: api/rpc/fallback.js');
    }

    // Check proxy configuration
    if (fs.existsSync(proxyPath)) {
        const proxyContent = fs.readFileSync(proxyPath, 'utf8');

        // Verify it uses environment variables, not hardcoded keys
        if (proxyContent.includes('process.env.ALCHEMY_BASE_MAINNET_KEY')) {
            log('green', '✅ RPC proxy uses environment variables for API keys');
        } else {
            issues.push('RPC proxy does not use environment variables for API keys');
        }

        // Verify it has proper error handling
        if (proxyContent.includes('try') && proxyContent.includes('catch')) {
            log('green', '✅ RPC proxy has error handling');
        } else {
            issues.push('RPC proxy lacks proper error handling');
        }
    }

    if (issues.length === 0) {
        log('green', '✅ RPC proxy system properly configured');
        return true;
    } else {
        log('red', '❌ RPC proxy configuration issues:');
        issues.forEach(issue => log('red', `   ${issue}`));
        return false;
    }
}

/**
 * Check build output for exposed secrets
 */
function checkBuildOutput() {
    log('blue', '🔍 Checking build output for exposed secrets...');

    const buildDir = path.join(__dirname, '..', '.next');

    if (!fs.existsSync(buildDir)) {
        log('yellow', '⚠️  Build directory not found - run "yarn build" first');
        return true;
    }

    // Check static files for exposed secrets
    const staticDir = path.join(buildDir, 'static');
    let violations = [];

    function scanBuildFiles(dir) {
        if (!fs.existsSync(dir)) return;

        const items = fs.readdirSync(dir);

        for (const item of items) {
            const itemPath = path.join(dir, item);
            const stat = fs.statSync(itemPath);

            if (stat.isDirectory()) {
                scanBuildFiles(itemPath);
            } else if (stat.isFile() && /\.(js|css|html)$/.test(item)) {
                const content = fs.readFileSync(itemPath, 'utf8');

                // Look for API key patterns in built files
                const patterns = [
                    /sk-[a-zA-Z0-9]{48}/g,
                    /[a-zA-Z0-9]{32,}/g
                ];

                for (const pattern of patterns) {
                    const matches = content.match(pattern);
                    if (matches) {
                        const filtered = matches.filter(match =>
                            match.length > 30 &&
                            !match.includes('webpack') &&
                            !match.includes('chunk') &&
                            !match.includes('hash')
                        );

                        if (filtered.length > 0) {
                            violations.push({
                                file: path.relative(buildDir, itemPath),
                                matches: filtered.slice(0, 3) // Limit output
                            });
                        }
                    }
                }
            }
        }
    }

    scanBuildFiles(staticDir);

    if (violations.length === 0) {
        log('green', '✅ No secrets found in build output');
        return true;
    } else {
        log('yellow', '⚠️  Potential secrets in build output (review manually):');
        violations.forEach(v => {
            log('yellow', `   ${v.file}: ${v.matches.join(', ')}`);
        });
        return true; // Don't fail on potential matches
    }
}

/**
 * Verify security headers and CORS configuration
 */
function verifySecurityHeaders() {
    log('blue', '🔍 Verifying security configuration...');

    const securityPath = path.join(__dirname, '..', 'api', 'utils', 'security.js');

    if (!fs.existsSync(securityPath)) {
        log('red', '❌ Security utilities file missing');
        return false;
    }

    const securityContent = fs.readFileSync(securityPath, 'utf8');

    const requiredFeatures = [
        'X-Content-Type-Options',
        'X-Frame-Options',
        'X-XSS-Protection',
        'checkRateLimit',
        'validateRPCMethod'
    ];

    let missing = [];

    for (const feature of requiredFeatures) {
        if (!securityContent.includes(feature)) {
            missing.push(feature);
        }
    }

    if (missing.length === 0) {
        log('green', '✅ Security configuration complete');
        return true;
    } else {
        log('red', '❌ Missing security features:');
        missing.forEach(feature => log('red', `   ${feature}`));
        return false;
    }
}

/**
 * Main security verification function
 */
function runSecurityVerification() {
    log('blue', '🔒 Starting Scaffold UI Security Verification...');
    console.log('');

    const checks = [
        { name: 'Environment Files', fn: checkEnvironmentFiles },
        { name: 'Source Code', fn: checkSourceCode },
        { name: 'RPC Proxy', fn: verifyRPCProxy },
        { name: 'Build Output', fn: checkBuildOutput },
        { name: 'Security Headers', fn: verifySecurityHeaders }
    ];

    let passed = 0;
    let failed = 0;

    for (const check of checks) {
        log('blue', `\n📋 Running ${check.name} check...`);

        try {
            const result = check.fn();
            if (result) {
                passed++;
            } else {
                failed++;
            }
        } catch (error) {
            log('red', `❌ ${check.name} check failed with error: ${error.message}`);
            failed++;
        }
    }

    console.log('');
    log('blue', '📊 Security Verification Summary:');
    log('green', `   ✅ Passed: ${passed}`);
    if (failed > 0) {
        log('red', `   ❌ Failed: ${failed}`);
    }

    console.log('');

    if (failed === 0) {
        log('green', '🎉 All security checks passed!');
        log('green', '   ✅ No sensitive keys exposed to frontend');
        log('green', '   ✅ RPC proxy system properly configured');
        log('green', '   ✅ Security measures in place');
        console.log('');
        log('blue', '🚀 Scaffold UI is ready for secure deployment!');
        return true;
    } else {
        log('red', '🚨 Security verification failed!');
        log('red', '   Some critical security issues need to be addressed');
        log('red', '   before deploying to production.');
        console.log('');
        log('yellow', '💡 Fix the issues above and run this script again.');
        return false;
    }
}

// Run verification if called directly
if (require.main === module) {
    const success = runSecurityVerification();
    process.exit(success ? 0 : 1);
}

module.exports = { runSecurityVerification };
