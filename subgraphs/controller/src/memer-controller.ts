import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import { CoreContractUpdated, FeaturesContractUpdated, DexAddressAdded, DexAddressRemoved } from "../generated/MemerController/MemerController"
import { ControllerEvent, Transaction, Contract } from "../generated/schema"

// Helper function to create or load a Contract entity
function getOrCreateContract(address: Bytes): Contract {
    let contract = Contract.load(address.toHexString())

    if (!contract) {
        contract = new Contract(address.toHexString())
        contract.name = "MemerController" // You could implement contract name resolution here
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

export function handleCoreContractUpdated(event: CoreContractUpdated): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let controllerEvent = new ControllerEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    controllerEvent.transaction = transaction.id
    controllerEvent.timestamp = event.block.timestamp
    controllerEvent.blockNumber = event.block.number
    controllerEvent.target = event.params.newCore.toHexString()
    controllerEvent.caller = event.transaction.from.toHexString()
    controllerEvent.data = "CoreContractUpdated"
    controllerEvent.eventType = "CoreContractUpdated"

    // Save the event
    controllerEvent.save()
}

export function handleFeaturesContractUpdated(event: FeaturesContractUpdated): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let controllerEvent = new ControllerEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    controllerEvent.transaction = transaction.id
    controllerEvent.timestamp = event.block.timestamp
    controllerEvent.blockNumber = event.block.number
    controllerEvent.target = event.params.newFeatures.toHexString()
    controllerEvent.caller = event.transaction.from.toHexString()
    controllerEvent.data = "FeaturesContractUpdated"
    controllerEvent.eventType = "FeaturesContractUpdated"

    // Save the event
    controllerEvent.save()
}

export function handleDexAddressAdded(event: DexAddressAdded): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let controllerEvent = new ControllerEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    controllerEvent.transaction = transaction.id
    controllerEvent.timestamp = event.block.timestamp
    controllerEvent.blockNumber = event.block.number
    controllerEvent.target = event.params.dexAddress.toHexString()
    controllerEvent.caller = event.transaction.from.toHexString()
    controllerEvent.data = "DexAddressAdded"
    controllerEvent.eventType = "DexAddressAdded"

    // Save the event
    controllerEvent.save()
}

export function handleDexAddressRemoved(event: DexAddressRemoved): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let controllerEvent = new ControllerEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.address.toHexString()
    )

    // Set event properties
    controllerEvent.transaction = transaction.id
    controllerEvent.timestamp = event.block.timestamp
    controllerEvent.blockNumber = event.block.number
    controllerEvent.target = event.params.dexAddress.toHexString()
    controllerEvent.caller = event.transaction.from.toHexString()
    controllerEvent.data = "DexAddressRemoved"
    controllerEvent.eventType = "DexAddressRemoved"

    // Save the event
    controllerEvent.save()
}
