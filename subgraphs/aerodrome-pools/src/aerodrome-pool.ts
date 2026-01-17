import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import {
    Sync,
    Swap,
    Mint,
    Burn,
    Transfer
} from "../generated/AerodromePool/IAerodromePair"
import {
    AerodromePool,
    AerodromeSwap,
    AerodromeMint,
    AerodromeBurn,
    Transaction
} from "../generated/schema"

// Helper function to create or load a Transaction entity
function getOrCreateTransaction(
    txHash: string,
    timestamp: BigInt,
    blockNumber: BigInt,
    from: string = "",
    to: string = ""
): Transaction {
    let transaction = Transaction.load(txHash)

    if (!transaction) {
        transaction = new Transaction(txHash)
        transaction.from = from != "" ? from : "0x0000000000000000000000000000000000000000"
        transaction.to = to != "" ? to : "0x0000000000000000000000000000000000000000"
        transaction.value = BigInt.fromI32(0)
        transaction.timestamp = timestamp
        transaction.blockNumber = blockNumber
        transaction.save()
    }

    return transaction
}

// Helper function to create or load an AerodromePool entity
function getOrCreatePool(
    poolAddress: string,
    event: ethereum.Event
): AerodromePool {
    let pool = AerodromePool.load(poolAddress)

    if (!pool) {
        pool = new AerodromePool(poolAddress)
        pool.token0 = "0x0000000000000000000000000000000000000000" // Will be updated later
        pool.token1 = "0x0000000000000000000000000000000000000000" // Will be updated later
        pool.reserve0 = BigInt.fromI32(0)
        pool.reserve1 = BigInt.fromI32(0)
        pool.totalSupply = BigInt.fromI32(0)
        pool.stable = false // Default to volatile pool
        pool.createdAt = event.block.timestamp
        pool.createdAtBlock = event.block.number
        pool.save()
    }

    return pool
}

export function handleSync(event: Sync): void {
    let pool = getOrCreatePool(event.address.toHexString(), event)

    pool.reserve0 = event.params.reserve0
    pool.reserve1 = event.params.reserve1
    pool.save()
}

export function handleSwap(event: Swap): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Create swap event
    let swap = new AerodromeSwap(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.to.toHexString()
    )

    swap.transaction = transaction.id
    swap.pool = pool.id
    swap.timestamp = event.block.timestamp
    swap.blockNumber = event.block.number
    swap.sender = event.params.sender.toHexString()
    swap.to = event.params.to.toHexString()
    swap.amount0In = event.params.amount0In
    swap.amount1In = event.params.amount1In
    swap.amount0Out = event.params.amount0Out
    swap.amount1Out = event.params.amount1Out

    swap.save()
}

export function handleMint(event: Mint): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Create mint event
    let mint = new AerodromeMint(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.sender.toHexString()
    )

    mint.transaction = transaction.id
    mint.pool = pool.id
    mint.timestamp = event.block.timestamp
    mint.blockNumber = event.block.number
    mint.sender = event.params.sender.toHexString()
    mint.owner = event.params.sender.toHexString() // In Aerodrome, sender is typically the owner
    mint.amount0 = event.params.amount0
    mint.amount1 = event.params.amount1
    mint.liquidity = BigInt.fromI32(0) // Will be updated from Transfer event

    mint.save()
}

export function handleBurn(event: Burn): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Create burn event
    let burn = new AerodromeBurn(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.to.toHexString()
    )

    burn.transaction = transaction.id
    burn.pool = pool.id
    burn.timestamp = event.block.timestamp
    burn.blockNumber = event.block.number
    burn.sender = event.params.sender.toHexString()
    burn.to = event.params.to.toHexString()
    burn.amount0 = event.params.amount0
    burn.amount1 = event.params.amount1
    burn.liquidity = BigInt.fromI32(0) // Will be updated from Transfer event

    burn.save()
}

export function handleTransfer(event: Transfer): void {
    // We use Transfer events to track total supply and liquidity changes
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // If transfer is from zero address, it's a mint
    if (event.params.from.toHexString() == "0x0000000000000000000000000000000000000000") {
        pool.totalSupply = pool.totalSupply.plus(event.params.value)
        pool.save()

        // Try to find a corresponding Mint event
        let mintId = event.transaction.hash.toHexString() + "-" + (event.logIndex.minus(BigInt.fromI32(1))).toString()
        let mint = AerodromeMint.load(mintId)

        if (mint) {
            mint.liquidity = event.params.value
            mint.save()
        }
    }

    // If transfer is to zero address, it's a burn
    if (event.params.to.toHexString() == "0x0000000000000000000000000000000000000000") {
        pool.totalSupply = pool.totalSupply.minus(event.params.value)
        pool.save()

        // Try to find a corresponding Burn event
        let burnId = event.transaction.hash.toHexString() + "-" + (event.logIndex.minus(BigInt.fromI32(1))).toString()
        let burn = AerodromeBurn.load(burnId)

        if (burn) {
            burn.liquidity = event.params.value
            burn.save()
        }
    }
}
