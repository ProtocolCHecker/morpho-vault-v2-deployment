# Morpho Vault V2 Deployment Guide

A complete step-by-step guide to deploy your own Morpho Vault V2.

## Table of Contents

1. [Overview](#overview)
2. [Prerequisites](#prerequisites)
3. [Step 1: Project Setup](#step-1-project-setup)
4. [Step 2: Configuration](#step-2-configuration)
5. [Step 3: Deployment](#step-3-deployment)
6. [Step 4: Verification](#step-4-verification)
7. [Step 5: Post-Deployment](#step-5-post-deployment)
8. [All Features Explained](#all-features-explained)
9. [Troubleshooting](#troubleshooting)

---

## Overview

### What is a Morpho Vault V2?

A Morpho Vault V2 is an ERC-4626 compliant vault that:
- Accepts user deposits in a single asset (USDC, WETH, etc.)
- Allocates those deposits to underlying Morpho markets/vaults
- Earns yield for depositors
- Can charge performance and management fees
- Has sophisticated access control and security features

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      YOUR VAULT V2                          │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  Users deposit → Get shares → Earn yield            │   │
│  │                                                       │   │
│  │  Roles:                                              │   │
│  │    - Owner: Sets curator, sentinel, name             │   │
│  │    - Curator: Configures vault (timelocked)          │   │
│  │    - Allocator: Manages fund allocation              │   │
│  │    - Sentinel: Emergency actions                     │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                     ADAPTER LAYER                           │
│  MorphoVaultV1Adapter  or  MorphoMarketV1AdapterV2         │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                  UNDERLYING MARKETS                         │
│  Morpho Vault V1 (MetaMorpho)  or  Morpho Blue Markets     │
└─────────────────────────────────────────────────────────────┘
```

---

## Prerequisites

### 1. Install Foundry

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash

# Update to latest version
foundryup
```

### 2. Get RPC URL

You need an RPC endpoint for Base or Ethereum:

| Provider | Free Tier | URL |
|----------|-----------|-----|
| Base Public | Yes | `https://mainnet.base.org` |
| Alchemy | Yes | Sign up at alchemy.com |
| Infura | Yes | Sign up at infura.io |

### 3. Get ETH for Gas

- **Base**: ~$0.10-1 for deployment
- **Ethereum**: ~$50-200 for deployment

### 4. Choose Your Target Market

Your vault will allocate to an existing Morpho market. Options:

**Option A: Wrap a Morpho Vault V1** (Simpler)
- Find existing vaults at https://app.morpho.org/
- Example: `0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A` (Base USDC vault)

**Option B: Direct Morpho Blue Markets** (Advanced)
- Requires more configuration
- Direct access to lending markets

---

## Step 1: Project Setup

### 1.1 Navigate to Project Directory

```bash
cd /path/to/my-vault-v2-deployment
```

### 1.2 Initialize Git (Optional)

```bash
git init
```

### 1.3 Install Dependencies

```bash
# Install Foundry dependencies
forge install foundry-rs/forge-std
forge install morpho-org/vault-v2
forge install OpenZeppelin/openzeppelin-contracts
```

### 1.4 Create Environment File

```bash
cp .env.example .env
```

---

## Step 2: Configuration

Open `.env` and configure each section:

### 2.1 Network Configuration

```bash
# Choose network: "base" (cheaper) or "mainnet"
NETWORK=base

# RPC URL
BASE_RPC_URL=https://mainnet.base.org
```

### 2.2 Deployer Wallet

```bash
# Your private key (WITHOUT 0x prefix)
# This wallet pays gas and becomes temporary owner
PRIVATE_KEY=your_private_key_here
```

**Security Tips:**
- Never share your private key
- Use a fresh wallet for deployment
- Transfer ownership to multisig after deployment

### 2.3 Role Addresses

| Role | Responsibility | Recommendation |
|------|---------------|----------------|
| **OWNER** | Sets curator, sentinel, name | Multisig (Safe) |
| **CURATOR** | Configures vault | Multisig or trusted EOA |
| **ALLOCATOR** | Manages allocations | Bot or trusted EOA |
| **SENTINEL** | Emergency actions | Trusted EOA |

```bash
OWNER=0xYourMultisigAddress
CURATOR=0xYourCuratorAddress
ALLOCATOR=0xYourAllocatorAddress
SENTINEL=0xYourSentinelAddress  # Optional
```

### 2.4 Vault Information

```bash
VAULT_NAME=My USDC Vault
VAULT_SYMBOL=mvUSDC
```

### 2.5 Target Market

```bash
# The underlying vault/market your V2 vault will allocate to
VAULT_V1=0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A
```

### 2.6 Security (Timelocks)

```bash
# Timelock in seconds (0 = immediate, for testing)
# Production recommendations:
#   86400    = 1 day (minimum)
#   604800   = 7 days (standard)
#   1814400  = 21 days (high security)
TIMELOCK_DURATION=0
```

### 2.7 Fees (Optional)

```bash
# Performance fee: % of interest (max 50%)
# Example: 100000000000000000 = 10%
PERFORMANCE_FEE=0
PERFORMANCE_FEE_RECIPIENT=0x0000000000000000000000000000000000000000

# Management fee: % of assets per year (max 5%)
MANAGEMENT_FEE=0
MANAGEMENT_FEE_RECIPIENT=0x0000000000000000000000000000000000000000
```

---

## Step 3: Deployment

### 3.1 Verify Configuration

```bash
# Load environment
source .env

# Check variables are set
echo "Network: $NETWORK"
echo "Owner: $OWNER"
echo "VaultV1: $VAULT_V1"
```

### 3.2 Run Deployment

**For Base:**
```bash
forge script script/DeployVaultV2.s.sol \
  --rpc-url $BASE_RPC_URL \
  --broadcast \
  -vvvv
```

**For Ethereum Mainnet:**
```bash
forge script script/DeployVaultV2.s.sol \
  --rpc-url $MAINNET_RPC_URL \
  --broadcast \
  -vvvv
```

### 3.3 Expected Output

```
==============================================
    MORPHO VAULT V2 DEPLOYMENT SCRIPT
==============================================

PHASE 1: Deploying VaultV2 instance...
  VaultV2 deployed at: 0x...

PHASE 2: Setting temporary permissions...
  Deployer set as temporary curator

PHASE 3: Deploying adapter...
  MorphoVaultV1Adapter deployed at: 0x...

...

==============================================
       DEPLOYMENT COMPLETED SUCCESSFULLY!
==============================================

DEPLOYED CONTRACTS:
  VaultV2: 0x1234...
  Adapter: 0x5678...
```

### 3.4 Save Deployed Addresses

Write down:
- **VaultV2 Address**: `0x...`
- **Adapter Address**: `0x...`

---

## Step 4: Verification

### 4.1 Verify on Block Explorer

**For Base:**
```bash
forge verify-contract \
  --chain-id 8453 \
  --etherscan-api-key $BASESCAN_API_KEY \
  <VAULT_ADDRESS> \
  VaultV2
```

**Or verify via UI:**
1. Go to https://basescan.org/address/<VAULT_ADDRESS>
2. Click "Verify & Publish"
3. Follow the steps

### 4.2 Test Basic Functions

Using cast (Foundry CLI):

```bash
# Check vault name
cast call <VAULT_ADDRESS> "name()" --rpc-url $BASE_RPC_URL

# Check owner
cast call <VAULT_ADDRESS> "owner()" --rpc-url $BASE_RPC_URL

# Check asset
cast call <VAULT_ADDRESS> "asset()" --rpc-url $BASE_RPC_URL
```

---

## Step 5: Post-Deployment

### 5.1 Transfer Ownership to Multisig

If you deployed with an EOA and want to transfer to a multisig:

```bash
# As current owner, call setOwner
cast send <VAULT_ADDRESS> \
  "setOwner(address)" \
  <MULTISIG_ADDRESS> \
  --private-key $PRIVATE_KEY \
  --rpc-url $BASE_RPC_URL
```

### 5.2 First Deposit (Test)

```bash
# Approve vault to spend your tokens
cast send <ASSET_ADDRESS> \
  "approve(address,uint256)" \
  <VAULT_ADDRESS> \
  1000000 \
  --private-key $PRIVATE_KEY \
  --rpc-url $BASE_RPC_URL

# Deposit
cast send <VAULT_ADDRESS> \
  "deposit(uint256,address)" \
  1000000 \
  <YOUR_ADDRESS> \
  --private-key $PRIVATE_KEY \
  --rpc-url $BASE_RPC_URL
```

### 5.3 Allocate Funds (As Allocator)

```bash
# The allocator must call allocate to deploy funds to the underlying market
cast send <VAULT_ADDRESS> \
  "allocate(address,bytes,uint256)" \
  <ADAPTER_ADDRESS> \
  0x \
  1000000 \
  --private-key $ALLOCATOR_PRIVATE_KEY \
  --rpc-url $BASE_RPC_URL
```

---

## All Features Explained

### Feature 1: Role System

| Role | Can Do | Cannot Do |
|------|--------|-----------|
| **Owner** | Set curator, sentinel, name, symbol | Configure vault directly |
| **Curator** | Add adapters, set caps, fees, gates, timelocks | Allocate funds |
| **Allocator** | Allocate/deallocate funds, set max rate | Change configuration |
| **Sentinel** | Revoke pending actions, deallocate, decrease caps | Add features |

### Feature 2: Timelocks

Timelocks add a delay between proposing and executing changes:

```
1. Curator calls submit(data)  →  Action queued
2. Wait for timelock duration  →  Timer runs
3. Anyone calls execute        →  Action takes effect
```

**Timelocked Functions:**
- `addAdapter` / `removeAdapter`
- `increaseAbsoluteCap` / `increaseRelativeCap`
- `setReceiveSharesGate` / `setSendSharesGate`
- `setReceiveAssetsGate` / `setSendAssetsGate`
- `setForceDeallocatePenalty`
- `abdicate` / `increaseTimelock`

### Feature 3: Caps

Caps limit how much can be allocated to each adapter:

| Cap Type | Description | Example |
|----------|-------------|---------|
| **Absolute Cap** | Maximum amount in wei | 1,000,000 USDC |
| **Relative Cap** | % of total vault assets | 50% (0.5e18) |

### Feature 4: Gates

Gates are smart contracts that control access:

| Gate | Controls | Use Case |
|------|----------|----------|
| **receiveSharesGate** | Who can receive shares | Whitelist depositors |
| **sendSharesGate** | Who can send shares | Lock shares (vesting) |
| **receiveAssetsGate** | Who can withdraw | Whitelist withdrawers |
| **sendAssetsGate** | Who can deposit | KYC requirements |

### Feature 5: Fees

| Fee Type | Max | Charged On |
|----------|-----|------------|
| **Performance Fee** | 50% | Interest earned |
| **Management Fee** | 5%/year | Total assets |

### Feature 6: Force Deallocate

Users can force-withdraw from illiquid markets with a penalty:

```
User calls forceDeallocate(adapter, data, assets, onBehalf)
  → Assets withdrawn from adapter
  → Penalty (0-2%) charged to user
  → Remaining assets sent to user
```

### Feature 7: Liquidity Adapter

The liquidity adapter handles automatic deposit/withdrawal routing:

```
User deposits → Assets automatically allocated to liquidity adapter
User withdraws → Assets automatically deallocated from liquidity adapter
```

### Feature 8: Max Rate

Limits share price growth to prevent manipulation:

```
Share price cannot grow faster than maxRate per second
Default: 200% APR
```

### Feature 9: Abdication

Permanently disable a function:

```solidity
vault.abdicate(IVaultV2.addAdapter.selector);
// Now addAdapter can NEVER be called again
```

### Feature 10: Adapter Registry

Restricts which adapters can be used:

```
If adapterRegistry is set:
  - Only adapters in registry can be added
  - Registry cannot be changed after abdication
```

---

## Troubleshooting

### Error: "Unauthorized"

**Cause:** Wrong address calling the function
**Solution:** Check you're using the correct role's private key

### Error: "DataAlreadyPending"

**Cause:** Trying to submit the same action twice
**Solution:** Wait for first submission to execute or be revoked

### Error: "TimelockNotExpired"

**Cause:** Trying to execute before timelock duration
**Solution:** Wait until `block.timestamp >= executableAt`

### Error: "AbsoluteCapExceeded" or "RelativeCapExceeded"

**Cause:** Trying to allocate more than caps allow
**Solution:** Increase caps or allocate less

### Error: "NotAdapter"

**Cause:** Trying to allocate to an adapter not added to vault
**Solution:** First add the adapter via `addAdapter()`

### Transaction Reverts During Deployment

**Cause:** Usually insufficient gas or wrong RPC
**Solution:**
1. Check you have enough ETH
2. Verify RPC URL is correct
3. Try with `--gas-estimate-multiplier 200`

---

## Contract Addresses Reference

### Base Network

| Contract | Address |
|----------|---------|
| VaultV2Factory | `0x4501125508079A99ebBebCE205DeC9593C2b5857` |
| MorphoVaultV1AdapterFactory | `0xF42D9c36b34c9c2CF3Bc30eD2a52a90eEB604642` |
| Adapter Registry | `0x5C2531Cbd2cf112Cf687da3Cd536708aDd7DB10a` |

### Ethereum Mainnet

| Contract | Address |
|----------|---------|
| VaultV2Factory | `0xA1D94F746dEfa1928926b84fB2596c06926C0405` |
| MorphoVaultV1AdapterFactory | `0xD1B8E2dee25c2b89DCD2f98448a7ce87d6F63394` |
| MorphoMarketV1AdapterV2Factory | `0x32BB1c0D48D8b1B3363e86eeB9A0300BAd61ccc1` |
| Adapter Registry | `0x3696c5eAe4a7Ffd04Ea163564571E9CD8Ed9364e` |
| Morpho Blue | `0xBBBBBbbBBb9cc5e90e3b3Af64bdAF62C37EEFFCb` |

---

## Support

- Morpho Docs: https://docs.morpho.org/
- Morpho Discord: https://discord.gg/morpho
- GitHub Issues: https://github.com/morpho-org/vault-v2/issues
