# WellnessDerivs

A Clarity smart contract on the Stacks blockchain that mints wellness derivative tokens, tracking screen time reduction and digital detox adoption through on-chain behavior oracles.

## Overview

WellnessDerivs is a decentralized protocol that incentivizes healthy digital habits by rewarding users with fungible tokens (WDTX) based on verified behavior data. The protocol enables users to:

- Earn wellness tokens by reducing screen time below their personal baseline
- Receive bonus rewards for maintaining digital detox streaks
- Create derivative contracts that stake tokens on future wellness goals
- Settle derivatives for multiplied payouts when targets are achieved

## Features

### Token Minting Based on Behavior

- **Screen Time Reduction Rewards**: Users earn tokens proportional to their percentage reduction in screen time (minimum 10% reduction required)
- **Digital Detox Bonuses**: Additional rewards for periods of digital detox (minimum 4 hours)
- **Streak Multipliers**: Consecutive days of meeting detox goals increase reward multipliers
- **Configurable Multipliers**: 1.5x multiplier for screen time reduction, 2x multiplier for detox achievements

### Oracle-Based Verification

- Registered oracles submit verified behavior data on-chain
- Multi-oracle support for decentralized data verification
- Epoch-based data submission system for time-bounded tracking

### Derivative Contracts

- Users can create derivative contracts betting on their future wellness performance
- Stake wellness tokens with customizable target reduction percentages
- Earn multiplied payouts (greater than 1x) when targets are met
- Automatic settlement after contract expiration (~1 week duration)

### Administrative Controls

- Protocol pause functionality for emergency situations
- Oracle registration and removal
- User baseline recalibration for updated tracking

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity (Version 3) |
| Token Name | Wellness Derivative Token |
| Token Symbol | WDTX |
| Token Decimals | 6 |
| Base Reward | 1,000,000 micro-tokens (1 WDTX) |
| Min Screen Reduction | 10% |
| Min Detox Hours | 4 hours |
| Derivative Duration | 1,008 blocks (~1 week) |
| Screen Time Multiplier | 150 (1.5x) |
| Detox Streak Multiplier | 200 (2x) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller not authorized for action |
| u101 | ERR-ORACLE-NOT-REGISTERED | Oracle not found in registry |
| u102 | ERR-INVALID-DATA | Invalid input data provided |
| u103 | ERR-ALREADY-CLAIMED | Reward already claimed for epoch |
| u104 | ERR-INSUFFICIENT-REDUCTION | Screen time reduction below minimum |
| u105 | ERR-USER-NOT-REGISTERED | User profile not found |
| u106 | ERR-ORACLE-ALREADY-REGISTERED | Oracle already in registry |
| u107 | ERR-INVALID-AMOUNT | Invalid token amount specified |
| u108 | ERR-DERIVATIVE-NOT-FOUND | Derivative contract not found |
| u109 | ERR-DERIVATIVE-EXPIRED | Derivative contract has expired |
| u110 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (latest version)
- [Stacks CLI](https://docs.stacks.co/docs/cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/WellnessDerivs.git
cd WellnessDerivs
```

2. Navigate to the contract directory:
```bash
cd WellnessDerivs_contract
```

3. Install dependencies and check the contract:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### User Registration

Users must register with their baseline daily screen time (in minutes) before earning rewards:

```clarity
(contract-call? .WellnessDerivs register-user u480) ;; 8 hours baseline
```

### Oracle Registration (Admin Only)

The contract owner registers trusted oracles to submit behavior data:

```clarity
(contract-call? .WellnessDerivs register-oracle 'SP1ORACLE...)
```

### Submitting Behavior Data (Oracle Only)

Oracles submit verified user behavior for a specific epoch:

```clarity
(contract-call? .WellnessDerivs submit-behavior-data
    'SP1USER...      ;; user principal
    u1              ;; epoch number
    u360            ;; screen time in minutes (6 hours)
    u6              ;; detox hours
)
```

### Claiming Wellness Tokens

Users claim their rewards after oracle data submission:

```clarity
(contract-call? .WellnessDerivs claim-wellness-tokens u1) ;; epoch 1
```

### Creating a Derivative Contract

Stake tokens on achieving a wellness target:

```clarity
(contract-call? .WellnessDerivs create-derivative
    u25             ;; target 25% screen reduction
    u1000000        ;; stake 1 WDTX
    u200            ;; 2x payout multiplier
)
```

### Settling a Derivative

After expiration, derivatives can be settled based on actual behavior:

```clarity
(contract-call? .WellnessDerivs settle-derivative
    u0              ;; derivative ID
    u5              ;; epoch for behavior verification
)
```

### Token Transfer

Transfer wellness tokens between accounts:

```clarity
(contract-call? .WellnessDerivs transfer
    u500000         ;; amount (0.5 WDTX)
    tx-sender       ;; sender
    'SP1RECIPIENT...;; recipient
    none            ;; optional memo
)
```

## Contract Functions Documentation

### Public Functions

#### Oracle Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-oracle` | `oracle: principal` | Register a new oracle (admin only) |
| `remove-oracle` | `oracle: principal` | Remove an existing oracle (admin only) |

#### User Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-user` | `baseline-screen-time: uint` | Register user with baseline screen time |
| `update-user-baseline` | `user: principal, new-baseline: uint` | Update user baseline (admin only) |

#### Behavior Tracking

| Function | Parameters | Description |
|----------|------------|-------------|
| `submit-behavior-data` | `user: principal, epoch: uint, screen-time-minutes: uint, detox-hours: uint` | Submit user behavior data (oracle only) |
| `claim-wellness-tokens` | `epoch: uint` | Claim tokens for verified behavior |

#### Derivatives

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-derivative` | `target-reduction: uint, stake-amount: uint, payout-multiplier: uint` | Create a derivative contract |
| `settle-derivative` | `derivative-id: uint, epoch: uint` | Settle an expired derivative |

#### Token Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer` | `amount: uint, sender: principal, recipient: principal, memo: (optional (buff 34))` | Transfer tokens |

#### Protocol Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-protocol-paused` | `paused: bool` | Pause/unpause protocol (admin only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-user-profile` | `user: principal` | User profile data |
| `get-behavior-data` | `user: principal, epoch: uint` | Behavior data for epoch |
| `get-derivative` | `derivative-id: uint` | Derivative contract details |
| `is-registered-oracle` | `oracle: principal` | Boolean oracle status |
| `get-total-minted` | none | Total tokens minted |
| `get-derivative-count` | none | Number of derivatives created |
| `get-protocol-paused` | none | Protocol pause status |
| `get-balance` | `account: principal` | Token balance |
| `get-name` | none | Token name |
| `get-symbol` | none | Token symbol (WDTX) |
| `get-decimals` | none | Token decimals (6) |
| `get-total-supply` | none | Total token supply |
| `calculate-potential-reward` | `user: principal, screen-time: uint, detox-hours: uint` | Estimated reward |
| `check-derivative-status` | `derivative-id: uint, epoch: uint` | Derivative target status |

## Deployment Guide

### Devnet Deployment

1. Start a local Devnet:
```bash
clarinet devnet start
```

2. Deploy the contract:
```bash
clarinet deployments apply --devnet
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Apply deployment (requires confirmation):
```bash
clarinet deployments apply --mainnet
```

## Security Notes

### Access Control

- **Contract Owner**: The deployer (`tx-sender` at deployment) has exclusive access to:
  - Oracle registration and removal
  - Protocol pause functionality
  - User baseline updates
- **Oracles**: Only registered oracles can submit behavior data
- **Users**: Must be registered to claim rewards or create derivatives

### Token Security

- Token transfers require sender authorization (`tx-sender == sender`)
- Derivative stakes are locked in the contract until settlement
- Failed derivative targets result in stake forfeiture (tokens are not returned)

### Data Integrity

- Behavior data is epoch-based to prevent double-claiming
- Oracle submissions are immutable once recorded
- Derivative settlements require contract expiration

### Risk Considerations

- **Oracle Trust**: The protocol relies on oracle honesty for behavior verification
- **Stake Loss**: Users risk losing staked tokens if derivative targets are not met
- **Baseline Manipulation**: Initial baseline registration should reflect actual usage
- **Protocol Pause**: Admin can pause derivative creation in emergencies

### Recommended Practices

1. Verify oracle reputation before trusting submitted data
2. Start with conservative derivative targets
3. Monitor protocol pause status before large transactions
4. Review derivative expiration times before settlement attempts

## Data Structures

### User Profile

```clarity
{
    registered-at: uint,           ;; Block height of registration
    baseline-screen-time: uint,    ;; Daily baseline in minutes
    total-tokens-earned: uint,     ;; Lifetime earnings
    detox-streak-days: uint,       ;; Consecutive detox days
    last-claim-block: uint         ;; Last claim block height
}
```

### Behavior Data

```clarity
{
    screen-time-minutes: uint,     ;; Reported screen time
    detox-hours: uint,             ;; Hours of digital detox
    oracle: principal,             ;; Submitting oracle
    submitted-at: uint,            ;; Submission block height
    claimed: bool                  ;; Whether rewards claimed
}
```

### Derivative Contract

```clarity
{
    owner: principal,              ;; Contract owner
    created-at: uint,              ;; Creation block height
    expires-at: uint,              ;; Expiration block height
    target-reduction: uint,        ;; Target reduction percentage
    stake-amount: uint,            ;; Staked token amount
    settled: bool,                 ;; Settlement status
    payout-multiplier: uint        ;; Payout multiplier (basis points)
}
```

## License

This project is provided as-is. See LICENSE file for details.

## Contributing

Contributions are welcome. Please ensure all changes pass `clarinet check` and include appropriate tests.
