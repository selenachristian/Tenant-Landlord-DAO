# 🏠 Tenant-Landlord-DAO

A decentralized autonomous organization (DAO) smart contract built on Stacks blockchain that facilitates transparent and secure rental property management between landlords and tenants.

## 🚀 Features

### 🏡 Property Management
- **Property Registration**: Landlords can register properties with rent amounts and security deposits
- **Rental Agreements**: Automated lease creation with start/end block heights
- **Property Status Tracking**: Monitor active leases and property availability

### 💰 Financial Operations
- **Rent Payments**: Secure monthly rent collection with automatic tracking
- **Security Deposits**: Automated deposit handling and return mechanism
- **Payment History**: Complete transaction record for all payments

### 🗳️ DAO Governance
- **Member Staking**: Join the DAO by staking STX tokens
- **Proposal Creation**: Create property-related proposals for community voting
- **Voting System**: Stake-weighted voting on DAO proposals
- **Proposal Execution**: Automatic execution of approved proposals

### 🔒 Security Features
- **Access Control**: Role-based permissions for landlords and tenants
- **Dispute Resolution**: Community-driven decision making through proposals
- **Transparent Operations**: All transactions recorded on-chain

## 📋 Contract Functions

### Public Functions

#### Property Management
- `register-property(rent-amount, deposit-amount, property-address)` - Register a new rental property
- `rent-property(property-id, lease-duration)` - Rent a property and pay security deposit
- `end-lease(property-id)` - End an active lease (landlord or tenant)
- `return-deposit(property-id)` - Return security deposit to tenant (landlord only)

#### Payments
- `pay-rent(property-id)` - Pay monthly rent for a property
- `join-dao(stake-amount)` - Join DAO by staking STX tokens

#### Governance
- `create-proposal(property-id, proposal-type, description, voting-duration)` - Create a new proposal
- `vote-on-proposal(proposal-id, vote-for)` - Vote on an active proposal
- `execute-proposal(proposal-id)` - Execute an approved proposal

### Read-Only Functions
- `get-property(property-id)` - Get property details
- `get-rental-payment(property-id, payment-month)` - Get payment information
- `get-security-deposit(property-id)` - Get deposit details
- `get-proposal(proposal-id)` - Get proposal information
- `get-dao-member(member)` - Get DAO member details
- `get-vote(proposal-id, voter)` - Get individual vote information

## 🛠️ Usage Examples

### For Landlords

1. **Register a property:**
```clarity
(contract-call? .tenant-landlord-dao register-property u1000000 u500000 "123 Main St, Apt 1A")
```

2. **Return security deposit:**
```clarity
(contract-call? .tenant-landlord-dao return-deposit u1)
```

### For Tenants

1. **Rent a property (1 year lease):**
```clarity
(contract-call? .tenant-landlord-dao rent-property u1 u52560)  ;; ~1 year in blocks
```

2. **Pay monthly rent:**
```clarity
(contract-call? .tenant-landlord-dao pay-rent u1)
```

### For DAO Members

1. **Join the DAO:**
```clarity
(contract-call? .tenant-landlord-dao join-dao u10000000)  ;; Stake 10 STX
```

2. **Create a proposal:**
```clarity
(contract-call? .tenant-landlord-dao create-proposal u1 "maintenance" "Fix heating system" u1008)  ;; 1 week voting
```

3. **Vote on proposal:**
```clarity
(contract-call? .tenant-landlord-dao vote-on-proposal u1 true)  ;; Vote in favor
```

## 🏗️ Development Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Tenant-Landlord-DAO
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
npm install
npm test
```

### Testing
```bash
clarinet test
```

## 📊 Contract Architecture

The contract uses several data structures:

- **Properties Map**: Stores property details, lease information, and status
- **Rental Payments Map**: Tracks monthly rent payments with timestamps
- **Security Deposits Map**: Manages deposit amounts and return status
- **Proposals Map**: Stores DAO proposals with voting details
- **Votes Map**: Records individual votes on proposals
- **DAO Members Map**: Tracks member stakes and join dates

## ⚠️ Important Notes

- **Block Heights**: Contract uses `burn-block-height` for time-based operations
- **Payment Months**: Calculated as `block-height / 144` (approximately daily blocks)
- **Stake Weight**: Voting power is proportional to staked STX amount
- **Security**: Always verify property ownership before operations

## 🔐 Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Unauthorized access
- `u103` - Resource already exists
- `u104` - Insufficient funds
- `u105` - Invalid amount
- `u106` - Property occupied
- `u107` - Lease not active
- `u108` - Voting period closed
- `u109` - Already voted

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and check syntax
5. Submit a pull request

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

## 🌟 Future Enhancements

- Multi-signature property management
- Rental insurance integration
- Automated rent escalation
- Property maintenance tracking
- Tenant screening mechanisms
- Integration with property management platforms

---

Built with ❤️ on Stacks blockchain 🔗
