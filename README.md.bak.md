# 🎭 MEMER Token
### Philanthropy Meets Memes on Base L2

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Solidity](https://img.shields.io/badge/Solidity-0.8.22-blue)](https://soliditylang.org/)
[![Base Network](https://img.shields.io/badge/Network-Base-blue)](https://base.org/)
[![Open Source](https://img.shields.io/badge/Code-Open%20Source-green)](https://github.com/kilboa/MemerCoin)

> **A meme coin with a charitable heart ❤️**

**Contract:** `0xf66f158dafcdb37e7f3a3d76151ed076941c17db` on Base  
**Total Supply:** 1,000,000,000 MEMER  
**Tax:** 0% buy, 0% sell  
**Governance:** 2-of-3 MultiSig + 48hr Timelock

---

## 🤝 A Message to Security Researchers

**We deeply appreciate the security organizations protecting crypto:**

- **Go+ Security / GoPlus** - Comprehensive smart contract analysis
- **Token Sniffer** - Automated security scanning
- **Honeypot.is** - Protecting traders from scams
- **Quick Intel** - Real-time threat detection
- **Blockaid** - Transaction security monitoring

With so many bad actors in the crypto space, these automated scanners provide an **essential service**. We fully support their mission to protect users.

### Understanding Our Security Model

MEMER has been flagged by some automated scanners. We understand why - and we want to explain our **deliberate design choices**.

**We were intentional about every security feature in our contract.** We understood the tradeoffs and accepted that strict code analysis might flag certain patterns. Our hope is to establish trust through transparency and explanation.

---

## 🚨 Scanner Flags Explained

| Scanner Flag | Reality | Verification |
|-------------|---------|--------------|
| ❌ "Honeypot detected" | **FALSE** - Fully tradeable | [View active trading on Basescan](https://basescan.org/token/0xf66f158dafcdb37e7f3a3d76151ed076941c17db) |
| ❌ "100% sell tax" | **FALSE** - 0% tax, 0% charity fee | Check `charityFeePercentage()` on contract |
| ❌ "Not open source" | **FALSE** - You're reading it! | Full source code on GitHub |
| ⚠️ "Pausable contract" | **TRUE** but never used | [0 pause events since deployment](https://basescan.org/address/0xf66f158dafcdb37e7f3a3d76151ed076941c17db#events) |
| ⚠️ "Has blacklist" | **TRUE** for regulatory compliance | All actions transparent on-chain |
| ⚠️ "Ownership not renounced" | **MISLEADING** - Owner is TimelockController | 2-of-3 MultiSig + 48hr delay |

📖 **Full explanations:** [SECURITY.md](./SECURITY.md)

---

## 💡 What Makes MEMER Different

### The Problem with Meme Coins
Most meme coins are pure speculation with no underlying value. They pump, dump, and leave communities with nothing.

### The MEMER Solution

We didn't just worry about external threats - **we built unique protections against bad actors:**

✅ **Tier Management System** - USD-based limits prevent manipulation  
✅ **Global Wallet Limits** - Prevents whale dominance (2% max wallet)  
✅ **LP Token Locking** - 80% liquidity locked for 12+ months  
✅ **Team Token Vesting** - 3+3 vesting schedule (locked 4-6 months)  
✅ **MultiSig + Timelock** - 2-of-3 approval + 48hr public review  
✅ **Flash Loan Protection** - 24-hour holding requirement for governance  
✅ **Human Verification** - Gitcoin Passport prevents Sybil attacks

**We care deeply about preserving value and trust for $MEMER token holders.**

---

## 🎯 Project Overview

MEMER is a philanthropy-focused ERC-20 token on Base L2 that combines the viral appeal of meme coins with meaningful charitable impact through democratic governance.

### Key Features

- **Zero Tax Trading** - No buy tax, no sell tax
- **Optional Charity Mechanism** - Community can vote to enable (currently 0%)
- **Democratic Governance** - Human-verified voting via Gitcoin Passport
- **Transparent Operations** - All governance actions require 48hr public review
- **Security First** - MultiSig + Timelock + LP locking

### Mission

Enable the crypto community to make real charitable impact through democratic governance while maintaining zero-tax trading and robust security.

---

## 📊 Token Economics

### Distribution

| Allocation | Amount | Percentage | Status |
|-----------|--------|------------|--------|
| Public Sale | 550M | 55% | Circulating |
| Liquidity (Locked) | 300M | 30% | Locked 12+ months |
| Team (Vesting) | 100M | 10% | 3+3 vesting (4-6 months) |
| Contributors (Vesting) | 50M | 5% | 3+3 vesting (4-6 months) |

### Vesting Schedule

**3+3 Cliff Model:**
- Months 1-3: 100% locked (cliff period)
- Month 4: 33.33% released
- Month 5: 33.33% released  
- Month 6: 33.34% released

**Purpose:** Aligns team incentives with long-term project success.

### Trading Rules

- **Buy Tax:** 0%
- **Sell Tax:** 0%
- **Charity Fee:** 0% (can be enabled by DAO vote)
- **Max Transaction:** 1% of total supply
- **Max Wallet:** 2% of total supply

---

## 🔒 Security Philosophy

### Pause Function: The Nuclear Option We'll Never Use

Yes, MemerCore inherits a pause function. Here's our position:

**Why It Exists:**
- Emergency circuit breaker for catastrophic smart contract exploits
- Industry standard safety pattern in OpenZeppelin contracts
- Insurance policy against unknown vulnerabilities

**Why We Won't Use It:**
- Too broad - affects all users, not just bad actors
- Blacklist is more surgical for specific threats
- Community prefers targeted responses
- **Governance formally commits to never activating**

**The Proof:**
- [View Basescan events](https://basescan.org/address/0xf66f158dafcdb37e7f3a3d76151ed076941c17db#events) - 0 pause events
- Call `paused()` on contract - returns `false`
- Owner is TimelockController - requires 2-of-3 MultiSig + 48hr delay

> It's like having a fire extinguisher - required by building code, but success means never needing it.

### Charity Fee: Community-Driven Philanthropy

**Current Status:** 0% charity fee

**Our Strategy:**
1. Launch with 0% fee - prove we're not a cash grab
2. Build community trust through actions
3. Let DAO vote on IF and WHEN to enable philanthropy
4. If enabled, only applies to SELLS (never buys)
5. **Plan: Keep 0% indefinitely unless community votes otherwise**

**Why Scanners Flag This:**
Automated tools see charity fee calculation code and misread it as "100% sell tax." Reality: The code exists but the fee is 0%.

**Verify Yourself:**
- Call `charityFeePercentage()` on MemerFeatures → Returns `0`
- Review recent trades on Basescan → No fees deducted

### Blacklist: Regulatory Compliance Only

**Legitimate Use Cases:**
1. **OFAC Sanctioned Addresses** - Legal requirement
2. **Proven Illegal Activity** - Law enforcement requests
3. **Smart Contract Exploits** - Active threats to ecosystem

**What Blacklist Is NOT Used For:**
- ❌ Censoring criticism
- ❌ Arbitrary blocking
- ❌ Punishing trading decisions
- ❌ Market manipulation

**Transparency Commitment:**
Every blacklist action emits an on-chain event with detailed reason. All actions require 2-of-3 MultiSig approval + 48hr Timelock delay.

---

## 🏗️ Smart Contracts

### Core Architecture

```
MemerCore (Token)
    ↓
MemerController (Orchestration)
    ↓
┌────────────────┬───────────────────┬────────────────┐
↓                ↓                   ↓                ↓
MemerFeatures    MemerUSDTierManager MemerCharityDAO  MultiSig+Timelock
(Trading Rules)  (USD-based tiers)   (Governance)     (Security)
```

### Deployed Contracts (Base Mainnet)

| Contract | Address | Verified |
|----------|---------|----------|
| MemerCore | `0xf66f158dafcdb37e7f3a3d76151ed076941c17db` | ✅ |
| MemerController | View deployment-details-8453.json | ✅ |
| MemerFeatures | View deployment-details-8453.json | ✅ |
| TimelockController | View deployment-details-8453.json | ✅ |
| MultiSigWallet | View deployment-details-8453.json | ✅ |
| LPTokenLocker | View deployment-details-8453.json | ✅ |

**Full contract documentation:** [CONTRACTS.md](./CONTRACTS.md)

---

## 🚀 Getting Started

### For Token Holders

**1. Get MEMER Tokens**
- Buy on [Uniswap V3](https://app.uniswap.org/)
- Buy on [Aerodrome](https://aerodrome.finance/)

**2. Verify Your Humanity**
- Get [Gitcoin Passport](https://passport.gitcoin.co/)
- Connect to MEMER DAO

**3. Participate in Governance**
- Vote on charity proposals
- Propose new initiatives
- Track community impact

### For Developers

**Clone Repository:**
```bash
git clone https://github.com/kilboa/MemerCoin.git
cd MemerCoin
```

**Install Dependencies:**
```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Install project dependencies
forge install
```

**Run Tests:**
```bash
forge test
forge coverage
```

**Build Contracts:**
```bash
forge build
```

---

## 🌐 Verification Resources

### Contract Verification

- **Basescan:** [View Contract](https://basescan.org/address/0xf66f158dafcdb37e7f3a3d76151ed076941c17db)
- **Source Code:** [GitHub](https://github.com/kilboa/MemerCoin)
- **Trading Activity:** [DEX Screener](https://dexscreener.com/base/0xf66f158dafcdb37e7f3a3d76151ed076941c17db)

### Live Verification

**Verify our commitments on-chain:**

```javascript
// Call these functions on Basescan:
memerCore.paused()                      // Returns: false (never paused)
memerFeatures.charityFeePercentage()    // Returns: 0 (no charity fee)
memerCore.owner()                       // Returns: TimelockController address

// Check event history:
// Filter for "Paused" events → 0 results
// Filter for "BlacklistUpdated" events → Transparent reasons
```

---

## 📚 Documentation

- **[SECURITY.md](./SECURITY.md)** - Detailed security model and scanner flag explanations
- **[CONTRACTS.md](./CONTRACTS.md)** - Complete contract architecture
- **[AUDIT.md](./AUDIT.md)** - Security assessments and vulnerability resolutions
- **[CONTRIBUTING.md](./CONTRIBUTING.md)** - Development guidelines

---

## 🐛 Bug Bounty Program

We take security seriously and offer rewards for responsible disclosure.

### Rewards

| Severity | Reward | Example |
|----------|--------|---------|
| Critical | $10,000 - $50,000 | Unauthorized token minting |
| High | $5,000 - $10,000 | Bypass security controls |
| Medium | $1,000 - $5,000 | Information disclosure |
| Low | $100 - $1,000 | Minor logic errors |

**Report vulnerabilities:** security@memer.world

See [SECURITY.md](./SECURITY.md#bug-bounty-program) for full details.

---

## 🌐 Community

- **Website:** [https://memer.world](https://memer.world)
- **App:** [https://app.memer.world](https://app.memer.world)
- **Twitter:** [@MemerToken](https://twitter.com/MemerToken)
- **Discord:** [Join Community](https://discord.gg/memer)
- **Telegram:** [t.me/MemerToken](https://t.me/MemerToken)

---

## 🤝 Contributing

We welcome contributions! Please read our [Contributing Guidelines](./CONTRIBUTING.md) before submitting PRs.

**Development Workflow:**
1. Fork the repository
2. Create feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit pull request

---

## 📜 License

This project is licensed under the MIT License - see the [LICENSE](./LICENSE) file for details.

---

## ⚠️ Disclaimer

MEMER is experimental technology. Cryptocurrency investments carry inherent risks:
- Smart contract bugs may exist despite audits
- Market volatility can result in losses
- Regulatory changes may impact functionality
- **Always do your own research (DYOR)**

---

## 🙏 Acknowledgments

Built with ❤️ by the MEMER community

Special thanks to:
- **[OpenZeppelin](https://www.openzeppelin.com/)** - Secure contract implementations
- **[Foundry](https://book.getfoundry.sh/)** - Development toolkit
- **[Base](https://base.org/)** - L2 infrastructure
- **[Gitcoin](https://gitcoin.co/)** - Human verification
- **The Security Community** - Keeping crypto safe

---

**Transparency builds trust. Trust builds community. Community changes the world.** 🎭❤️

---

**Last Updated:** January 14, 2026  
**Version:** 1.0.0
