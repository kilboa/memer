#!/bin/bash

# Script to sync contract artifacts from the main project to ScaffoldBase UI
# This script:
# 1. Copies deployment details from the main project
# 2. Extracts ABIs from compiled contract JSON files
# 3. Creates a deployedContracts.ts file for ScaffoldBase

# Ensure we're in the scaffold-ui directory
cd "$(dirname "$0")" || {
    echo "Error: Could not change to script directory"
    exit 1
}

# Paths
ROOT_DIR="$(cd .. && pwd)"
DEPLOYMENTS_DIR="${ROOT_DIR}/deployments"
OUT_DIR="${ROOT_DIR}/out"
NEXTJS_CONTRACTS_DIR="packages/nextjs/contracts"
NEXTJS_DEPLOYMENTS_DIR="${NEXTJS_CONTRACTS_DIR}/deployedContracts"
NEXTJS_ABI_DIR="${NEXTJS_CONTRACTS_DIR}/abi"

# Ensure directories exist
mkdir -p "${NEXTJS_DEPLOYMENTS_DIR}"
mkdir -p "${NEXTJS_ABI_DIR}"

echo "Syncing contract artifacts from main project to ScaffoldBase..."

# Copy deployment details
echo "Copying deployment details..."
find "${DEPLOYMENTS_DIR}" -name "deployment-details-*.json" -exec cp {} "${NEXTJS_DEPLOYMENTS_DIR}/" \;

# Get all chain IDs from deployment files
CHAIN_IDS=()
for file in "${NEXTJS_DEPLOYMENTS_DIR}"/deployment-details-*.json; do
    if [ -f "$file" ]; then
        CHAIN_ID=$(basename "$file" | sed 's/deployment-details-\(.*\)\.json/\1/')
        CHAIN_IDS+=("$CHAIN_ID")
    fi
done

# If no deployment files found, ERROR instead of defaulting to 31337
if [ ${#CHAIN_IDS[@]} -eq 0 ]; then
    echo "❌ ERROR: No deployment files found in ${DEPLOYMENTS_DIR}"
    echo "Cannot proceed without valid deployment files."
    echo "Expected files: deployment-details-8453.json (Base mainnet)"
    echo "For local development, ensure Anvil contracts are deployed first."
    exit 1
fi

echo "Found chain IDs: ${CHAIN_IDS[*]}"

# Process each chain ID
for CHAIN_ID in "${CHAIN_IDS[@]}"; do
    echo "Processing chain ID: ${CHAIN_ID}"

    # Read deployment details
    DEPLOYMENT_FILE="${NEXTJS_DEPLOYMENTS_DIR}/deployment-details-${CHAIN_ID}.json"
    if [ ! -f "$DEPLOYMENT_FILE" ]; then
        echo "Deployment file not found for chain ${CHAIN_ID}. Skipping."
        continue
    fi

    # Extract contract ABIs from deployment details
    echo "Extracting ABIs for chain ${CHAIN_ID}..."

    # Create chain-specific ABI directories (both for build-time and runtime access)
    mkdir -p "${NEXTJS_ABI_DIR}/${CHAIN_ID}"
    mkdir -p "packages/nextjs/public/contracts/abi/${CHAIN_ID}"

    # Process each contract in the deployment file
    # This uses jq to extract contract names and ABIs
    if command -v jq &>/dev/null; then
        # Extract contract ABIs using jq - include all sections
        CONTRACTS=$(jq -r '.core + .proxied + .multisigs + .helpers + .charity + .liquidity | to_entries[] | .value.abi' "$DEPLOYMENT_FILE" 2>/dev/null | grep -v "null" | sort | uniq)

        if [ -z "$CONTRACTS" ]; then
            echo "No contracts found in deployment file for chain ${CHAIN_ID}."
            continue
        fi

        for CONTRACT in $CONTRACTS; do
            # Path to the compiled JSON file
            JSON_PATH="${OUT_DIR}/${CONTRACT}.sol/${CONTRACT}.json"

            if [ ! -f "$JSON_PATH" ]; then
                echo "WARNING: JSON file not found: ${JSON_PATH}"
                continue
            fi

            # Extract ABI from JSON file
            ABI_CONTENT=$(jq '.abi' "$JSON_PATH")

            if [ "$ABI_CONTENT" == "null" ] || [ -z "$ABI_CONTENT" ]; then
                echo "WARNING: No valid ABI found in ${JSON_PATH}"
                continue
            fi

            # Write ABI to both locations (build-time and runtime access)
            echo "{\"abi\": $ABI_CONTENT}" >"${NEXTJS_ABI_DIR}/${CHAIN_ID}/${CONTRACT}ABI.json"
            echo "{\"abi\": $ABI_CONTENT}" >"packages/nextjs/public/contracts/abi/${CHAIN_ID}/${CONTRACT}ABI.json"
            echo "Extracted ABI for ${CONTRACT} to ${NEXTJS_ABI_DIR}/${CHAIN_ID}/${CONTRACT}ABI.json"
            echo "Copied ABI for ${CONTRACT} to public/contracts/abi/${CHAIN_ID}/${CONTRACT}ABI.json"
        done
    else
        echo "jq not found. Using fallback method to extract ABIs."
        # Fallback method without jq - less precise but works
        # Copy all contract ABIs from out directory to both locations
        find "${OUT_DIR}" -name "*.json" -exec bash -c '
            CONTRACT=$(basename "$(dirname "{}")" .sol)
            cp "{}" "'${NEXTJS_ABI_DIR}/${CHAIN_ID}'/${CONTRACT}ABI.json"
            cp "{}" "packages/nextjs/public/contracts/abi/'${CHAIN_ID}'/${CONTRACT}ABI.json"
            echo "Copied ABI for ${CONTRACT} to '${NEXTJS_ABI_DIR}/${CHAIN_ID}'/${CONTRACT}ABI.json"
            echo "Copied ABI for ${CONTRACT} to public/contracts/abi/'${CHAIN_ID}'/${CONTRACT}ABI.json"
        ' \;
    fi
done

# Get the active chain ID from environment (default to 8453 for production safety)
ACTIVE_CHAIN_ID=${NEXT_PUBLIC_CHAIN_ID:-8453}
echo "Active chain ID: ${ACTIVE_CHAIN_ID}"

# Generate chain-specific contract files for each chain that has deployment details
for CHAIN_ID in "${CHAIN_IDS[@]}"; do
    echo "Creating deployedContracts${CHAIN_ID}.ts file..."
    
    # Generate static imports and contract definitions
    DEPLOYMENT_FILE="${NEXTJS_DEPLOYMENTS_DIR}/deployment-details-${CHAIN_ID}.json"
    
    # Start building the TypeScript file content
    cat >"${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts" <<INNER_EOF
// Auto-generated chain-specific contracts for chain ${CHAIN_ID}
// This file contains only contracts deployed on chain ${CHAIN_ID}

export type ContractName = string;
export interface DeployedContract {
    address: string;
    abi: any[];
    chainId?: number;
}

// Static ABI imports
INNER_EOF

    # Generate static imports for each ABI
    if [ -f "$DEPLOYMENT_FILE" ] && command -v jq &>/dev/null; then
        CONTRACTS=$(jq -r '.core + .proxied + .multisigs + .helpers + .charity + .liquidity | to_entries[] | .value.abi' "$DEPLOYMENT_FILE" 2>/dev/null | grep -v "null" | sort | uniq)
        
        for CONTRACT in $CONTRACTS; do
            echo "import ${CONTRACT}ABI from './abi/${CHAIN_ID}/${CONTRACT}ABI.json';" >> "${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts"
        done
    fi

    # Continue with the contract definitions
    cat >>"${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts" <<INNER_EOF

// ERC20 ABI for WETH balance queries
const ERC20_ABI = [
    {
        constant: true,
        inputs: [{ name: '_owner', type: 'address' }],
        name: 'balanceOf',
        outputs: [{ name: 'balance', type: 'uint256' }],
        type: 'function',
    },
];

// Contract definitions
const deployedContracts${CHAIN_ID}: Record<string, DeployedContract> = {
INNER_EOF

    # Generate contract entries
    if [ -f "$DEPLOYMENT_FILE" ] && command -v jq &>/dev/null; then
        # Process each section
        for SECTION in "core" "multisigs" "proxied" "helpers" "charity" "liquidity"; do
            jq -r ".${SECTION} // {} | to_entries[] | select(.value.addressForUI and .value.abi) | \"    \\(.key): { address: '\\(.value.addressForUI)', abi: \\(.value.abi)ABI.abi, chainId: ${CHAIN_ID} },\"" "$DEPLOYMENT_FILE" 2>/dev/null >> "${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts"
        done
        
        # Add DEX addresses section (no ABI required for these)
        echo "    // DEX addresses" >> "${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts"
        jq -r ".DEXs // {} | to_entries[] | select(.value.addressForUI) | \"    \\(.key): { address: '\\(.value.addressForUI)', abi: ERC20_ABI, chainId: ${CHAIN_ID} },\"" "$DEPLOYMENT_FILE" 2>/dev/null >> "${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts"
    fi

    # Close the contract definitions
    cat >>"${NEXTJS_CONTRACTS_DIR}/deployedContracts${CHAIN_ID}.ts" <<INNER_EOF
};

export default deployedContracts${CHAIN_ID};
INNER_EOF

    echo "Created deployedContracts${CHAIN_ID}.ts with contracts for chain ${CHAIN_ID}"
done

# Note: The universal deployedContracts.ts aggregator should be created manually as part of the codebase
# This script only generates chain-specific files like deployedContracts31337.ts
echo "Chain-specific contract files generated. Universal aggregator should exist as part of codebase."

echo "Contract artifacts sync completed!"
