# Block Handler Optimization

To reduce the frequency of RPC calls, add a modulo check to your handleBlock functions.

## Example Implementation

```typescript
export function handleBlock(block: ethereum.Block): void {
  // Only process every 20th block to reduce load
  if (block.number.mod(BigInt.fromI32(20)).equals(BigInt.fromI32(0))) {
    // Original function code here
  }
}
```

## Instructions

1. Find all handleBlock functions in your mapping files
2. Add the modulo check as shown above
3. Redeploy your subgraph

This will significantly reduce the number of RPC calls made by your subgraph.
