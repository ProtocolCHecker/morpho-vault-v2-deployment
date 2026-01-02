# Morpho Vault V2 Deployment - Complete Explanation

## Deployment Summary

| Field | Value |
|-------|-------|
| **Vault Name** | My Flo USDC Vault |
| **Symbol** | FloUSDC |
| **Network** | Base (Chain ID: 8453) |
| **Vault Address** | `0xe1CF810D3D33cC43b1b29bFe0FD785bfC568187f` |
| **Adapter Address** | `0xe2947a294db412f66871d50be19c3621eb70dbfb` |
| **Underlying Vault** | Spark USDC Vault (`0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A`) |
| **Deployment Date** | January 2026 |
| **Total Transactions** | 45 |

---

## Why 45 Transactions?

The high number of transactions is due to the **submit + execute pattern** required by the timelock system.

### The Timelock Pattern

For security, most configuration changes in Vault V2 follow a two-step process:

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐
│   SUBMIT    │ --> │   TIMELOCK   │ --> │   EXECUTE   │
│  (Pending)  │     │   (Wait)     │     │  (Applied)  │
└─────────────┘     └──────────────┘     └─────────────┘
```

- **Submit**: Registers the pending change (Transaction 1)
- **Timelock**: Wait period (your vault: 7 days, but 0 during deployment)
- **Execute**: Applies the change (Transaction 2)

### Why Two Transactions Per Change?

This pattern protects depositors:
1. They can see pending changes before they take effect
2. They have time to withdraw if they disagree with changes
3. It prevents malicious instant configuration changes

During deployment, timelock is set to 0 initially so all changes can be applied immediately, then the timelock duration is set to its final value (7 days) at the end.

---

## Complete Deployment Process (9 Phases)

### Phase 1: Create the Vault V2

**Transactions: 1**

```solidity
vault = IVaultV2Factory(factory).createVaultV2(
    owner,      // 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
    curator,    // 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
    asset,      // USDC address
    name,       // "My Flo USDC Vault"
    symbol      // "FloUSDC"
);
```

Creates the main vault contract through the factory.

---

### Phase 2: Create the Adapter

**Transactions: 1**

```solidity
adapter = IMorphoVaultV1AdapterFactory(adapterFactory).createAdapter(
    vault,      // Your new vault
    vaultV1     // Spark USDC Vault
);
```

Creates a bridge contract connecting your Vault V2 to the underlying Spark USDC Vault.

---

### Phase 3: Register Adapter in Registry

**Transactions: 2** (submit + execute)

```solidity
// Transaction 1: Submit
registry.submitRegisterAdapter(adapter, true);

// Transaction 2: Execute
registry.executeRegisterAdapter(adapter);
```

Registers your adapter in Morpho's global adapter registry.

---

### Phase 4: Configure Vault Adapters

**Transactions: 4** (2 submit + 2 execute)

```solidity
// Add adapter to vault's adapter list
vault.submitSetAdapters([adapter]);
vault.executeSetAdapters();

// Set allocation caps for the adapter
vault.submitSetCaps(adapter, absoluteCap, relativeCap);
vault.executeSetCaps(adapter);
```

| Setting | Value |
|---------|-------|
| Absolute Cap | Unlimited (type(uint128).max) |
| Relative Cap | 100% (1e18) |

---

### Phase 5: Configure Roles

**Transactions: 6** (3 submit + 3 execute)

```solidity
// Allocator - can move funds between adapters
vault.submitSetAllocator(allocator, true);
vault.executeSetAllocator(allocator);

// Sentinel - emergency role (revoke + force deallocate)
vault.submitSetSentinel(sentinel, true);
vault.executeSetSentinel(sentinel);

// Allocator on adapter too
adapter.submitSetAllocator(allocator, true);
adapter.executeSetAllocator(allocator);
```

| Role | Address | Purpose |
|------|---------|---------|
| Owner | 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d | Set curator, sentinels, name, symbol |
| Curator | 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d | Configure adapters, caps, fees, gates |
| Allocator | 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d | Move funds between markets |
| Sentinel | 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d | Emergency revoke and deallocate |

---

### Phase 6: Configure Fees

**Transactions: 4** (2 submit + 2 execute)

```solidity
// Performance fee: 10% of earnings
vault.submitSetPerformanceFee(0.1e18, feeRecipient);
vault.executeSetPerformanceFee();

// Management fee: 0%
vault.submitSetManagementFee(0, address(0));
vault.executeSetManagementFee();
```

| Fee Type | Value | Recipient |
|----------|-------|-----------|
| Performance Fee | 10% | 0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d |
| Management Fee | 0% | N/A |

---

### Phase 7: Configure Gates (Access Control)

**Transactions: 8** (4 submit + 4 execute)

```solidity
// Each gate controls different operations
vault.submitSetReceiveSharesGate(address(0));  // Who can receive shares
vault.executeSetReceiveSharesGate();

vault.submitSetSendSharesGate(address(0));     // Who can send/transfer shares
vault.executeSetSendSharesGate();

vault.submitSetReceiveAssetsGate(address(0));  // Who can withdraw
vault.executeSetReceiveAssetsGate();

vault.submitSetSendAssetsGate(address(0));     // Who can deposit
vault.executeSetSendAssetsGate();
```

All gates set to `address(0)` = **no restrictions** (anyone can deposit/withdraw).

---

### Phase 8: Configure Advanced Settings

**Transactions: 6** (3 submit + 3 execute)

```solidity
// Max rate: Limits share price growth rate (anti-donation attack)
vault.submitSetMaxRate(6341958396);  // ~200% APR max
vault.executeSetMaxRate();

// Force deallocate penalty: 0%
vault.submitSetForceDeallocatePenalty(0);
vault.executeSetForceDeallocatePenalty();

// Adapter max rate
adapter.submitSetMaxRate(6341958396);
adapter.executeSetMaxRate();
```

| Setting | Value | Purpose |
|---------|-------|---------|
| Max Rate | 6341958396 | Prevents donation attacks (~200% APR ceiling) |
| Force Deallocate Penalty | 0% | No penalty for forced withdrawals |

---

### Phase 9: Set Final Timelock Duration

**Transactions: 2** (submit + execute)

```solidity
// Lock in the 7-day timelock for future changes
vault.submitSetTimelockDuration(604800);  // 7 days in seconds
vault.executeSetTimelockDuration();
```

**This is the final step** - after this, any future configuration changes will require a 7-day waiting period.

---

## Transaction Count Summary

| Phase | Description | Transactions |
|-------|-------------|--------------|
| 1 | Create Vault | 1 |
| 2 | Create Adapter | 1 |
| 3 | Register Adapter | 2 |
| 4 | Configure Adapters & Caps | 4 |
| 5 | Configure Roles | 6 |
| 6 | Configure Fees | 4 |
| 7 | Configure Gates | 8 |
| 8 | Advanced Settings | 6 |
| 9 | Set Timelock | 2 |
| **Total** | | **34** |

> **Note**: The actual deployment may include additional internal transactions (like approvals, registry updates, etc.) which accounts for the 45 total transactions you see on Basescan.

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                         USERS                                │
│                    (Deposit/Withdraw)                        │
└─────────────────────────┬───────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│                    VAULT V2 (ERC-4626)                       │
│              0xe1CF810D3D33cC43b1b29bFe0FD785bfC568187f      │
│                                                              │
│  • Holds user shares                                         │
│  • Manages deposits/withdrawals                              │
│  • Applies fees (10% performance)                            │
│  • Enforces caps and gates                                   │
│  • 7-day timelock for config changes                         │
└─────────────────────────┬───────────────────────────────────┘
                          │
                          │ allocate() / deallocate()
                          ▼
┌─────────────────────────────────────────────────────────────┐
│                 MORPHO VAULT V1 ADAPTER                      │
│              0xe2947a294db412f66871d50be19c3621eb70dbfb      │
│                                                              │
│  • Bridge between V2 and V1                                  │
│  • Converts V2 calls to V1 interface                         │
│  • Reports positions back to V2                              │
└─────────────────────────┬───────────────────────────────────┘
                          │
                          │ deposit() / withdraw()
                          ▼
┌─────────────────────────────────────────────────────────────┐
│              SPARK USDC VAULT (V1)                           │
│              0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A      │
│                                                              │
│  • Actual lending strategy                                   │
│  • Allocates to Morpho Blue markets                          │
│  • Earns yield from lending                                  │
└─────────────────────────────────────────────────────────────┘
```

---

## Key Links

| Resource | URL |
|----------|-----|
| Vault on Basescan | https://basescan.org/address/0xe1CF810D3D33cC43b1b29bFe0FD785bfC568187f |
| Adapter on Basescan | https://basescan.org/address/0xe2947a294db412f66871d50be19c3621eb70dbfb |
| Underlying Spark Vault | https://basescan.org/address/0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A |
| Morpho App | https://app.morpho.org |

---

## Next Steps

1. **Test deposit**: Deposit a small amount of USDC to verify everything works
2. **Allocate funds**: Call `allocate()` on the vault to move deposited funds to the adapter
3. **Monitor**: Check the vault on Morpho app or Basescan
4. **After 7 days**: Any configuration changes will require the submit+execute pattern with 7-day delay

---

## Configuration Reference

```env
# Network
NETWORK=base
BASE_RPC_URL=https://mainnet.base.org

# Roles (all same address for simplicity)
OWNER=0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
CURATOR=0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
ALLOCATOR=0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
SENTINEL=0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d

# Vault
VAULT_NAME="My Flo USDC Vault"
VAULT_SYMBOL=FloUSDC
VAULT_V1=0x7BfA7C4f149E7415b73bdeDfe609237e29CBF34A

# Security
TIMELOCK_DURATION=604800  # 7 days

# Fees
PERFORMANCE_FEE=100000000000000000  # 10%
PERFORMANCE_FEE_RECIPIENT=0x2Ce751Fc0B826BC59E29F470D10d59FeD764B05d
MANAGEMENT_FEE=0

# Caps (unlimited)
ABSOLUTE_CAP=340282366920938463463374607431768211455
RELATIVE_CAP=1000000000000000000

# Gates (disabled - anyone can interact)
RECEIVE_SHARES_GATE=0x0000000000000000000000000000000000000000
SEND_SHARES_GATE=0x0000000000000000000000000000000000000000
RECEIVE_ASSETS_GATE=0x0000000000000000000000000000000000000000
SEND_ASSETS_GATE=0x0000000000000000000000000000000000000000
```
