
## 🌟 Overview

FranDAO is a revolutionary blockchain-based system that enables collective ownership and governance of retail franchises. Built on the Stacks blockchain using Clarity smart contracts, FranDAO democratizes franchise ownership by allowing multiple investors to pool resources and collectively manage franchise operations.

## 🚀 Core Features

### Franchise Management
- **Franchise Registration**: Register new franchise opportunities with detailed metadata
- **Collective Investment**: Allow multiple investors to contribute STX tokens toward franchise purchases
- **Ownership Distribution**: Automatically calculate and track ownership percentages based on contributions
- **Revenue Sharing**: Distribute franchise profits proportionally among token holders

### DAO Governance
- **Proposal System**: Submit and vote on operational decisions, expansion plans, and strategic initiatives
- **Democratic Voting**: Each token holder votes with weight proportional to their ownership stake
- **Transparent Operations**: All decisions and financial transactions recorded on-chain
- **Management Oversight**: Community-driven oversight of franchise operations

## 📋 System Architecture

### Smart Contracts

#### 1. Franchise Registry (`franchise-registry.clar`)
The core contract managing franchise operations:
- Franchise registration and metadata storage
- Investment tracking and ownership calculations
- Revenue distribution mechanisms
- Basic operational functions

#### 2. Governance Voting (`governance-voting.clar`)
The governance layer handling decision-making:
- Proposal creation and management
- Voting mechanisms and vote tallying
- Proposal execution and implementation
- Governance token management

## 🔧 Technical Specifications

### Data Structures

**Franchise Data:**
```clarity
{
  id: uint,
  name: (string-ascii 50),
  location: (string-ascii 100),
  investment-required: uint,
  current-funding: uint,
  owner-count: uint,
  status: (string-ascii 20),
  created-at: uint
}
```

**Investment Records:**
```clarity
{
  franchise-id: uint,
  investor: principal,
  amount: uint,
  ownership-percent: uint,
  invested-at: uint
}
```

**Governance Proposals:**
```clarity
{
  id: uint,
  proposer: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  votes-for: uint,
  votes-against: uint,
  status: (string-ascii 20),
  created-at: uint,
  expires-at: uint
}
```

## 🎯 Key Functions

### Franchise Operations
- `register-franchise`: Create new franchise opportunities
- `invest-in-franchise`: Contribute STX to franchise funding
- `distribute-revenue`: Share profits among investors
- `get-franchise-details`: Retrieve franchise information
- `get-investor-ownership`: Check ownership percentage

### Governance Functions
- `create-proposal`: Submit new governance proposals
- `cast-vote`: Vote on active proposals
- `execute-proposal`: Implement approved decisions
- `get-voting-power`: Check individual voting weight
- `get-proposal-status`: Track proposal progress

## 🛠️ Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet configured
- Node.js and npm/yarn

### Installation
1. Clone the repository
2. Install dependencies: `npm install`
3. Run tests: `clarinet test`
4. Deploy to devnet: `clarinet deploy --devnet`

### Usage Examples

**Register a New Franchise:**
```clarity
(contract-call? .franchise-registry register-franchise
  "Pizza Palace Downtown"
  "123 Main Street, City"
  u1000000)  ;; 1,000,000 microSTX required
```

**Invest in a Franchise:**
```clarity
(contract-call? .franchise-registry invest-in-franchise
  u1  ;; franchise-id
  u100000)  ;; 100,000 microSTX investment
```

**Create a Governance Proposal:**
```clarity
(contract-call? .governance-voting create-proposal
  "Expand to Second Location"
  "Proposal to open another Pizza Palace location on Oak Street")
```

## 💡 Use Cases

1. **Small Business Investment**: Enable community investment in local franchise opportunities
2. **Franchise Expansion**: Fund growth through collective ownership models
3. **Democratic Management**: Ensure fair decision-making in franchise operations
4. **Profit Sharing**: Transparent and automatic revenue distribution
5. **Risk Distribution**: Spread investment risk across multiple participants

## 🔒 Security Features

- **Access Control**: Role-based permissions for different operations
- **Ownership Verification**: Cryptographic proof of investment and ownership
- **Immutable Records**: All transactions permanently recorded on blockchain
- **Multi-signature Support**: Require multiple approvals for critical decisions
- **Emergency Controls**: Built-in safeguards for unexpected situations

## 📈 Future Enhancements

- Integration with real-world franchise systems
- Advanced governance mechanisms (quadratic voting, delegation)
- Cross-chain compatibility
- Mobile app interface
- Legal framework integration
- Automated compliance reporting

## 🤝 Contributing

We welcome contributions to FranDAO! Please read our contributing guidelines and submit pull requests for any improvements.

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For support, questions, or feature requests, please:
- Open an issue on GitHub
- Join our Discord community
- Email: support@frandao.org

---

**Disclaimer**: This is an experimental DeFi project. Cryptocurrency investments carry risk. Please do your own research and invest responsibly.
