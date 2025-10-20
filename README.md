# HoldStack

A payment holding protocol for high-value transactions with multi-party release conditions on the Stacks blockchain.

## Overview

HoldStack is a secure escrow smart contract that enables multi-party approval workflows for STX token transactions. The protocol is designed for high-value transactions where multiple authorized parties must approve before funds can be released to the recipient. This provides an additional layer of security and trust for business transactions, partnerships, and other scenarios requiring collective agreement.

## Features

- **Secure Escrow**: STX tokens are held securely in the smart contract until release conditions are met
- **Multi-Party Approval**: Configure multiple approvers with customizable approval thresholds
- **Flexible Requirements**: Set the number of required approvals (from 1 to the total number of approvers)
- **Sender Control**: Original senders can cancel escrows and receive refunds before release
- **Transparent Tracking**: All approvals, releases, and cancellations are recorded on-chain
- **User History**: Track all escrows associated with any user address
- **Memo Support**: Attach descriptive memos to escrows for context and reference
- **Status Management**: Clear state management prevents double-spending and conflicting operations

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: HoldStack
- **Version**: 1.0.0
- **Token Support**: STX (Stacks native token)

### Limits

- Maximum approvers per escrow: 10
- Maximum escrows per user tracking: 100
- Memo maximum length: 256 ASCII characters

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- A Stacks wallet for deployment and testing

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd HoldStack
```

2. Navigate to the contract directory:
```bash
cd HoldStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating an Escrow

Create a new escrow with multiple approvers:

```clarity
(contract-call? .HoldStack create-escrow
  'ST1RECIPIENT_ADDRESS  ;; recipient address
  u1000000              ;; amount in microSTX (1 STX = 1,000,000 microSTX)
  (list 'ST1APPROVER1 'ST1APPROVER2 'ST1APPROVER3)  ;; list of approvers
  u2                    ;; required approvals (2 out of 3)
  "Payment for Project X"  ;; memo
)
;; Returns: (ok u0)  ;; escrow-id
```

### Approving a Release

An authorized approver can approve the escrow release:

```clarity
(contract-call? .HoldStack approve-release
  u0  ;; escrow-id
)
;; Returns: (ok true)
```

### Releasing Funds

Once the required number of approvals is met, anyone can trigger the release:

```clarity
(contract-call? .HoldStack release-funds
  u0  ;; escrow-id
)
;; Returns: (ok true)
```

### Cancelling an Escrow

The original sender can cancel an unreleased escrow to receive a refund:

```clarity
(contract-call? .HoldStack cancel-escrow
  u0  ;; escrow-id
)
;; Returns: (ok true)
```

### Querying Escrow Details

Retrieve complete escrow information:

```clarity
(contract-call? .HoldStack get-escrow u0)
;; Returns escrow details including sender, recipient, amount, approvers, status, etc.
```

### Checking Approval Status

Check if a specific approver has approved:

```clarity
(contract-call? .HoldStack get-approval
  u0  ;; escrow-id
  'ST1APPROVER_ADDRESS
)
;; Returns approval record if exists
```

### Getting User Escrows

Retrieve all escrow IDs associated with a user:

```clarity
(contract-call? .HoldStack get-user-escrows 'ST1USER_ADDRESS)
;; Returns list of escrow IDs
```

## Contract Functions Documentation

### Public Functions

#### `create-escrow`

Creates a new escrow and transfers STX to the contract.

**Parameters:**
- `recipient` (principal): Address that will receive funds upon release
- `amount` (uint): Amount of microSTX to escrow
- `approvers` (list 10 principal): List of authorized approver addresses
- `required-approvals` (uint): Number of approvals needed for release
- `memo` (string-ascii 256): Descriptive note about the escrow

**Returns:** `(ok escrow-id)` on success

**Validations:**
- Amount must be greater than 0
- Recipient cannot be the sender
- At least one approver must be specified
- Required approvals must be between 1 and the number of approvers
- Sender must have sufficient STX balance

#### `approve-release`

Records an approval from an authorized approver.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to approve

**Returns:** `(ok true)` on success

**Validations:**
- Escrow must exist
- Escrow must not be released or cancelled
- Caller must be an authorized approver
- Caller must not have already approved

#### `release-funds`

Transfers escrowed funds to the recipient once approval threshold is met.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to release

**Returns:** `(ok true)` on success

**Validations:**
- Escrow must exist
- Escrow must not already be released or cancelled
- Required number of approvals must be met
- Can be called by anyone once conditions are satisfied

#### `cancel-escrow`

Cancels an escrow and refunds the sender.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to cancel

**Returns:** `(ok true)` on success

**Validations:**
- Escrow must exist
- Caller must be the original sender
- Escrow must not be released or cancelled
- Only sender can cancel their own escrows

### Read-Only Functions

#### `get-escrow`

Retrieves complete escrow details.

**Parameters:**
- `escrow-id` (uint): ID of the escrow

**Returns:** Escrow data structure or none

#### `get-approval`

Retrieves approval record for a specific approver.

**Parameters:**
- `escrow-id` (uint): ID of the escrow
- `approver` (principal): Address of the approver

**Returns:** Approval record or none

#### `get-user-escrows`

Retrieves all escrow IDs associated with a user.

**Parameters:**
- `user` (principal): User address

**Returns:** List of escrow IDs

#### `get-current-nonce`

Gets the current escrow nonce (next escrow ID).

**Returns:** `(ok nonce)`

#### `is-approver`

Checks if an address is an authorized approver for an escrow.

**Parameters:**
- `escrow-id` (uint): ID of the escrow
- `approver` (principal): Address to check

**Returns:** `(ok true)` if approver, `(ok false)` otherwise

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-authorized | Caller is not authorized for this operation |
| u102 | err-escrow-not-found | Escrow ID does not exist |
| u103 | err-escrow-already-exists | Escrow ID already exists |
| u104 | err-insufficient-amount | Amount must be greater than 0 |
| u105 | err-already-released | Escrow has already been released |
| u106 | err-already-cancelled | Escrow has already been cancelled |
| u107 | err-cannot-cancel | Escrow cannot be cancelled |
| u108 | err-already-approved | Approver has already approved |
| u109 | err-insufficient-approvals | Not enough approvals to release |
| u110 | err-invalid-recipient | Invalid recipient address |
| u111 | err-invalid-approver | Invalid approver configuration |
| u112 | err-transfer-failed | STX transfer failed |

## Deployment Guide

### Local Development (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the console.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p settings/Testnet.toml
```

3. Verify deployment:
```bash
clarinet deployments check -p settings/Testnet.toml
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Review and audit the contract thoroughly before mainnet deployment

3. Deploy to mainnet:
```bash
clarinet deployments apply -p settings/Mainnet.toml
```

4. Verify the deployment on a Stacks explorer

## Security Notes

### Audit Status

This contract has not been formally audited. Users should conduct their own security review and testing before using in production with real funds.

### Security Considerations

1. **Immutability**: Once deployed, the contract cannot be upgraded. Ensure thorough testing before deployment.

2. **Approver Trust**: Choose approvers carefully. They have the power to authorize fund releases.

3. **Sender Cancellation**: Senders can cancel escrows at any time before release, potentially disrupting agreements. Consider off-chain legal agreements.

4. **No Timelock**: There is no automatic release mechanism based on time. Consider implementing timelocks for specific use cases.

5. **STX Only**: The contract only supports STX tokens. Other tokens (SIP-010) are not supported.

6. **Gas Costs**: All operations require transaction fees. Ensure sufficient STX balance for gas.

7. **List Limits**: The contract has hard limits on the number of approvers (10) and tracked escrows per user (100).

### Best Practices

- Always test with small amounts first
- Verify all addresses before creating escrows
- Use descriptive memos for record-keeping
- Monitor escrow status through read-only functions
- Keep track of escrow IDs for your transactions
- Coordinate with approvers before creating escrows
- Consider implementing additional off-chain verification for high-value transactions

## Use Cases

- **Business Partnerships**: Multi-partner approval for shared expense distributions
- **Milestone-Based Payments**: Release funds when multiple stakeholders confirm milestone completion
- **Real Estate Transactions**: Hold earnest money with approval from buyer, seller, and agent
- **Freelance Projects**: Client and mediator approval before payment release
- **DAO Treasury**: Multi-signature-style treasury management for decentralized organizations
- **Supply Chain**: Payment release upon confirmation from multiple parties in the supply chain

## Project Structure

```
HoldStack/
├── README.md
└── HoldStack_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── contracts/
    │   └── HoldStack.clar
    └── settings/
        ├── Devnet.toml
        ├── Testnet.toml
        └── Mainnet.toml
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with a clear description

## License

Please refer to the LICENSE file in the repository for licensing information.

## Support

For issues, questions, or contributions:
- Open an issue in the GitHub repository
- Review existing documentation and examples
- Test thoroughly on devnet/testnet before mainnet use

## Disclaimer

This software is provided "as is" without warranty of any kind. Users assume all risks associated with using this smart contract. Always conduct thorough testing and consider professional security audits before deploying to mainnet with real funds.
