
A blockchain-based subscription management system for digital and physical library resources. This smart contract enables libraries to issue tokenized access passes with flexible subscription tiers, usage tracking, and resource borrowing capabilities.

## Overview

The Library Access Pass system provides a decentralized solution for managing library memberships and resource access. Users can purchase subscription passes with different tiers (basic, standard, premium), borrow digital and physical resources, and track their usage history. Libraries benefit from automated subscription management, revenue tracking, and transparent access control.

## Core Features

### Subscription Management
- Multiple tier levels (Basic, Standard, Premium) with different pricing and benefits
- Automatic expiration tracking
- Renewal capabilities with pricing adjustments
- Active/inactive status management

### Resource Borrowing
- Support for both digital and physical library resources
- Configurable borrow limits based on subscription tier
- Automatic due date calculation
- Return processing with overdue tracking
- Hold/reservation system for checked-out items

### Access Control
- Tier-based resource access validation
- Usage limits enforcement
- Borrowing history tracking
- Overdue item management

### Library Management
- Administrative controls for subscription pricing
- Resource catalog management
- Revenue tracking and withdrawals
- Subscription statistics and analytics

## Subscription Tiers

| Tier | Monthly Price | Max Borrows | Resource Types | Features |
|------|---------------|-------------|----------------|----------|
| Basic | 5 STX | 3 items | Digital only | Standard access |
| Standard | 10 STX | 7 items | Digital + Physical | Priority requests |
| Premium | 20 STX | 15 items | All resources | Priority + Extended loans |

## Technical Specifications

### Data Structures

**Subscription Pass**
- Unique pass ID
- Owner principal
- Tier level (1-3)
- Activation and expiration timestamps
- Active/inactive status
- Total borrows counter

**Library Resource**
- Unique resource ID
- Resource type (digital/physical)
- Title and metadata
- Availability status
- Current borrower (if checked out)
- Required tier level
- Total circulation count

**Borrow Record**
- Record ID
- Pass ID reference
- Resource ID reference
- Borrow and due dates
- Return date (when returned)
- Overdue status

## Contract Functions

### User Functions
- `purchase-subscription`: Buy a new library pass
- `renew-subscription`: Extend existing pass
- `borrow-resource`: Check out available resources
- `return-resource`: Return borrowed items
- `place-hold`: Reserve checked-out resources
- `get-subscription-details`: View pass information
- `get-borrow-history`: Check borrowing records

### Library Admin Functions
- `add-resource`: Register new library materials
- `update-resource`: Modify resource details
- `update-tier-pricing`: Adjust subscription costs
- `deactivate-subscription`: Suspend user access
- `withdraw-revenue`: Extract collected fees
- `get-library-stats`: View operational metrics

## Usage Examples

### Purchase a Premium Subscription
```clarity
(contract-call? .library-access-pass purchase-subscription u3)
```

### Borrow a Resource
```clarity
(contract-call? .library-access-pass borrow-resource u1 u101)
```

### Return a Resource
```clarity
(contract-call? .library-access-pass return-resource u5)
```

## Security Features

- Owner-only administrative functions
- Automatic expiration validation
- Tier-based access enforcement
- Double-borrow prevention
- Resource availability checks
- Payment validation

## Development

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain knowledge
- Basic understanding of Clarity language

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
Configure your deployment settings in `Clarinet.toml` and deploy to desired network.

## Project Structure

```
library-access-pass/
├── contracts/
│   └── library-access-pass.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT License - Open source library management for the decentralized web.
