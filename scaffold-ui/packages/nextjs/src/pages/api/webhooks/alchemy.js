import crypto from 'crypto';
import { subgraphClient } from '../../../utils/MultiSubgraphClient';
import { multiProviderRPC } from '../../../utils/MultiProviderRPC';

/**
 * Alchemy Webhook Handler
 * Processes real-time blockchain events from Alchemy webhooks
 */

// Webhook event processors
const eventProcessors = {
    ADDRESS_ACTIVITY: processAddressActivity,
    MINED_TRANSACTION: processMinedTransaction,
    DROPPED_TRANSACTION: processDroppedTransaction,
    NFT_ACTIVITY: processNFTActivity
};

// Event thresholds for notifications
const NOTIFICATION_THRESHOLDS = {
    LARGE_TRANSFER_USD: parseFloat(process.env.LARGE_SWAP_THRESHOLD_USD) || 10000,
    PRICE_CHANGE_PERCENTAGE: parseFloat(process.env.PRICE_CHANGE_ALERT_PERCENTAGE) || 10,
    LIQUIDITY_CHANGE_USD: parseFloat(process.env.LIQUIDITY_CHANGE_THRESHOLD) || 500000
};

// In-memory event cache for deduplication (in production, use Redis)
const eventCache = new Map();
const CACHE_TTL = 300000; // 5 minutes

export default async function handler(req, res) {
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    try {
        // Verify webhook signature
        const isValid = verifyWebhookSignature(req);
        if (!isValid) {
            console.error('Invalid webhook signature');
            return res.status(401).json({ error: 'Invalid signature' });
        }

        const webhookData = req.body;
        console.log(`📨 Received webhook: ${webhookData.type} (ID: ${webhookData.id})`);

        // Check for duplicate events
        if (isDuplicateEvent(webhookData.id)) {
            console.log(`⚠️ Duplicate event detected: ${webhookData.id}`);
            return res.status(200).json({ status: 'duplicate', message: 'Event already processed' });
        }

        // Cache event ID to prevent duplicates
        cacheEventId(webhookData.id);

        // Process the webhook event
        const processor = eventProcessors[webhookData.type];
        if (!processor) {
            console.warn(`⚠️ Unknown webhook type: ${webhookData.type}`);
            return res.status(200).json({ status: 'ignored', message: 'Unknown event type' });
        }

        const result = await processor(webhookData);

        // Log successful processing
        console.log(`✅ Successfully processed webhook: ${webhookData.type}`);

        return res.status(200).json({
            status: 'success',
            message: 'Webhook processed successfully',
            eventId: webhookData.id,
            result
        });

    } catch (error) {
        console.error('❌ Webhook processing error:', error);

        // Return success to prevent Alchemy retries for application errors
        return res.status(200).json({
            status: 'error',
            message: 'Internal processing error',
            error: error.message
        });
    }
}

/**
 * Verify webhook signature using HMAC-SHA256
 */
function verifyWebhookSignature(req) {
    const signature = req.headers['x-alchemy-signature'];
    const webhookSecret = process.env.ALCHEMY_WEBHOOK_SECRET;

    if (!signature || !webhookSecret) {
        console.error('Missing signature or webhook secret');
        return false;
    }

    try {
        const body = JSON.stringify(req.body);
        const expectedSignature = crypto
            .createHmac('sha256', webhookSecret)
            .update(body, 'utf8')
            .digest('hex');

        const providedSignature = signature.replace('0x', '');

        return crypto.timingSafeEqual(
            Buffer.from(expectedSignature, 'hex'),
            Buffer.from(providedSignature, 'hex')
        );
    } catch (error) {
        console.error('Signature verification error:', error);
        return false;
    }
}

/**
 * Check if event has already been processed
 */
function isDuplicateEvent(eventId) {
    return eventCache.has(eventId);
}

/**
 * Cache event ID to prevent duplicate processing
 */
function cacheEventId(eventId) {
    eventCache.set(eventId, Date.now());

    // Clean up old cache entries
    const now = Date.now();
    for (const [id, timestamp] of eventCache.entries()) {
        if (now - timestamp > CACHE_TTL) {
            eventCache.delete(id);
        }
    }
}

/**
 * Process address activity events (token transfers, interactions)
 */
async function processAddressActivity(webhookData) {
    const { event } = webhookData;
    const activities = event.activity || [];

    const processedActivities = [];

    for (const activity of activities) {
        try {
            // Enrich activity data
            const enrichedActivity = await enrichActivityData(activity);

            // Check if this activity meets notification thresholds
            const notifications = await checkNotificationThresholds(enrichedActivity);

            // Send notifications if needed
            if (notifications.length > 0) {
                await sendNotifications(notifications, enrichedActivity);
            }

            processedActivities.push({
                ...enrichedActivity,
                notifications: notifications.length
            });

        } catch (error) {
            console.error(`Error processing activity: ${activity.hash}`, error);
        }
    }

    return {
        type: 'ADDRESS_ACTIVITY',
        processed: processedActivities.length,
        activities: processedActivities
    };
}

/**
 * Process mined transaction events
 */
async function processMinedTransaction(webhookData) {
    const { event } = webhookData;
    const transaction = event.transaction;

    try {
        // Get transaction details from RPC
        const txDetails = await multiProviderRPC.getTransactionReceipt(transaction.hash);

        // Check if this is a significant transaction
        const isSignificant = await isSignificantTransaction(txDetails);

        if (isSignificant) {
            const notifications = [{
                type: 'transaction_mined',
                priority: 'medium',
                channels: ['discord']
            }];

            await sendNotifications(notifications, {
                type: 'MINED_TRANSACTION',
                hash: transaction.hash,
                blockNumber: transaction.blockNumber,
                status: transaction.status,
                gasUsed: transaction.gasUsed
            });
        }

        return {
            type: 'MINED_TRANSACTION',
            hash: transaction.hash,
            significant: isSignificant
        };

    } catch (error) {
        console.error(`Error processing mined transaction: ${transaction.hash}`, error);
        return {
            type: 'MINED_TRANSACTION',
            hash: transaction.hash,
            error: error.message
        };
    }
}

/**
 * Process dropped transaction events
 */
async function processDroppedTransaction(webhookData) {
    const { event } = webhookData;
    const transaction = event.transaction;

    // Log dropped transaction for monitoring
    console.warn(`🚫 Transaction dropped: ${transaction.hash}`);

    return {
        type: 'DROPPED_TRANSACTION',
        hash: transaction.hash,
        reason: 'Transaction dropped from mempool'
    };
}

/**
 * Process NFT activity events
 */
async function processNFTActivity(webhookData) {
    const { event } = webhookData;

    // For now, just log NFT activity
    console.log(`🖼️ NFT Activity detected:`, event);

    return {
        type: 'NFT_ACTIVITY',
        processed: true
    };
}

/**
 * Enrich activity data with additional context
 */
async function enrichActivityData(activity) {
    try {
        // Get current token price for USD calculations
        const tokenPrice = await getTokenPrice(activity.rawContract?.address);

        // Calculate USD value
        const usdValue = tokenPrice ? calculateUSDValue(activity.value, activity.rawContract?.decimals, tokenPrice) : null;

        // Get address labels/names if available
        const fromLabel = await getAddressLabel(activity.fromAddress);
        const toLabel = await getAddressLabel(activity.toAddress);

        return {
            ...activity,
            usdValue,
            tokenPrice,
            fromLabel,
            toLabel,
            timestamp: Date.now()
        };

    } catch (error) {
        console.error('Error enriching activity data:', error);
        return {
            ...activity,
            timestamp: Date.now()
        };
    }
}

/**
 * Check if activity meets notification thresholds
 */
async function checkNotificationThresholds(activity) {
    const notifications = [];

    // Large transfer threshold
    if (activity.usdValue && activity.usdValue >= NOTIFICATION_THRESHOLDS.LARGE_TRANSFER_USD) {
        notifications.push({
            type: 'large_transfer',
            priority: 'high',
            channels: ['discord', 'email'],
            threshold: NOTIFICATION_THRESHOLDS.LARGE_TRANSFER_USD
        });
    }

    // Add more threshold checks here
    // - Whale wallet activity
    // - Contract interactions
    // - Unusual patterns

    return notifications;
}

/**
 * Send notifications through various channels
 */
async function sendNotifications(notifications, activityData) {
    for (const notification of notifications) {
        try {
            if (notification.channels.includes('discord')) {
                await sendDiscordNotification(notification, activityData);
            }

            if (notification.channels.includes('email')) {
                await sendEmailNotification(notification, activityData);
            }

            // Add more notification channels as needed

        } catch (error) {
            console.error(`Error sending ${notification.type} notification:`, error);
        }
    }
}

/**
 * Send Discord webhook notification
 */
async function sendDiscordNotification(notification, activityData) {
    const discordWebhookUrl = process.env.DISCORD_WEBHOOK_URL;
    if (!discordWebhookUrl) {
        console.warn('Discord webhook URL not configured');
        return;
    }

    let embed;

    switch (notification.type) {
        case 'large_transfer':
            embed = createLargeTransferEmbed(activityData);
            break;
        case 'transaction_mined':
            embed = createTransactionMinedEmbed(activityData);
            break;
        default:
            embed = createGenericEmbed(activityData);
    }

    const message = {
        embeds: [embed]
    };

    try {
        const response = await fetch(discordWebhookUrl, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json'
            },
            body: JSON.stringify(message)
        });

        if (!response.ok) {
            throw new Error(`Discord API error: ${response.status}`);
        }

        console.log(`✅ Discord notification sent: ${notification.type}`);

    } catch (error) {
        console.error('Discord notification error:', error);
        throw error;
    }
}

/**
 * Create Discord embed for large transfers
 */
function createLargeTransferEmbed(activity) {
    const amount = formatTokenAmount(activity.value, activity.rawContract?.decimals);
    const usdValue = formatUSDValue(activity.usdValue);

    return {
        title: "🐋 Large MEMER Transfer Detected",
        description: `${amount} MEMER (${usdValue}) transferred`,
        color: 0x00ff00,
        fields: [
            {
                name: "From",
                value: activity.fromLabel || formatAddress(activity.fromAddress),
                inline: true
            },
            {
                name: "To",
                value: activity.toLabel || formatAddress(activity.toAddress),
                inline: true
            },
            {
                name: "Transaction",
                value: `[View on BaseScan](https://basescan.org/tx/${activity.hash})`,
                inline: false
            }
        ],
        timestamp: new Date().toISOString(),
        footer: {
            text: "MEMER Ecosystem Monitor"
        }
    };
}

/**
 * Create Discord embed for mined transactions
 */
function createTransactionMinedEmbed(activity) {
    return {
        title: "⛏️ Significant Transaction Mined",
        description: `Transaction ${formatAddress(activity.hash)} has been mined`,
        color: 0x0099ff,
        fields: [
            {
                name: "Block Number",
                value: parseInt(activity.blockNumber, 16).toString(),
                inline: true
            },
            {
                name: "Status",
                value: activity.status === 'SUCCESS' ? '✅ Success' : '❌ Failed',
                inline: true
            },
            {
                name: "Gas Used",
                value: parseInt(activity.gasUsed, 16).toLocaleString(),
                inline: true
            }
        ],
        timestamp: new Date().toISOString(),
        footer: {
            text: "MEMER Ecosystem Monitor"
        }
    };
}

/**
 * Create generic Discord embed
 */
function createGenericEmbed(activity) {
    return {
        title: "📊 MEMER Activity Detected",
        description: `New activity detected in the MEMER ecosystem`,
        color: 0xffaa00,
        timestamp: new Date().toISOString(),
        footer: {
            text: "MEMER Ecosystem Monitor"
        }
    };
}

/**
 * Send email notification (placeholder)
 */
async function sendEmailNotification(notification, activityData) {
    // TODO: Implement email notifications using SendGrid or similar
    console.log(`📧 Email notification would be sent: ${notification.type}`);
}

/**
 * Utility functions
 */

async function getTokenPrice(tokenAddress) {
    // TODO: Implement price fetching from DEX or price API
    return null;
}

function calculateUSDValue(value, decimals, price) {
    if (!value || !decimals || !price) return null;

    const tokenAmount = parseFloat(value) / Math.pow(10, decimals);
    return tokenAmount * price;
}

async function getAddressLabel(address) {
    // TODO: Implement address labeling (ENS, known contracts, etc.)
    return null;
}

async function isSignificantTransaction(txDetails) {
    // TODO: Implement significance detection logic
    return false;
}

function formatTokenAmount(value, decimals = 18) {
    const amount = parseFloat(value) / Math.pow(10, decimals);
    return amount.toLocaleString(undefined, { maximumFractionDigits: 2 });
}

function formatUSDValue(value) {
    if (!value) return 'N/A';
    return `$${value.toLocaleString(undefined, { maximumFractionDigits: 2 })}`;
}

function formatAddress(address) {
    if (!address) return 'N/A';
    return `${address.slice(0, 6)}...${address.slice(-4)}`;
}
