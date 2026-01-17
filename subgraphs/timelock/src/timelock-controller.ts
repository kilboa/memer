import { BigInt, Bytes, ethereum } from "@graphprotocol/graph-ts"
import {
    CallScheduled,
    CallExecuted,
    Cancelled
} from "../generated/MultiSigTimelockController/MultiSigTimelockController"
import { TimelockOperation, Transaction, Contract } from "../generated/schema"

// Helper function to create or load a Contract entity
function getOrCreateContract(address: Bytes): Contract {
    let contract = Contract.load(address.toHexString())

    if (!contract) {
        contract = new Contract(address.toHexString())
        contract.name = "Unknown" // You could implement contract name resolution here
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

export function handleCallScheduled(event: CallScheduled): void {
    // Create the operation entity
    let operation = new TimelockOperation(event.params.id.toHexString())

    // Get or create the target contract
    let targetContract = getOrCreateContract(event.params.target)

    // Get or create the transaction
    let transaction = getOrCreateTransaction(
        event.transaction.hash.toHexString(),
        event.block.timestamp,
        event.block.number
    )

    // Set operation properties
    operation.target = targetContract.id
    operation.value = event.params.value
    operation.data = event.params.data
    operation.predecessor = event.params.predecessor
    // The salt is not directly available in the event parameters
    // We'll emit a CallSalt event in the contract to capture this
    operation.salt = Bytes.fromHexString("0x0000000000000000000000000000000000000000000000000000000000000000")
    operation.scheduledAt = event.block.timestamp
    // Calculate execution time by adding delay to current timestamp
    operation.executionTime = event.block.timestamp.plus(event.params.delay)
    operation.status = "SCHEDULED"
    operation.scheduledTransaction = transaction.id

    // Save the operation
    operation.save()
}

// Helper function to check if an operation is executable
function updateOperationStatus(operationId: string, currentTimestamp: BigInt): void {
    let operation = TimelockOperation.load(operationId)

    if (operation && operation.status == "SCHEDULED" && currentTimestamp.ge(operation.executionTime)) {
        operation.status = "EXECUTABLE"
        operation.save()
    }
}

export function handleCallExecuted(event: CallExecuted): void {
    // Load the operation
    let operation = TimelockOperation.load(event.params.id.toHexString())

    if (operation) {
        // Get or create the transaction with actual sender
        let transaction = getOrCreateTransaction(
            event.transaction.hash.toHexString(),
            event.block.timestamp,
            event.block.number,
            event.transaction.from.toHexString(),
            event.params.target.toHexString()
        )

        // Update operation properties
        operation.status = "EXECUTED"
        operation.executedAt = event.block.timestamp
        operation.executedTransaction = transaction.id

        // Save the updated operation
        operation.save()
    }
}

export function handleCancelled(event: Cancelled): void {
    // Load the operation
    let operation = TimelockOperation.load(event.params.id.toHexString())

    if (operation) {
        // Update operation status
        operation.status = "CANCELLED"

        // Save the updated operation
        operation.save()
    }
}

// Block handlers have been removed as they were causing excessive processing
// If you need to update operation statuses periodically, consider using a cron job
// or implementing a more efficient approach
