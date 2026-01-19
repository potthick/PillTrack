# PillTrack

A blockchain-based pharmaceutical supply chain tracking system built on Stacks using Clarity smart contracts. PillTrack tracks pharmaceutical products using non-fungible tokens (NFTs) per batch, providing irrefutable, on-chain anti-counterfeiting proof.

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

PillTrack addresses the critical challenge of pharmaceutical counterfeiting by leveraging blockchain technology to create an immutable record of each drug batch's journey from manufacturer to patient. Each pharmaceutical batch is represented as a unique NFT, enabling transparent verification of authenticity at every point in the supply chain.

### Problem Solved

- Counterfeit pharmaceuticals cause over 1 million deaths annually worldwide
- Traditional tracking systems are vulnerable to tampering and data manipulation
- Lack of transparency in pharmaceutical supply chains

### Solution

- Immutable on-chain records for each pharmaceutical batch
- NFT-based ownership tracking throughout the supply chain
- Complete custody chain history accessible to all stakeholders

## Features

### Core Functionality

- **NFT-Based Batch Tracking**: Each pharmaceutical batch is minted as a unique NFT with comprehensive metadata
- **Complete Custody Chain**: Every transfer of custody is recorded on-chain with timestamps and locations
- **Batch Verification**: Instant authenticity verification for any batch ID
- **Recall Management**: Manufacturers can issue recalls that permanently flag batches

### Access Control

- **Role-Based Permissions**: Separate authorization for manufacturers and handlers
- **Owner Administration**: Contract owner manages authorized participants
- **Multi-Level Authorization**: Current owner, authorized handlers, or contract owner can transfer custody

### Status Tracking

The contract tracks six distinct batch statuses:
1. **Manufactured** (status 1) - Initial state when batch is created
2. **In Transit** (status 2) - Batch is being transported
3. **At Distributor** (status 3) - Batch has arrived at distributor
4. **At Pharmacy** (status 4) - Batch is at retail pharmacy
5. **Dispensed** (status 5) - Batch has been dispensed to end consumer
6. **Recalled** (status 6) - Batch has been recalled

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Token Standard | Non-Fungible Token (NFT) |
| Version | 1.0.0 |

### Data Structures

**Batch Info**
```clarity
{
    product-name: (string-ascii 64),
    manufacturer: principal,
    manufacture-date: uint,
    expiry-date: uint,
    lot-number: (string-ascii 32),
    quantity: uint,
    status: uint,
    recalled: bool
}
```

**Custody Record**
```clarity
{
    custodian: principal,
    timestamp: uint,
    location: (string-ascii 64),
    action: (string-ascii 32)
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-authorized | Caller not authorized for this operation |
| u102 | err-batch-not-found | Specified batch ID does not exist |
| u103 | err-batch-already-exists | Batch with this ID already exists |
| u104 | err-invalid-batch-id | Invalid batch ID provided |
| u105 | err-batch-recalled | Operation not allowed on recalled batch |
| u106 | err-invalid-status | Invalid status code provided |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PillTrack.git
cd PillTrack
```

2. Install dependencies:
```bash
cd PillTrack_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

### Running Tests

Execute the test suite using Vitest:
```bash
npm test
```

Or run tests with Clarinet:
```bash
clarinet test
```

## Usage Examples

### Creating a New Batch (Manufacturer)

```clarity
;; Create a new pharmaceutical batch
(contract-call? .PillTrack create-batch
    "Aspirin 500mg"           ;; product-name
    u1000000                  ;; expiry-date (block height)
    "LOT-2024-001"            ;; lot-number
    u10000                    ;; quantity
    "Manufacturing Plant A"   ;; location
)
;; Returns: (ok u1) - the new batch ID
```

### Transferring Custody

```clarity
;; Transfer batch to distributor
(contract-call? .PillTrack transfer-custody
    u1                        ;; batch-id
    'SP2DISTRIBUTOR...        ;; new-custodian
    "Distribution Center B"   ;; location
    "shipped"                 ;; action
    u3                        ;; new-status (at-distributor)
)
```

### Verifying a Batch

```clarity
;; Verify batch authenticity
(contract-call? .PillTrack verify-batch u1)
;; Returns batch details including authenticity status
```

### Recalling a Batch

```clarity
;; Issue a batch recall
(contract-call? .PillTrack recall-batch
    u1                        ;; batch-id
    "Quality issue detected"  ;; reason
)
```

## Contract Functions

### Administrative Functions (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `add-manufacturer` | `(manufacturer principal)` | Authorize a manufacturer to create batches |
| `remove-manufacturer` | `(manufacturer principal)` | Revoke manufacturer authorization |
| `add-handler` | `(handler principal)` | Authorize a handler to transfer custody |
| `remove-handler` | `(handler principal)` | Revoke handler authorization |

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-batch` | `product-name`, `expiry-date`, `lot-number`, `quantity`, `location` | Mint a new batch NFT (manufacturers only) |
| `transfer-custody` | `batch-id`, `new-custodian`, `location`, `action`, `new-status` | Transfer batch custody to new owner |
| `recall-batch` | `batch-id`, `reason` | Mark a batch as recalled |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `verify-batch` | `batch-id` | Batch authenticity and full details |
| `get-batch-info` | `batch-id` | Batch metadata |
| `get-batch-owner` | `batch-id` | Current NFT owner |
| `get-custody-record` | `batch-id`, `index` | Specific custody chain entry |
| `get-custody-count` | `batch-id` | Total custody chain length |
| `is-authorized-manufacturer` | `principal` | Check manufacturer authorization |
| `is-authorized-handler` | `principal` | Check handler authorization |
| `get-total-batches` | none | Total number of batches created |
| `get-status-description` | `status` | Human-readable status string |
| `is-batch-valid` | `batch-id` | Check if batch exists and is not recalled |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd PillTrack_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet account in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Configure your mainnet account in `settings/Mainnet.toml`

2. Ensure sufficient STX for deployment fees

3. Deploy using Clarinet:
```bash
clarinet deploy --mainnet
```

4. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Setup

1. Authorize initial manufacturers:
```clarity
(contract-call? .PillTrack add-manufacturer 'SP2MANUFACTURER...)
```

2. Authorize supply chain handlers:
```clarity
(contract-call? .PillTrack add-handler 'SP2DISTRIBUTOR...)
(contract-call? .PillTrack add-handler 'SP2PHARMACY...)
```

## Security Notes

### Access Control

- **Contract Owner**: The deploying address becomes the immutable contract owner with administrative privileges
- **Manufacturer Authorization**: Only the contract owner can authorize manufacturers who can create batches
- **Handler Authorization**: Only the contract owner can authorize handlers who can transfer custody
- **Custody Transfer**: Requires current owner, authorized handler, or contract owner authorization

### Important Considerations

1. **Immutable Ownership**: The contract owner cannot be changed after deployment. Ensure the deploying wallet is properly secured.

2. **Recalled Batches**: Once a batch is recalled, it cannot be transferred. The recall is permanent and immutable.

3. **Block Height Timestamps**: The contract uses `stacks-block-height` for timestamps. Plan accordingly for time-sensitive operations.

4. **Principal Validation**: Always verify principal addresses before adding them as authorized manufacturers or handlers.

5. **No Upgrade Path**: Clarity contracts are immutable. Thoroughly test before mainnet deployment.

### Best Practices

- Use a multi-signature wallet for the contract owner address in production
- Implement off-chain monitoring for recall events
- Regularly audit the list of authorized manufacturers and handlers
- Maintain secure backup of all authorized principal addresses
- Consider implementing a pause mechanism for emergency situations in future versions

### Audit Status

This contract should undergo a professional security audit before mainnet deployment with real pharmaceutical tracking data.

## Project Structure

```
PillTrack/
├── PillTrack_contract/
│   ├── contracts/
│   │   └── PillTrack.clar    # Main smart contract
│   ├── tests/                 # Test files
│   ├── settings/              # Deployment configurations
│   ├── Clarinet.toml          # Clarinet configuration
│   ├── package.json           # Node.js dependencies
│   ├── tsconfig.json          # TypeScript configuration
│   └── vitest.config.js       # Vitest test configuration
├── .gitignore
└── README.md
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

Contributions are welcome. Please submit pull requests with comprehensive test coverage and documentation updates.

## Support

For questions or issues, please open a GitHub issue or contact the development team.
