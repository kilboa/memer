# MEMER Token Holder UI

This is a Next.js application built with ScaffoldBase for the MEMER token ecosystem. It provides a user-friendly interface for token holders to interact with the MEMER contracts.

## Deploying to Vercel

### Option 1: Using the Deployment Script

We've created a simple script to help you deploy to Vercel. Just run:

```bash
# Make sure you're in the nextjs directory
cd scaffold-ui/packages/nextjs

# Run the deployment script
./deploy-to-vercel.sh
```

This script will:
1. Check if Vercel CLI is installed and install it if needed
2. Check if you're logged in to Vercel and prompt you to log in if needed
3. Create necessary configuration files
4. Deploy your application to Vercel

### Option 2: Manual Deployment

If you prefer to deploy manually, follow these steps:

1. **Install Vercel CLI** (if you haven't already):
   ```bash
   npm install -g vercel
   ```

2. **Log in to Vercel**:
   ```bash
   vercel login
   ```

3. **Deploy to Vercel**:
   ```bash
   # Make sure you're in the nextjs directory
   cd scaffold-ui/packages/nextjs
   
   # Deploy to Vercel
   vercel --prod
   ```

4. **Follow the CLI Prompts**:
   - **Set up and deploy?**: Yes
   - **Which scope?**: Select your account or team
   - **Link to existing project?**: No (or Yes if you've deployed before)
   - **Project name**: Enter a name (e.g., "memer-token-holder-ui")
   - **In which directory is your code located?**: ./ (current directory)
   - **Want to override settings?**: Yes
   - **Build Command**: yarn install && yarn build
   - **Output Directory**: .next
   - **Development Command**: yarn dev
   - **Want to add Environment Variables?**: Yes (if needed)

### Option 3: Using the Vercel Web UI

1. Push your code to a GitHub repository
2. Go to [https://vercel.com/new](https://vercel.com/new)
3. Import your repository
4. Configure the project:
   - **Project Name**: Enter a name for your project
   - **Framework Preset**: Next.js
   - **Root Directory**: scaffold-ui/packages/nextjs
   - **Build Command**: yarn install && yarn build
   - **Output Directory**: .next
   - **Install Command**: yarn install
5. Add environment variables if needed
6. Click "Deploy"

## Environment Variables

The following environment variables can be set in your Vercel project:

- `NEXT_PUBLIC_GRAPH_NODE_URL`: Your subgraph endpoint URL
- `NEXT_PUBLIC_WALLET_CONNECT_PROJECT_ID`: Your WalletConnect project ID
- `NEXT_PUBLIC_ALCHEMY_API_KEY`: Your Alchemy API key
- `NEXT_PUBLIC_RPC_POLLING_INTERVAL`: Polling interval for RPC calls (default: 30000)

## Troubleshooting

If you encounter build errors during deployment, try the following:

1. **Check the build logs** in Vercel to identify the specific error
2. **Update dependencies** if there are compatibility issues
3. **Clear the Vercel cache** if you're having persistent issues
4. **Ensure all required environment variables** are set correctly

## Local Development

To run the application locally:

```bash
# Install dependencies
yarn install

# Start the development server
yarn dev
```

The application will be available at [http://localhost:3000](http://localhost:3000).
