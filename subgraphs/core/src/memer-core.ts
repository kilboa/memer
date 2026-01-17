import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import { Transfer } from "../generated/MemerCore/MemerCore"
import { CoreEvent, Transaction, Contract } from "../generated/schema"

// Helper function to create or load a Contract entity
function getOrCreateContract(address: Bytes): Contract {
    let contract = Contract.load(address.toHexString())

    if (!contract) {
        contract = new Contract(address.toHexString())
        contract.name = "MemerCore" // You could implement contract name resolution here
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

export function handleTransfer(event: Transfer): void {
    // Create a unique ID for this event
    let id = event.transaction.hash.toHexString() + "-" + event.logIndex.toString()

    // Create the event entity
    let coreEvent = new CoreEvent(id)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number,
        event.transaction.from.toHexString(),
        event.params.to.toHexString()
    )

    // Set event properties
    coreEvent.transaction = transaction.id
    coreEvent.timestamp = event.block.timestamp
    coreEvent.blockNumber = event.block.number
    coreEvent.from = event.params.from.toHexString()
    coreEvent.to = event.params.to.toHexString()
    coreEvent.value = event.params.value

    // Save the event
    coreEvent.save()
}
