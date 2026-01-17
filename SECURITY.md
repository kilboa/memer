# MEMER Security Policy

## 🤝 External Security Scanners & How to Interpret Their Warnings

MEMER is analyzed by several third-party security engines whose results are surfaced in tools like **DexTools**, **DexScreener**, and other DeFi dashboards. These services include:

- **GoPlus Security / Go+** – Comprehensive smart contract analysis  
- **TokenSniffer** – Automated security scanning  
- **Honeypot.is** – Protecting traders from honeypot scams  
- **Quick Intel** – Real-time threat detection  
- **Blockaid** – Transaction security monitoring  

These organizations play a critical role in the crypto ecosystem. They scan contract bytecode and configurations for patterns historically associated with scams (honeypots, abusive taxes, blacklist abuse, unrestricted upgradeability, arbitrary "god modes"). MEMER supports their mission to protect users.

### Important Distinction: What Scanners Can and Cannot See

**What scanners CAN see:**

- Bytecode patterns and function capabilities  
- Ownership structures and role assignments  
- Pause/blacklist/upgrade functions in the code  
- Transfer validation logic  
- Fee structures and calculations  

**What scanners CANNOT see:**

- Human governance processes and decision-making  
- Team intentions or commitment levels  
- Community consensus mechanisms  
- Real-world operational practices  
- Why specific features were included  

### Our Approach

MEMER has been flagged by some automated scanners. This document does **not** claim those findings are "false." Instead, it acknowledges the code capabilities that triggered the flags and explains:

1. **Why each feature exists** in the contracts  
2. **How it is constrained** by the governance model  
3. **When it would realistically be used** (and when it would not)  
4. **How to verify** behavior over time on-chain and via the MEMER app  

The goal is to preserve value and trust for $MEMER holders through transparency, not by dismissing scanner concerns.

---

## 🔒 Governance Model: MultiSig + Timelock (No DAO for Operations)

MEMER's operational security is governed by a **multi-signature timelock system**. This structure exists to protect the project against bad actors, including external attackers and compromised internal keys.

### The Chain of Control

All core MEMER contracts are owned by a **MultiSigTimelockController**, which is the on-chain owner of:

- `MemerCore` (the ERC‑20 token)  
- `MemerFeatures` (upgradeable proxy)  
- `MemerController` (upgradeable proxy)  
- `MemerUSDTierManager` (upgradeable proxy)  
- `LPTokenLocker` (liquidity locker)  

### How the Governance Process Works

Any administrative action on MEMER's core contracts requires **three sequential steps**:

**Step 1: Proposal**

- The **Deployment MultiSig** (2‑of‑4 signatures required) proposes an action on the timelock.  
- The action is submitted on-chain and becomes public immediately.  

**Step 2: Waiting Period**

- A **minimum 24‑hour delay** begins automatically.  
- The community can view the pending action on-chain (e.g., via Basescan or the MEMER app).  
- Anyone can analyze whether the proposal is legitimate and raise concerns.

**Step 3: Execution**

- After the 24‑hour window, the **Deployment MultiSig** executes the proposal on‑chain.  
- The action is permanent and recorded forever.

All sensitive actions must pass through a TimelockController. This means:

- Each action is scheduled on‑chain with a fixed delay (currently 24 hours) between scheduling and execution.
- The scheduling and execution transactions are permanently recorded on‑chain and can be inspected via block explorers or other tooling.

In practice, this means that any interested party can, with the right tools, reconstruct:

- What functions were scheduled or executed,
- Which addresses approved them (via MultiSig), and
- When they were queued and executed.

We are actively improving the human‑readable visibility of these events (e.g., custom UIs, alerts), but even without those, the underlying governance activity is fully traceable on‑chain.

### Multisig Structure: Distributed Control

The **Deployment MultiSig** that controls the timelock is a **2‑of‑4 multisig**, meaning:

- 4 independent signers control the deployment wallet.  
- Any action requires at least **2 of the 4 signers** to approve.  
- Signers are geographically and operationally distributed.  
- No single person can unilaterally approve or execute an action.

MEMER also maintains additional multisig wallets for tokenomics and fund management (Treasury, Founder, Early Contributor, Charity, Marketing, Community Rewards). These are documented in the README for transparency around allocations and vesting schedules, but they do **not** alter the core operational security described here. Only the **Deployment MultiSig** exercises control over contract operations via the timelock.

### No DAO Yet (Philanthropy Only, When Launched)

**Current status:** MEMER has **no DAO** today. All operational decisions go through the multisig + timelock process described above.

**Future philanthropy framework:** A community/DAO + philanthropy structure is planned for the future. When it launches:

- The DAO will govern **charitable allocations only** (which causes/charities receive MEMER philanthropy funds).  
- The DAO will **not** be able to bypass the multisig + timelock process.  
- The DAO will **not** be able to pause, blacklist, upgrade contracts, or change operational settings.  
- Operational security will remain under the Deployment MultiSig + timelock indefinitely.

This ensures that even with a philanthropy DAO, core contracts remain protected by the same governance safeguards.

### Governance Transparency

In the weeks following launch (January 2026), MEMER will work to:

- Make **proposed and executed operational actions** from the timelock clearly visible in the **MEMER app** at `https://app.memer.world`.  
- Mirror key governance actions into the **official Telegram channel** (`https://t.me/MemerOnBase`) so community members see when sensitive operations are scheduled or executed.

The intent is that over time:

- Any holder can open the MEMER app or join the Telegram channel and see a **human‑readable feed** of timelock proposals and executions (pause attempts, blacklist updates, upgrades, parameter changes, etc.).  

Raw on-chain data is already visible on Basescan; the MEMER app and Telegram integrations will make that information easier to consume.

---

## 🚨 Scanner Flags Explained

### Summary Table

| Flag                          | Scanner Detects                                  | Reality                                                                | Governed By                                |
| ----------------------------- | ------------------------------------------------ | ---------------------------------------------------------------------- | ------------------------------------------ |
| **"Honeypot detected"**       | Transfer restrictions / potential inability sell | Token is designed to be sellable; tiered limits + optional charity fee | Deployment MultiSig + 24h Timelock         |
| **"100% sell tax"**           | All tokens could be taken on sale                | 0% tax and 0% charity fee today; optional charity fee is disabled      | Deployment MultiSig + 24h Timelock         |
| **"Pausable contract"**       | Owner can freeze transfers                       | Pause exists; never used; reserved for critical exploits only          | Deployment MultiSig + 24h Timelock         |
| **"Has blacklist"**           | Owner can block arbitrary addresses              | Blacklist exists; used only for exploit/abuse defense, on‑chain reason | Deployment MultiSig + 24h Timelock         |
| **"Upgradeable/Proxy"**       | Logic can be changed                             | Some modules upgradeable; needed for fixes and improvements            | Deployment MultiSig + 24h Timelock + PA    |
| **"Ownership not renounced"** | Owner has control                                | Owner is timelock, not a person; 2‑of‑4 multisig + delay               | MultiSigTimelockController + Deployment MS |

---

## 🔍 Detailed Explanations

### 1. "Honeypot" / "Can't Be Sold" Flag

**What scanners detect**

Tools flag patterns that *could* prevent selling. Historically, honeypots:

- Allow users to **buy**.
- Then revert or block **sells**.

**MEMER reality**

- The token is **designed to be sellable** on Uniswap V3 and Aerodrome under normal conditions.  
- The contracts include **anti‑bot and tier‑based protections** that may restrict abusive trades (e.g., very large or rapid trades from fresh wallets), but not standard trading.  
- No pause has been activated since deployment.  
- As trading activity develops, users can independently verify real buy/sell behavior via:
  - MEMER app: `https://app.memer.world`  
  - Basescan transactions for the MEMER token  
  - DexScreener and DexTools pages listed later in this document  

**Why scanners flag this**

The MEMER ecosystem involves:

- `Pausable` functionality in `MemerCore`.  
- `MemerUSDTierManager` enforcing USD‑based wallet tiers and daily limits.  
- `MemerController` applying optional charity fees on sell‑side transfers (currently disabled).

These layers make the transfer logic more complex than a minimal ERC‑20. Simple simulation engines may hit a restricted path (e.g., a too‑large test sell from a Tier‑1 wallet) and interpret that as "cannot sell."

**When selling might be restricted**

Only in **extraordinary conditions**, such as:

- A clear, ongoing **smart contract exploit** affecting MEMER or related contracts.
- A discovered vulnerability that is being actively abused to harm holders.

In such a scenario, MEMER would be more likely to **pause** (temporarily halt transfers for everyone) while a fix is prepared, rather than silently preventing only sells.

**When selling will not be restricted**

- Not for normal market volatility.  
- Not because someone made or took profit.  
- Not for ordinary trading strategies.  
- Not arbitrarily.

**Governance protection on pause**

Any proposed pause must go through:

- 2‑of‑4 signatures on the Deployment MultiSig to schedule.  
- A **24‑hour on‑chain delay**.  
- A second 2‑of‑4 execution transaction.

This gives the community time to see the proposal and react before any pause actually takes effect.

---

### 2. "100% Sell Tax" Flag

**What scanners detect**

Some services simulate a sell and watch how many tokens the seller receives. If the output is zero or extremely low in a worst‑case path, they may label it a "100% tax" risk.

**MEMER reality**

- **Buy tax:** 0%  
- **Sell tax:** 0%  
- **Charity fee:** 0% and **currently disabled**  
- The contracts contain **optional charity fee logic** that could be turned on in the future by governance, but this is off by default.

**Charity mechanism design**

The optional charity fee:

- Would apply **only on sells** (never on buys).  
- Would route a percentage of the sell amount to a designated charity/treasury wallet.  
- Would be set and updated only via the Deployment MultiSig + timelock.  
- Has **never** been enabled to date.

Example (hypothetical, not current):

- Alice sells 1,000 MEMER.  
- Charity fee = 5%.  
- Alice receives 950 MEMER worth of output; 50 MEMER equivalent goes to the charity wallet.

**Current status**

- `charityEnabled` = `false`.  
- `charityFeePercentage` = `0`.  
- No on‑chain trades are being taxed by this mechanism.

Over time, the MEMER app will expose the live values for these parameters, so anyone can confirm that the charity fee remains disabled unless/until governance explicitly changes it.

---

### 3. Pausable Token (Emergency‑Only Control)

**What scanners detect**

`MemerCore` inherits OpenZeppelin's **Pausable** functionality. The owner (MultiSigTimelockController) can call `pause()` or `unpause()`.

**MEMER reality**

- The pause feature **exists** in the code.  
- It has **never been used** since deployment.  
- It is intended as a **last‑resort emergency brake**, not as a regular tool.  
- It is fully constrained by the Deployment MultiSig + 24‑hour timelock.

**Why pause exists**

- To provide a **circuit breaker** in the event of a critical exploit.  
- To follow a common safety pattern in audited OpenZeppelin‑based contracts.  
- To give governance the option to protect users if a severe vulnerability is discovered.

**Why pause is a "nuclear option"**

- It affects **all users**, including honest traders.  
- It is disruptive to normal market functioning.  
- It is inappropriate for routine operations or economic tinkering.

For targeted issues (e.g., a single exploit address), the blacklist (described below) is the primary tool. Pause is reserved for scenarios where the **entire system** is at immediate risk.

**When pause might be used**

- A critical vulnerability is discovered in MEMER or a core ecosystem contract.  
- That vulnerability is being actively exploited and cannot be fixed fast enough without halting transfers.  
- Governance agrees that a temporary freeze is necessary while a fix is deployed and communicated.

Even in that scenario, the timelock's 24‑hour delay means the community will see the proposal before it takes effect.

---

### 4. Blacklist Capability (Exploit & Abuse Defense Only)

**What scanners detect**

The MEMER contracts include a **blacklist** mechanism that can mark certain addresses as blacklisted, preventing them from transferring MEMER.

**MEMER reality**

- The blacklist exists.  
- It is **not** tied to sanctions/KYC/AML systems.  
- It is intended for **exploit and abuse defense**, not regulatory enforcement.  
- It is governed by the same 2‑of‑4 multisig + 24‑hour timelock as other sensitive operations.  
- Every blacklist action emits a **reasoned on‑chain event**.

**What the blacklist is not**

- Not an OFAC or sanctions integration.  
- Not connected to compliance or KYC.  
- Not a general‑purpose censorship tool.  
- Not a way to punish normal trading or unpopular opinions.

**What the blacklist is**

A narrow, defensive tool to:

1. **Stop active exploits**

   - Example: A contract or wallet is actively draining funds or exploiting a discovered bug.  
   - Governance can blacklist that address to halt the exploit while fixes are rolled out.

2. **Block clearly malicious bots**

   - Example: A bot repeatedly attacks known edge cases in trading logic in a way that harms the ecosystem.  
   - Governance can blacklist that bot to protect other participants.

3. **Protect the community from repeated attack patterns**

   - Projects have historically been forced to relaunch after repeated attacks by a single address.  
   - MEMER's blacklist exists to avoid that outcome and preserve continuity for holders.

**How blacklist changes are recorded**

Each update emits an event such as:

```solidity
event BlacklistUpdated(
    address indexed account,
    bool isBlacklisted,
    string reason,
    uint256 timestamp
);
```

This gives a permanent record of:

- Which address was affected.  
- Whether it was added or removed.  
- The stated reason.  
- When it happened.

---

### 5. Upgradeable / Proxy Contracts

**What scanners detect**

MEMER uses upgradeable proxy patterns for several components, which scanners flag as "owner can change contract logic."

**MEMER reality**

- Some modules are indeed **upgradeable**:  
  - `MemerFeatures` (UUPS proxy)  
  - `MemerController` (transparent proxy)  
  - `MemerUSDTierManager` (UUPS proxy)  
- The **core ERC‑20 token** (`MemerCore`) is not upgradeable.  
- The **ProxyAdmin** controlling upgrades is owned by the MultiSigTimelockController.  
- Every upgrade requires **Deployment MultiSig + 24‑hour timelock**.

**Why upgradeability is used**

- Allows **bug fixes** without forcing a full token migration.  
- Enables **security improvements** as new threats and best practices emerge.  
- Allows adaptation to **infrastructure changes** (DEX routers, oracles, pricing mechanisms).  
- Enables iteration on protective measures (tier rules, abuse-detection thresholds) as real data arrives.

**Trust trade‑off**

- Upgradeable contracts always introduce a trust assumption: governance could change logic in the future.  
- MEMER mitigates this by:
  - Requiring multi‑signature approvals.  
  - Enforcing a hard timelock delay.  
  - Planning to publish human‑readable change logs via the MEMER app and Telegram.

---

### 6. "Ownership Not Renounced" Flag

**What scanners detect**

The contracts have an `owner` that is not `address(0)`, so ownership has not been "renounced."

**MEMER reality**

- The owner is **not** a single EOA.  
- The owner is the **MultiSigTimelockController** contract.  
- Control requires:
  - 2‑of‑4 signatures on the Deployment MultiSig, and  
  - A 24‑hour timelock delay before execution.

**Why ownership is not renounced**

Renouncing ownership would:

- Prevent fixing critical bugs after deployment.  
- Remove the ability to pause during a severe exploit.  
- Eliminate blacklist capabilities for abuse defense.  
- Lock in all parameter settings forever, regardless of future conditions.

Instead, MEMER chooses a **governed owner**:

- Still has the ability to react to issues.  
- Still can improve protections.  
- Must act through a multi‑signature + timelocked process.  
- Is fully observable on-chain.

---

## 🛡️ MEMER's Unique Protections

### 1. Multi‑Signature Distributed Control

- 4 independent signers on the Deployment MultiSig.  
- Any governance action requires 2 signatures.  
- No single person can act alone.  
- Keys can be geographically separated and stored on different hardware wallets.

This design drastically increases the difficulty of compromising control.

### 2. 24‑Hour Timelock Delay

Every sensitive operation follows:

```
T = 0:   Proposal submitted by Deployment MultiSig → visible on-chain
T = 0–24h: Public delay → community can inspect and respond
T ≥ 24h: Execution by Deployment MultiSig → change takes effect
```

This gives:

- Time for holders to review proposals.  
- Time to raise concerns in Telegram, X, or other channels.  
- Time to exit positions if they disagree with a proposed change.

### 3. Liquidity Locking

**Initial DEX Liquidity Locked 100%**

At launch, **400,000,000 MEMER** (40% of the 1B total supply) is provided as liquidity:

- **320,000,000 MEMER** on Uniswap V3 → issued as a **Uniswap V3 LP NFT**.  
- **80,000,000 MEMER** on Aerodrome → issued as standard **ERC‑20 LP tokens**.

**All of these LP positions (100% of the initial DEX liquidity) are deposited into the `LPTokenLocker` contract.**

**Phased unlock schedule**

Configured once at deployment:

- **First unlock (~5 months after deployment)**  
  - 25% of each ERC‑20 LP position (Aerodrome) becomes withdrawable.  
  - Uniswap V3 NFT remains locked.

- **Second unlock (~6 months after deployment)**  
  - Remaining 75% of ERC‑20 LP becomes withdrawable.  
  - Uniswap V3 LP NFT becomes withdrawable.  

There is **no ability to withdraw any LP before approximately 5 months** after deployment. All unlocks are subject to the same governance constraints (Deployment MultiSig + timelock) as other sensitive actions.

### 4. Team & Contributor Vesting

**Founder allocation (100M MEMER, 10% of supply)**

- Divided into three schedules (~33.33%, 33.33%, 33.34%).  
- Cliffs at approximately:
  - 4 months after deployment,  
  - 5 months after deployment,  
  - 6 months after deployment.  
- When each cliff is reached, that tranche becomes fully claimable (no further linear vesting).

**Early contributor allocation (50M MEMER, 5% of supply)**

- Uses the same **4 / 5 / 6 month** three‑tranche model, applied per beneficiary.

Vesting is managed by the `MemerVesting` contract, with key operations gated via the timelock.

### 5. USD‑Based Tier System

To reduce bot and whale abuses, MEMER uses a **USD‑based wallet tier system**:

- New wallets start in lower tiers with smaller daily limits.  
- Over time and with holding behavior, wallets "graduate" to higher tiers with larger limits.  
- Tiers are based on:
  - Holding duration,  
  - MEMER balance,  
  - Effective USD value via price feeds.

This aims to:

- Reduce immediate, large dumps from newly created wallets.  
- Encourage longer‑term holding.  
- Make flash‑launch manipulations more difficult.

### 6. Flash‑Loan Resistance

Tier eligibility and some limits account for **time dimension** (e.g., minimum holding time), making one‑block flash‑loan style attacks less effective against MEMER's trading constraints.

---

## 📋 Smart Contract Security Measures

### Code Quality Standards

- Uses **OpenZeppelin** libraries for ERC‑20, access control, pausing, and proxy patterns.  
- Employs **custom errors** for clear, gas‑efficient reverts.  
- Uses **NatSpec documentation** to describe behavior of public functions.  
- Critical external‑facing functions are protected by **ReentrancyGuard** where appropriate.  
- Testing is performed with the **Foundry** toolchain.

### Internal Review

Internal review has covered:

- `MemerCore` (token logic, pause/blacklist mechanics).  
- `MemerController` (transfer validation, charity fee paths).  
- `MemerFeatures` (feature toggles, whitelisting, distribution tools).  
- `MemerUSDTierManager` (tier calculations, pricing, oracle integration).  
- `MultiSigTimelockController` (role assignments, state machine correctness).  
- `LPTokenLocker` (unlock schedule validation and asset accounting).  

An external professional audit is planned after launch, once the ecosystem and parameters stabilize.

---

## 🌐 How to Verify Behavior On‑Chain

The MEMER app at **`https://app.memer.world`** is being built to expose key security‑relevant values directly in a friendly UI, including:

- Whether the token is paused.  
- Current charity fee configuration (enabled/disabled, percentage).  
- Ownership and controller addresses.  
- Current wallet tier and major limits.  
- Governance activity (scheduled and executed timelock operations).

Advanced users can also:

- Inspect contract code and events on Basescan.  
- Manually call view functions such as:
  - `paused()` on `MemerCore`.  
  - `charityEnabled()` and `charityFeePercentage()` on `MemerFeatures`.  
  - `owner()` on `MemerCore`.  
  - Tier query functions on `MemerUSDTierManager`.  

As trading volume grows, trading behavior can be observed via:

- DEX Screener (Uniswap low‑fee pool):  
  `https://dexscreener.com/base/0xf66F158dAfCDb37e7F3a3d76151Ed076941c17dB`  

- DexTools (Uniswap low‑fee pool):  
  `https://www.dextools.io/app/token/memer`  

- DexTools (Aerodrome pair):  
  `https://www.dextools.io/app/base/pair-explorer/0xe87e34f27aa4aa66f07ddfea60044779db7ca9a0`  

These external dashboards provide an independent view of liquidity, price, and trade history.

---

## 🤝 Community Contributions & Early Contributors

MEMER welcomes **good‑faith contributions** across:

- Smart contract and app development  
- Security review and testing  
- Design and branding  
- Community building, marketing, and content  

Rather than a formal, pre‑priced bug bounty table, MEMER intends to:

- Recognize meaningful early contributions.  
- Use MEMER tokens to reward impactful work where appropriate.  
- Prioritize contributors who act responsibly and collaboratively with the project.

Anyone interested in contributing (security or otherwise) is encouraged to reach out via the contact methods below.

---

## 📞 Contact & Official Channels

**Primary contact**

- **Email:** `contact@memer.world`  

**Official app**

- **MEMER App:** `https://app.memer.world`  

**Community**

- **Telegram:** `https://t.me/MemerOnBase`  

Additional social and community channels may be announced in the future via the app and Telegram.

---

## ⚠️ Disclaimers

### Use at Your Own Risk

MEMER is experimental technology. Cryptocurrency usage and investment carry inherent risks:

- Smart contract bugs may exist despite careful design and review.  
- Market volatility can result in significant losses.  
- Regulatory changes may affect legality or functionality.  
- Infrastructure providers (DEXs, RPCs, oracles) can fail or change.  
- Past performance does not guarantee future results.

Always perform your own research and **never commit more value than you can afford to lose**.

### No Guarantees

While MEMER implements a variety of security measures:

- No system can be guaranteed 100% secure.  
- Unknown vulnerabilities may be discovered after deployment.  
- Governance decisions may not align with every individual's preferences.  
- This document reflects the current architecture and intent; details may evolve over time.

### Not Financial Advice

MEMER is positioned as a community and philanthropy‑oriented meme token:

- It is **not** being offered as an investment contract.  
- There is no promise of profit or price appreciation.  
- There is no guaranteed return, yield, or cash flow.  
- Utility, culture, and charitable initiatives are the primary focus.

Participation in MEMER, whether holding or contributing, should be based on an understanding of these realities.

---

## 📚 Related Documentation

- **README.md** – Project overview, tokenomics, and getting started information.

Additional documents may be published over time as the project matures.

---

**Last Updated:** January 15, 2026  
**Version:** 2.2.0  
**Status:** Production Draft

**Transparency builds trust. Trust builds community. Community changes the world.**
