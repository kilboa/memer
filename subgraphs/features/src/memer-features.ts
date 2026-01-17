import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import { CharityEnabled, TradingEnabled, TradingDisabled } from "../generated/MemerFeatures/MemerFeatures"
import { FeatureEvent, Transaction, Contract } from "../generated/schema"

// Helper function to create or load a Contract entity
function getOrCreateContract(address: Bytes): Contract {
    let contract = Contract.load(address.toHexString())

    if (!contract) {
        contract = new Contract(address.toHexString())
        contract.name = "MemerFeatures" // You could implement contract name resolution here
        contract.save()
    }

    return contract
}

// Helper function to create or load a Transaction entity
function getOrCreateTransaction(txHash: string, timestamp: BigInt, blockNumber: BigInt, from: string = "", to: string = ""): Transaction {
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

export function handleCharityEnabled(event: CharityEnabled): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let featureEvent = new FeatureEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    featureEvent.transaction = transaction.id
    featureEvent.timestamp = event.block.timestamp
    featureEvent.blockNumber = event.block.number
    featureEvent.account = event.address.toHexString()
    featureEvent.featureId = BigInt.fromI32(1) // Charity feature ID
    featureEvent.enabled = event.params.enabled

    // Save the event
    featureEvent.save()
}

export function handleTradingEnabled(event: TradingEnabled): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let featureEvent = new FeatureEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    featureEvent.transaction = transaction.id
    featureEvent.timestamp = event.block.timestamp
    featureEvent.blockNumber = event.block.number
    featureEvent.account = event.address.toHexString()
    featureEvent.featureId = BigInt.fromI32(2) // Trading feature ID
    featureEvent.enabled = true

    // Save the event
    featureEvent.save()
}

export function handleTradingDisabled(event: TradingDisabled): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let featureEvent = new FeatureEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    featureEvent.transaction = transaction.id
    featureEvent.timestamp = event.block.timestamp
    featureEvent.blockNumber = event.block.number
    featureEvent.account = event.address.toHexString()
    featureEvent.featureId = BigInt.fromI32(2) // Trading feature ID
    featureEvent.enabled = false

    // Save the event
    featureEvent.save()
}
