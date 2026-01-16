# PropertyDAO

A decentralized homeowner association (HOA) governance platform built on the Stacks blockchain. PropertyDAO enables tokenized resident voting, community rule management, and transparent treasury operations for neighborhood governance.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

PropertyDAO transforms traditional HOA management into a transparent, blockchain-based democratic system. Property owners receive governance tokens proportional to their voting power, enabling them to propose and vote on community rules, budget allocations, and policy amendments.

The contract addresses common HOA pain points:
- Lack of transparency in decision-making
- Difficulty in reaching quorum for votes
- Opaque treasury management
- Cumbersome proposal processes

## Features

### Resident Management
- Admin-controlled resident registration with property details
- Property ID and address tracking
- Configurable voting power per resident
- Resident activation and deactivation

### Governance Token System
- Fungible governance tokens minted upon registration
- Voting power represented by token balance
- Transferable voting power between residents
- Token burning upon resident removal

### Proposal System
Three proposal types supported:
1. **Rule Proposals (Type 1)**: Create new community rules
2. **Spending Proposals (Type 2)**: Allocate treasury funds
3. **Amendment Proposals (Type 3)**: Modify existing policies

### Voting Mechanism
- Time-bound voting periods (approximately 7 days)
- Weighted voting based on token holdings
- 30% quorum requirement
- One vote per resident per proposal
- Transparent vote tracking

### Treasury Management
- STX-based treasury system
- Contribution and dues payment functions
- Spending controlled by governance proposals
- Real-time balance tracking

### Community Rules Registry
- On-chain storage of enacted rules
- Linkage to originating proposals
- Timestamped rule enactment

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Token Standard | SIP-010 Fungible Token |
| Voting Duration | 1,008 blocks (~7 days) |
| Quorum Requirement | 30% of total voting power |
| Minimum Proposal Tokens | 1 (configurable) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-NOT-RESIDENT | Caller is not a registered resident |
| u102 | ERR-ALREADY-RESIDENT | Address already registered |
| u103 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u104 | ERR-ALREADY-VOTED | Resident already voted on proposal |
| u105 | ERR-VOTING-CLOSED | Voting period has ended |
| u106 | ERR-VOTING-STILL-OPEN | Voting period not yet complete |
| u107 | ERR-INSUFFICIENT-FUNDS | Treasury lacks requested amount |
| u108 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u109 | ERR-PROPOSAL-ALREADY-EXECUTED | Proposal already processed |
| u110 | ERR-QUORUM-NOT-MET | Insufficient voter participation |
| u111 | ERR-INVALID-PROPOSAL-TYPE | Unrecognized proposal type |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PropertyDAO.git
cd PropertyDAO
```

2. Install dependencies:
```bash
cd PropertyDAO_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

### Project Structure

```
PropertyDAO/
├── PropertyDAO_contract/
│   ├── contracts/
│   │   └── PropertyDAO.clar    # Main smart contract
│   ├── tests/                  # Test files
│   ├── settings/               # Environment configurations
│   ├── Clarinet.toml           # Clarinet configuration
│   └── package.json            # Node dependencies
└── README.md
```

## Usage Examples

### Register a New Resident (Admin Only)

```clarity
(contract-call? .PropertyDAO register-resident
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; resident principal
    u1                                             ;; property-id
    "123 Main Street, Unit A"                      ;; property-address
    "single-family"                                ;; unit-type
    u100                                           ;; voting-power
)
```

### Create a Spending Proposal

```clarity
(contract-call? .PropertyDAO create-proposal
    "Pool Maintenance Fund"                                   ;; title
    u"Allocate 500 STX for annual pool maintenance service"   ;; description
    u2                                                        ;; proposal-type (spending)
    u500000000                                                ;; amount (500 STX in microSTX)
    (some 'ST2CONTRACTOR...)                                  ;; recipient
)
```

### Create a Community Rule Proposal

```clarity
(contract-call? .PropertyDAO create-proposal
    "Quiet Hours Policy"                                      ;; title
    u"Establish quiet hours from 10 PM to 7 AM daily"         ;; description
    u1                                                        ;; proposal-type (rule)
    u0                                                        ;; amount (not applicable)
    none                                                      ;; recipient (not applicable)
)
```

### Vote on a Proposal

```clarity
;; Vote in favor
(contract-call? .PropertyDAO vote u1 true)

;; Vote against
(contract-call? .PropertyDAO vote u1 false)
```

### Execute a Proposal

```clarity
;; Can only be called after voting period ends and quorum is met
(contract-call? .PropertyDAO execute-proposal u1)
```

### Pay HOA Dues

```clarity
;; Pay 50 STX in dues
(contract-call? .PropertyDAO pay-dues u50000000)
```

### Contribute to Treasury

```clarity
;; Contribute 100 STX
(contract-call? .PropertyDAO contribute-to-treasury u100000000)
```

### Delegate Voting Power

```clarity
;; Transfer 25 governance tokens to another resident
(contract-call? .PropertyDAO transfer-voting-power
    u25
    'ST1RECIPIENT...
)
```

### Query Functions

```clarity
;; Check resident status
(contract-call? .PropertyDAO is-resident 'ST1ADDRESS...)

;; Get proposal details
(contract-call? .PropertyDAO get-proposal u1)

;; Check proposal status
(contract-call? .PropertyDAO get-proposal-status u1)

;; Get treasury balance
(contract-call? .PropertyDAO get-treasury-balance)

;; Get voting power
(contract-call? .PropertyDAO get-voting-power 'ST1ADDRESS...)
```

## Contract Functions

### Administrative Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-resident` | resident, property-id, property-address, unit-type, voting-power | Register a new property owner |
| `remove-resident` | resident | Deactivate a resident and burn tokens |
| `set-dao-name` | new-name | Update the DAO display name |
| `set-min-proposal-tokens` | amount | Set minimum tokens for proposals |

### Governance Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | title, description, proposal-type, amount-requested, recipient | Submit a new proposal |
| `vote` | proposal-id, vote-for | Cast a vote on an active proposal |
| `execute-proposal` | proposal-id | Execute a completed proposal |
| `transfer-voting-power` | amount, recipient | Delegate tokens to another resident |

### Treasury Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `contribute-to-treasury` | amount | Add funds to the treasury |
| `pay-dues` | amount | Pay HOA dues (residents only) |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-resident` | Resident data or none | Retrieve resident information |
| `get-property` | Property data or none | Retrieve property details |
| `get-proposal` | Proposal data or none | Retrieve proposal information |
| `get-vote` | Vote data or none | Check how a resident voted |
| `get-rule` | Rule data or none | Retrieve community rule |
| `get-proposal-count` | uint | Total number of proposals |
| `get-resident-count` | uint | Total active residents |
| `get-rule-count` | uint | Total enacted rules |
| `get-treasury-balance` | uint | Current treasury balance |
| `get-dao-name` | string | DAO display name |
| `get-voting-power` | uint | Token balance for account |
| `get-total-voting-power` | uint | Total governance token supply |
| `is-voting-active` | bool | Check if proposal voting is open |
| `get-proposal-status` | string | Human-readable proposal status |
| `is-resident` | bool | Check if address is active resident |
| `get-min-proposal-tokens` | uint | Minimum tokens for proposals |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd PropertyDAO_contract
clarinet console
```

2. Deploy and test interactively in the REPL.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Ensure you have testnet STX for deployment fees

3. Deploy using Clarinet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate the deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Review the deployment plan carefully

4. Apply the deployment:
```bash
clarinet deployment apply --mainnet
```

### Post-Deployment Setup

1. Note the deployed contract address
2. Register initial residents using `register-resident`
3. Set the DAO name using `set-dao-name`
4. Configure minimum proposal tokens if needed
5. Have residents contribute initial treasury funds

## Security Notes

### Access Control
- Only the contract owner (deployer) can register or remove residents
- Only the contract owner can modify DAO settings
- All residents must be explicitly registered before participating

### Voting Security
- Each resident can only vote once per proposal
- Votes cannot be changed after submission
- Voting power is locked at time of vote (snapshot not implemented - consider for future versions)

### Treasury Security
- Treasury funds can only be withdrawn through approved spending proposals
- Spending requires quorum and majority approval
- Recipient address must be specified at proposal creation

### Known Limitations

1. **No Vote Delegation with Lockup**: Transferred tokens can still be used by the new holder immediately
2. **No Proposal Cancellation**: Once created, proposals cannot be withdrawn
3. **Single Admin**: Only the contract deployer has administrative rights
4. **No Time-Weighted Voting**: Recent token transfers have full voting power
5. **Fixed Quorum**: 30% quorum cannot be changed after deployment

### Recommendations

- Conduct a professional security audit before mainnet deployment
- Test thoroughly on testnet with realistic scenarios
- Implement a multi-sig pattern for admin functions in production
- Consider adding proposal deposit requirements to prevent spam
- Monitor voting patterns for potential manipulation

### Upgradeability

This contract is not upgradeable once deployed. Consider deploying a proxy pattern or versioned contract system for production environments where upgrades may be necessary.

## License

MIT License - See LICENSE file for details.

---

Built with Clarity on the Stacks blockchain.
