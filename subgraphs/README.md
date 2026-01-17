# Memer Subgraphs

This directory contains the subgraphs for the Memer project. Each subgraph tracks events from a different contract in the Memer ecosystem.

## Directory Structure

- `/timelock/` - Subgraph for the TimelockController contract
- `/core/` - Subgraph for the MemerCore contract
- `/features/` - Subgraph for the MemerFeatures contract
- `/controller/` - Subgraph for the MemerController contract
- `/uniswap-pools/` - Subgraph for Uniswap V3 pools
- `/sushiswap-pools/` - Subgraph for Sushiswap pools
- `/aerodrome-pools/` - Subgraph for Aerodrome pools

## Getting Started

### Prerequisites

- [Node.js](https://nodejs.org/) (v14 or later)
- [Yarn](https://yarnpkg.com/)
- [Graph CLI](https://github.com/graphprotocol/graph-cli) (`npm install -g @graphprotocol/graph-cli`)
- [Docker](https://www.docker.com/) (for local development)

### Generate Code

To generate TypeScript types for all subgraphs:

```bash
cd ../shell-scripts/Subgraph
./generate-all-subgraphs.sh
```

This will run the codegen command for each subgraph, which generates TypeScript types based on the schema.graphql file.

### Copy ABIs from Contract Deployments

To automatically copy ABIs from the compiled contract JSON files to the subgraph directories:

```bash
cd ../shell-scripts/Subgraph
node copyAbiToSubgraphs.js
```

This script ensures that the subgraphs always have the latest contract ABIs.

### Deploy Subgraphs

#### Deploy a Single Subgraph

To deploy a single subgraph:

```bash
cd ../shell-scripts/Subgraph

# For local development
./shellScript_Subgraph_DeployWithContracts_v2.sh 31337 local TimelockController

# For production (Alchemy Subgraphs)
./shellScript_Subgraph_DeployWithContracts_v2.sh 8453 production TimelockController
```

#### Deploy All Subgraphs

To deploy all subgraphs at once:

```bash
cd ../shell-scripts/Subgraph

# For local development
./deployAllSubgraphs.sh 31337 local

# For production (Alchemy Subgraphs)
./deployAllSubgraphs.sh 8453 production
```

This script will:
1. Copy the latest ABIs from the compiled contract JSON files
2. Generate code for all subgraphs
3. Deploy each subgraph in sequence

### Cleanup Subgraphs

When you need to clean up subgraphs (e.g., before redeploying contracts):

```bash
cd ../shell-scripts/Subgraph

# Clean up all subgraphs
./shellScript_Subgraph_Cleanup_v2.sh 31337 local
```

This script will:
1. Remove deployed subgraphs from the local Graph Node
2. Clean up generated files and ABIs
3. Update the deployment details file
4. Provide options to clean up specific subgraphs or all of them

## Subgraph Details

### Timelock Subgraph

Tracks operations from the TimelockController contract:

- Scheduled operations
- Executed operations
- Cancelled operations

### Core Subgraph

Tracks events from the MemerCore contract:

- Core events (to be implemented)

### Features Subgraph

Tracks events from the MemerFeatures contract:

- Feature events (to be implemented)

### Controller Subgraph

Tracks events from the MemerController contract:

- Controller events (to be implemented)

### Uniswap Pools Subgraph

Tracks events from Uniswap V3 pools:

- Pool creation and initialization
- Swaps
- Liquidity additions (mints)
- Liquidity removals (burns)
- Price and liquidity changes

### Sushiswap Pools Subgraph

Tracks events from Sushiswap pools:

- Pool creation
- Swaps
- Liquidity additions (mints)
- Liquidity removals (burns)
- Reserve changes

### Aerodrome Pools Subgraph

Tracks events from Aerodrome pools:

- Pool creation
- Swaps
- Liquidity additions (mints)
- Liquidity removals (burns)
- Reserve changes

## Adding a New Subgraph

To add a new subgraph:

1. Create a new directory for your contract
2. Create the necessary files:
   - `schema.graphql` - Define your entities
   - `subgraph.yaml` - Configure your subgraph
   - `package.json` - Set up dependencies and scripts
   - `src/mapping.ts` - Implement event handlers
   - `abis/YourContract.json` - Add the contract ABI

3. Update the deployment script to support your new contract

## Documentation

For more detailed information, see the [Subgraph Integration Guide](../safe-ui-project/vite-project/SUBGRAPH-INTEGRATION-GUIDE.md).
