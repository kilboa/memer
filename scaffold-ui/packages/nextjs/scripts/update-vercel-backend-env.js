/**
 * Script to update Vercel environment variables for Scaffold UI
 * This ensures sensitive API keys are stored in Vercel backend, not exposed to frontend
 * Follows the same security pattern as safe-ui-project
 */

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

// Get current file's directory (CommonJS)
const currentDir = __dirname;

// Paths
const rootDir = path.resolve(currentDir, '../../../');
const deploymentsDir = path.join(rootDir, 'deployments');
const scaffoldDeploymentsDir = path.join(currentDir, '../contracts/deployedContracts');

/**
 * Get deployment details for a specific chain ID
 * Checks both root deployments directory and scaffold-specific location
 */
function getDeploymentDetails(chainId) {
    const deploymentFileName = `deployment-details-${chainId}.json`;

    // First check the scaffold-specific deployments directory (correct location)
    const scaffoldDeploymentFile = path.join(scaffoldDeploymentsDir, deploymentFileName);
    console.log(`Checking scaffold deployments directory: ${scaffoldDeploymentFile}`);

    if (fs.existsSync(scaffoldDeploymentFile)) {
        try {
            const content = fs.readFileSync(scaffoldDeploymentFile, 'utf8');
            const deployment = JSON.parse(content);

            // Validate content
            if (Object.keys(deployment).length > 0 &&
                (deployment.core || deployment.contracts && Object.keys(deployment.contracts).length > 0)) {
                console.log(`✅ Found valid deployment details for chain ${chainId} in scaffold directory`);
                return deployment;
            } else {
                console.log(`⚠️  Empty deployment file for chain ${chainId} in scaffold directory`);
            }
        } catch (error) {
            console.error(`❌ Error reading scaffold deployment file for chain ${chainId}:`, error.message);
        }
    }

    // Fallback: check the root deployments directory
    const rootDeploymentFile = path.join(deploymentsDir, deploymentFileName);
    console.log(`Checking root deployments directory: ${rootDeploymentFile}`);

    if (fs.existsSync(rootDeploymentFile)) {
        try {
            const content = fs.readFileSync(rootDeploymentFile, 'utf8');
            const deployment = JSON.parse(content);

            // Validate content
            if (Object.keys(deployment).length > 0 &&
                (deployment.core || deployment.contracts && Object.keys(deployment.contracts).length > 0)) {
                console.log(`✅ Found valid deployment details for chain ${chainId} in root directory`);
                return deployment;
            } else {
                console.log(`⚠️  Empty deployment file for chain ${chainId} in root directory`);
            }
        } catch (error) {
            console.error(`❌ Error reading root deployment file for chain ${chainId}:`, error.message);
        }
    }

    console.log(`❌ No valid deployment file found for chain ${chainId}`);
    return null;
}

/**
 * Extract contract addresses from deployment details
 * These will be used by the Scaffold UI for contract interactions
 */
function extractContractAddresses(deployment) {
    const addresses = {};

    // Core contracts
    if (deployment.core) {
        if (deployment.core.memerCore) {
            addresses.MEMER_CORE_ADDRESS = deployment.core.memerCore.addressForUI;
        }
        if (deployment.core.memerVesting) {
            addresses.MEMER_VESTING_ADDRESS = deployment.core.memerVesting.addressForUI;
        }
        if (deployment.core.timelockController) {
            addresses.TIMELOCK_CONTROLLER_ADDRESS = deployment.core.timelockController.addressForUI;
        }
    }

    // Proxied contracts
    if (deployment.proxied) {
        if (deployment.proxied.memerController) {
            addresses.MEMER_CONTROLLER_ADDRESS = deployment.proxied.memerController.addressForUI;
        }
        if (deployment.proxied.memerFeatures) {
            addresses.MEMER_FEATURES_ADDRESS = deployment.proxied.memerFeatures.addressForUI;
        }
        if (deployment.proxied.memerUSDTierManager) {
            addresses.MEMER_USD_TIER_MANAGER_ADDRESS = deployment.proxied.memerUSDTierManager.addressForUI;
        }
        if (deployment.proxied.memerCharityDAOCore) {
            addresses.MEMER_CHARITY_DAO_CORE_ADDRESS = deployment.proxied.memerCharityDAOCore.addressForUI;
        }
        if (deployment.proxied.memerCharityDAOExtended) {
            addresses.MEMER_CHARITY_DAO_EXTENDED_ADDRESS = deployment.proxied.memerCharityDAOExtended.addressForUI;
        }
        if (deployment.proxied.memerDonationMatcher) {
            addresses.MEMER_DONATION_MATCHER_ADDRESS = deployment.proxied.memerDonationMatcher.addressForUI;
        }
    }

    // MultiSig wallets
    if (deployment.multisigs && deployment.multisigs.deploymentMultiSig) {
        addresses.MULTISIG_WALLET_ADDRESS = deployment.multisigs.deploymentMultiSig.addressForUI;
    }

    // Liquidity contracts - important for token holder trading
    if (deployment.liquidity) {
        if (deployment.liquidity.lpTokenLocker) {
            addresses.LP_TOKEN_LOCKER_ADDRESS = deployment.liquidity.lpTokenLocker.addressForUI;
        }
        if (deployment.liquidity.uniswapLowFeePool) {
            addresses.UNISWAP_LOW_FEE_POOL_ADDRESS = deployment.liquidity.uniswapLowFeePool.addressForUI;
        }
        if (deployment.liquidity.uniswapHighFeePool) {
            addresses.UNISWAP_HIGH_FEE_POOL_ADDRESS = deployment.liquidity.uniswapHighFeePool.addressForUI;
        }
        if (deployment.liquidity.sushiswapPool) {
            addresses.SUSHISWAP_POOL_ADDRESS = deployment.liquidity.sushiswapPool.addressForUI;
        }
        if (deployment.liquidity.aerodromePool) {
            addresses.AERODROME_POOL_ADDRESS = deployment.liquidity.aerodromePool.addressForUI;
        }
    }

    return addresses;
}

/**
 * Update Vercel environment variable
 */
function updateVercelEnv(key, value, environment = 'production') {
    try {
        // Remove existing variable (ignore errors)
        try {
            execSync(`vercel env rm ${key} ${environment} --yes`, { stdio: 'pipe' });
        } catch (e) {
            // Ignore - variable might not exist
        }

        // Add new variable (use printf to prevent shell flag interpretation)
        execSync(`printf "%s" "${value}" | vercel env add ${key} ${environment}`, { stdio: 'pipe' });

        // Redact sensitive values in logs
        let redactedValue = value;

        if (key.includes('TOKEN') || key.includes('KEY') || key.includes('SECRET')) {
            // For tokens, keys, and secrets - show first 8 chars
            redactedValue = value.substring(0, 8) + '...[REDACTED]';
        } else if (key.includes('URL') && value.includes('/')) {
            // For URLs with embedded credentials - redact the path/query parts
            try {
                const url = new URL(value);
                redactedValue = `${url.protocol}//${url.hostname}...[REDACTED]`;
            } catch (e) {
                // If URL parsing fails, treat as generic sensitive value
                redactedValue = value.substring(0, 20) + '...[REDACTED]';
            }
        } else if (key.includes('CHAT_ID') || key.includes('ID')) {
            // For IDs - show first few chars
            redactedValue = value.substring(0, 6) + '...[REDACTED]';
        }

        console.log(`✅ Updated ${key} = ${redactedValue}`);
        return true;
    } catch (error) {
        console.error(`❌ Failed to update ${key}:`, error.message);
        return false;
    }
}

/**
 * Update Tier 2 variables (sensitive API keys and credentials)
 * These are the critical security variables that must not be exposed to frontend
 */
function updateTier2Variables(environment = 'production') {
    console.log(`🔐 Updating Tier 2 backend environment variables for Scaffold UI...`);

    // Map environment variable names to Vercel variable names
    // These are the sensitive RPC URLs that power the RPC proxy system
    const tier2VariableMap = {
        // RPC Provider URLs - CRITICAL for security (contains embedded API keys)
        'NEXT_ALCHEMY_BASE_NODE_MAINNET_URL': 'NEXT_ALCHEMY_BASE_NODE_MAINNET_URL',
        'NEXT_INFURA_BASE_NODE_MAINNET_URL': 'NEXT_INFURA_BASE_NODE_MAINNET_URL',
        'NEXT_DRPC_BASE_NODE_MAINNET_URL': 'NEXT_DRPC_BASE_NODE_MAINNET_URL',

        // Notification credentials (optional for Scaffold UI)
        'TELEGRAM_BOT_TOKEN': 'TELEGRAM_BOT_TOKEN',
        'TELEGRAM_CHAT_ID': 'TELEGRAM_CHAT_ID',
        'PUSHCUT_API_KEY': 'PUSHCUT_API_KEY',
        'PUSHCUT_SERVICE_NAME': 'PUSHCUT_SERVICE_NAME',

        // Webhook secrets for monitoring (optional)
        'ALCHEMY_WEBHOOK_SECRET': 'ALCHEMY_WEBHOOK_SECRET',
        'DISCORD_WEBHOOK_URL': 'DISCORD_WEBHOOK_URL'
    };

    let successCount = 0;
    let totalCount = 0;

    for (const [envVarName, vercelVarName] of Object.entries(tier2VariableMap)) {
        const value = process.env[envVarName];
        if (value) {
            totalCount++;
            if (updateVercelEnv(vercelVarName, value, environment)) {
                successCount++;
            }
        } else {
            console.log(`⚠️  ${envVarName} not found in environment - skipping ${vercelVarName}`);
        }
    }

    console.log(`📊 Updated ${successCount}/${totalCount} Tier 2 variables`);

    // Validate critical RPC keys are present
    const criticalKeys = ['ALCHEMY_BASE_MAINNET_KEY'];
    const missingCritical = criticalKeys.filter(key => !process.env[key]);

    if (missingCritical.length > 0) {
        console.log(`🚨 CRITICAL: Missing essential RPC keys: ${missingCritical.join(', ')}`);
        console.log(`   Scaffold UI will not work without these keys!`);
        return false;
    }

    return successCount > 0;
}

/**
 * Main function to update contract addresses
 */
function updateContractAddresses(chainId, environment = 'production') {
    console.log(`🔧 Updating contract addresses for Scaffold UI (chain ${chainId})...`);

    // Get deployment details
    const deployment = getDeploymentDetails(chainId);
    if (!deployment) {
        console.log(`❌ Cannot update contract addresses - no deployment found for chain ${chainId}`);
        return false;
    }

    // Extract contract addresses
    const addresses = extractContractAddresses(deployment);

    if (Object.keys(addresses).length === 0) {
        console.log(`⚠️  No contract addresses found in deployment for chain ${chainId}`);
        return false;
    }

    console.log(`📋 Found ${Object.keys(addresses).length} contract addresses to update:`);
    Object.entries(addresses).forEach(([key, value]) => {
        console.log(`   ${key}: ${value}`);
    });

    // Update each address in Vercel
    let successCount = 0;
    let totalCount = Object.keys(addresses).length;

    for (const [key, value] of Object.entries(addresses)) {
        if (updateVercelEnv(key, value, environment)) {
            successCount++;
        }
    }

    console.log(`📊 Updated ${successCount}/${totalCount} contract addresses`);

    if (successCount === totalCount) {
        console.log(`✅ All contract addresses updated successfully for chain ${chainId}`);
        return true;
    } else {
        console.log(`⚠️  Some contract addresses failed to update for chain ${chainId}`);
        return false;
    }
}

/**
 * Update chain-specific configuration
 */
function updateChainConfiguration(chainId, environment = 'production') {
    console.log(`⛓️  Updating chain configuration for chain ${chainId}...`);

    const chainConfig = {
        'NEXT_PUBLIC_CHAIN_ID': chainId,
        'SCAFFOLD_CHAIN_ID': chainId
    };

    let successCount = 0;
    for (const [key, value] of Object.entries(chainConfig)) {
        if (updateVercelEnv(key, value, environment)) {
            successCount++;
        }
    }

    return successCount === Object.keys(chainConfig).length;
}

// Main execution
if (require.main === module) {
    const chainId = process.argv[2] || '8453'; // Default to Base mainnet for Scaffold UI
    const environment = process.argv[3] || 'production';

    console.log(`🚀 Starting Vercel backend environment update for Scaffold UI...`);
    console.log(`   Chain ID: ${chainId}`);
    console.log(`   Environment: ${environment}`);
    console.log(`   Target: Token holder UI (public-facing)`);
    console.log('');

    let allSuccess = true;

    // 1. Update Tier 2 variables (CRITICAL - API keys for RPC proxy)
    console.log(`🔐 Step 1: Updating sensitive API keys...`);
    const tier2Success = updateTier2Variables(environment);
    if (!tier2Success) {
        console.log(`❌ CRITICAL: Tier 2 variable update failed - Scaffold UI will not work!`);
        allSuccess = false;
    }
    console.log('');

    // 2. Update contract addresses (for token holder interactions)
    console.log(`📋 Step 2: Updating contract addresses...`);
    const contractsSuccess = updateContractAddresses(chainId, environment);
    if (!contractsSuccess) {
        console.log(`⚠️  Contract address update failed - some features may not work`);
        // Don't fail completely - Scaffold UI can work with basic RPC proxy
    }
    console.log('');

    // 3. Update chain configuration
    console.log(`⛓️  Step 3: Updating chain configuration...`);
    const chainSuccess = updateChainConfiguration(chainId, environment);
    if (!chainSuccess) {
        console.log(`⚠️  Chain configuration update failed`);
    }
    console.log('');

    // Summary
    if (allSuccess && tier2Success) {
        console.log(`🎉 Scaffold UI backend environment update completed successfully!`);
        console.log(`   ✅ RPC proxy will work securely with hidden API keys`);
        console.log(`   ✅ Token holders can safely use the UI`);
        console.log(`   ✅ No sensitive keys exposed to frontend`);
        process.exit(0);
    } else {
        console.log(`❌ Scaffold UI backend environment update completed with critical errors`);
        console.log(`   🚨 RPC proxy may not work - check API key configuration`);
        process.exit(1);
    }
}

module.exports = { updateContractAddresses, updateTier2Variables, updateChainConfiguration };
module.exports = { updateContractAddresses, updateTier2Variables, updateChainConfiguration };
