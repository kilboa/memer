import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import {
    Initialize,
    Swap,
    Mint,
    Burn
} from "../generated/UniswapHighFeePool/IUniswapV3Pool"
import {
    UniswapPool,
    UniswapSwap,
    UniswapMint,
    UniswapBurn,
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

// Helper function to create or load a UniswapPool entity
function getOrCreatePool(
    poolAddress: string,
    event: ethereum.Event
): UniswapPool {
    let pool = UniswapPool.load(poolAddress)

    if (!pool) {
        pool = new UniswapPool(poolAddress)
        pool.feeTier = 10000 // 1% fee tier
        pool.token0 = "0x0000000000000000000000000000000000000000" // Will be updated later
        pool.token1 = "0x0000000000000000000000000000000000000000" // Will be updated later
        pool.sqrtPriceX96 = BigInt.fromI32(0)
        pool.liquidity = BigInt.fromI32(0)
        pool.tick = BigInt.fromI32(0)
        pool.createdAt = event.block.timestamp
        pool.createdAtBlock = event.block.number
        pool.save()
    }

    return pool
}

export function handleInitialize(event: Initialize): void {
    let pool = getOrCreatePool(event.address.toHexString(), event)

    pool.sqrtPriceX96 = event.params.sqrtPriceX96
    pool.tick = BigInt.fromI32(event.params.tick)
    pool.save()
}

export function handleSwap(event: Swap): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Update pool state
    pool.sqrtPriceX96 = event.params.sqrtPriceX96
    pool.liquidity = event.params.liquidity
    pool.tick = BigInt.fromI32(event.params.tick)
    pool.save()

    // Create swap event
    let swap = new UniswapSwap(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.recipient.toHexString()
    )

    swap.transaction = transaction.id
    swap.pool = pool.id
    swap.timestamp = event.block.timestamp
    swap.blockNumber = event.block.number
    swap.sender = event.params.sender.toHexString()
    swap.recipient = event.params.recipient.toHexString()
    swap.amount0 = event.params.amount0
    swap.amount1 = event.params.amount1
    swap.sqrtPriceX96 = event.params.sqrtPriceX96
    swap.liquidity = event.params.liquidity
    swap.tick = BigInt.fromI32(event.params.tick)

    swap.save()
}

export function handleMint(event: Mint): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Create mint event
    let mint = new UniswapMint(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.owner.toHexString()
    )

    mint.transaction = transaction.id
    mint.pool = pool.id
    mint.timestamp = event.block.timestamp
    mint.blockNumber = event.block.number
    mint.owner = event.params.owner.toHexString()
    mint.sender = event.params.sender.toHexString()
    mint.amount0 = event.params.amount0
    mint.amount1 = event.params.amount1
    mint.tickLower = BigInt.fromI32(event.params.tickLower)
    mint.tickUpper = BigInt.fromI32(event.params.tickUpper)

    mint.save()
}

export function handleBurn(event: Burn): void {
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()
    let pool = getOrCreatePool(event.address.toHexString(), event)

    // Create burn event
    let burn = new UniswapBurn(id)
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.owner.toHexString()
    )

    burn.transaction = transaction.id
    burn.pool = pool.id
    burn.timestamp = event.block.timestamp
    burn.blockNumber = event.block.number
    burn.owner = event.params.owner.toHexString()
    burn.amount0 = event.params.amount0
    burn.amount1 = event.params.amount1
    burn.tickLower = BigInt.fromI32(event.params.tickLower)
    burn.tickUpper = BigInt.fromI32(event.params.tickUpper)

    burn.save()
}
