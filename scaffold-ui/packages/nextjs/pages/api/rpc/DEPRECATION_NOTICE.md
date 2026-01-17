# 🚨 DEPRECATION NOTICE: Individual Provider Endpoints

## Status: DEPRECATED as of September 2025

The following individual provider endpoints are **DEPRECATED** and should no longer be used:

- `/api/rpc/alchemy.js` ❌ DEPRECATED
- `/api/rpc/infura.js` ❌ DEPRECATED  
- `/api/rpc/quicknode.js` ❌ DEPRECATED
- `/api/rpc/ankr.js` ❌ DEPRECATED
- `/api/rpc/base.js` ❌ DEPRECATED

## ✅ **Use Instead: Universal Dynamic Proxy**

**New Architecture:**
- `/api/rpc/proxy.js` ✅ **RECOMMENDED** - Universal dynamic proxy with intelligent routing
- `/api/rpc/mev.js` ✅ **ACTIVE** - MEV protection for transactions

## 🏗️ **Why This Change?**

### **Old Architecture (Hardcoded):**
```
Frontend → /api/rpc/alchemy → Hardcoded Alchemy URL
Frontend → /api/rpc/infura → Hardcoded Infura URL
Frontend → /api/rpc/quicknode → Hardcoded QuickNode URL
```

### **New Architecture (Dynamic):**
```
Frontend → /api/rpc/proxy → RPCProviderFactory → Dynamic Environment Variable Scanning → Auto-Selected Provider
```

## 🎯 **Benefits of New Architecture:**

1. **Zero Hardcoded Providers** - All providers discovered dynamically from environment variables
2. **Environment-Aware** - Automatically adapts to local/fork/production environments
3. **Intelligent Routing** - MEV protection for transactions, failover for reads
4. **Single Maintenance Point** - One proxy handles all provider logic
5. **Extensible** - New providers added via environment variables, no code changes

## 🔄 **Migration Guide:**

### **Before (Deprecated):**
```javascript
// DON'T DO THIS ANYMORE
const response = await fetch('/api/rpc/alchemy', {
    method: 'POST',
    body: JSON.stringify({ method: 'eth_blockNumber', params: [] })
});
```

### **After (Recommended):**
```javascript
// DO THIS INSTEAD
const response = await fetch('/api/rpc/proxy', {
    method: 'POST',
    body: JSON.stringify({ method: 'eth_blockNumber', params: [] })
});

// OR for specific provider (if needed)
const response = await fetch('/api/rpc/proxy?provider=alchemy', {
    method: 'POST',
    body: JSON.stringify({ method: 'eth_blockNumber', params: [] })
});
```

## 📋 **Environment Variable Requirements:**

The new system requires `NEXT_*_NODE_*_URL` environment variables:

```bash
# NODE Providers (for reads)
NEXT_ALCHEMY_BASE_NODE_MAINNET_URL=https://base-mainnet.g.alchemy.com/v2/your_key
NEXT_INFURA_BASE_NODE_MAINNET_URL=https://base-mainnet.infura.io/v3/your_key
NEXT_QUICKNODE_BASE_NODE_MAINNET_URL=https://your-endpoint.base-mainnet.quiknode.pro/your_key
NEXT_ANKR_BASE_NODE_MAINNET_URL=https://rpc.ankr.com/base/your_key
NEXT_DRPC_BASE_NODE_MAINNET_URL=https://lb.drpc.org/base/your_key

# MEV Providers (for transactions)
NEXT_BASE_MEV_MEVBLOCKER_RPC_URL=https://rpc.mevblocker.io
NEXT_BASE_MEV_EDENNETWORK_RPC_URL=https://base.edennetwork.io
NEXT_BASE_MEV_SEQUENCER_RPC_URL=https://mainnet-sequencer.base.org
```

## ⏰ **Timeline:**

- **September 2025**: New dynamic architecture implemented
- **October 2025**: Individual endpoints marked deprecated (current status)
- **November 2025**: Individual endpoints will be removed
- **December 2025**: Complete migration to dynamic architecture

## 🔗 **Related Files:**

- `utils/RPCProviderFactory.js` - Dynamic provider discovery
- `utils/MultiProviderRPC.ts` - Multi-provider client with failover
- `pages/api/rpc/proxy.js` - Universal dynamic proxy
- `pages/api/rpc/mev.js` - MEV protection endpoint

---

**For questions or migration assistance, refer to the implementation plan:**
`memory-bank-archive/integration/active/UI-Scaffold/SCAFFOLD_RPC_DYNAMIC_INTEGRATION_PLAN.md`
