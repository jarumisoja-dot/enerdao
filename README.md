
## Overview

EnerDAO is a blockchain-based platform for tokenized community energy cooperatives that enables collective ownership, democratic governance, and peer-to-peer energy trading. The system allows communities to pool resources, invest in renewable energy projects, and share both the costs and benefits of clean energy generation.

## System Architecture

### Core Components

1. **Energy Cooperative Contract** (`energy-coop.clar`)
   - Membership management and governance tokens
   - Collective investment and funding mechanisms
   - Democratic voting on energy projects
   - Dividend distribution from energy sales
   - Cooperative governance and member rights

2. **Energy Trading Contract** (`energy-trading.clar`)
   - Peer-to-peer energy trading marketplace
   - Energy production and consumption tracking
   - Dynamic pricing based on supply and demand
   - Credits and rewards for renewable energy producers
   - Grid balancing and energy storage coordination

## Features

### Cooperative Membership
- **Tokenized Ownership**: Members receive governance tokens based on their investment
- **Democratic Governance**: One-token-one-vote system for project decisions
- **Investment Pools**: Collective funding for solar panels, wind turbines, and storage
- **Profit Sharing**: Automatic dividend distribution from energy sales revenue
- **Member Benefits**: Reduced energy costs and priority access to clean energy

### Energy Trading
- **P2P Energy Exchange**: Direct trading between producers and consumers
- **Smart Pricing**: Dynamic rates based on real-time supply and demand
- **Green Certificates**: Tradeable certificates for renewable energy production
- **Grid Services**: Participation in demand response and grid stabilization
- **Storage Management**: Coordinated use of community battery systems

### Transparency & Trust
- **Immutable Records**: All energy transactions recorded on blockchain
- **Real-time Data**: Live energy production and consumption metrics
- **Fair Pricing**: Algorithmic pricing prevents market manipulation
- **Audit Trail**: Complete history of investments and energy flows

## Smart Contract Details

### Data Types

#### Member Structure
```clarity
{
  wallet: principal,
  shares: uint,                    ; Governance tokens owned
  investment: uint,                ; Total investment in microSTX
  energy-consumed: uint,           ; Total kWh consumed
  energy-produced: uint,           ; Total kWh produced
  dividends-claimed: uint,         ; Dividends claimed in microSTX
  join-date: uint,                 ; Block height when joined
  active: bool                     ; Membership status
}
```

#### Energy Project Structure
```clarity
{
  id: uint,
  name: (string-ascii 100),
  description: (string-ascii 500),
  project-type: uint,              ; 1=solar, 2=wind, 3=hydro, 4=storage
  capacity-kw: uint,               ; Generation capacity in kW
  cost-ustx: uint,                 ; Project cost in microSTX
  funding-raised: uint,            ; Amount raised so far
  funding-target: uint,            ; Target funding amount
  start-date: uint,                ; Project start block height
  completion-date: (optional uint), ; When project was completed
  operational: bool,               ; Whether generating energy
  created-by: principal,
  created-at: uint
}
```

#### Energy Trade Structure
```clarity
{
  id: uint,
  seller: principal,
  buyer: (optional principal),     ; None if open market order
  energy-kwh: uint,                ; Amount of energy in kWh
  price-per-kwh: uint,             ; Price in microSTX per kWh
  total-price: uint,               ; Total transaction value
  trade-type: uint,                ; 1=spot, 2=future, 3=contract
  delivery-date: uint,             ; When energy should be delivered
  completed: bool,                 ; Whether trade was executed
  created-at: uint,
  completed-at: (optional uint)
}
```

#### Energy Production Record
```clarity
{
  producer: principal,
  project-id: uint,
  energy-kwh: uint,                ; Energy produced in kWh
  timestamp: uint,                 ; Production timestamp
  price-earned: uint,              ; Revenue from this production
  green-credits: uint              ; Environmental credits earned
}
```

## Key Functions

### Energy Cooperative Contract

#### Membership Functions
- `join-cooperative`: Become a member by purchasing shares
- `invest-in-project`: Contribute funds to specific energy projects
- `propose-project`: Submit new renewable energy project for community vote
- `vote-on-project`: Cast votes on proposed projects
- `claim-dividends`: Withdraw earned dividends from energy sales

#### Project Management
- `create-project`: Add new renewable energy project
- `fund-project`: Allocate community funds to approved projects
- `update-project-status`: Mark projects as operational or completed
- `calculate-project-returns`: Determine ROI for completed projects

#### Governance Functions
- `get-voting-power`: Calculate member's voting weight
- `execute-project-vote`: Implement approved project decisions
- `distribute-profits`: Allocate energy sale profits to members
- `update-member-shares`: Adjust member ownership based on investments

### Energy Trading Contract

#### Trading Functions
- `create-energy-offer`: List energy for sale on the marketplace
- `buy-energy`: Purchase energy from available offers
- `create-energy-request`: Post demand for energy at specific price
- `match-trades`: Automatically match buyers and sellers
- `settle-trade`: Complete energy delivery and payment

#### Production Tracking
- `record-production`: Log energy generated by community assets
- `record-consumption`: Track member energy usage
- `calculate-net-metering`: Determine net energy position for members
- `issue-green-credits`: Award environmental certificates

#### Market Functions
- `get-market-price`: Current energy price based on supply/demand
- `get-energy-balance`: Member's net energy position
- `calculate-savings`: Determine cost savings vs. utility rates
- `get-trade-history`: Historical energy trading data

## Economic Model

### Investment & Ownership
- **Share Structure**: 1 share = 1 STX invested + voting rights
- **Minimum Investment**: 100 STX to become a cooperative member
- **Maximum Ownership**: No single member can own > 20% of shares
- **Lock-up Period**: 6-month minimum holding period for shares

### Revenue Streams
1. **Energy Sales**: Revenue from selling excess energy to grid/members
2. **Grid Services**: Income from providing grid balancing services
3. **Green Credits**: Sale of renewable energy certificates
4. **Storage Services**: Revenue from battery storage operations

### Cost Allocation
- **Project Costs**: Shared proportionally based on ownership
- **Maintenance**: Ongoing costs distributed among members
- **Operations**: Management and system costs deducted from revenue
- **Platform Fees**: Small fee (1%) for using EnerDAO platform

## Governance Mechanism

### Voting System
- **Proposal Threshold**: 5% of total shares needed to propose projects
- **Voting Period**: 7 days (1008 blocks) for each proposal
- **Quorum Requirement**: 30% of shares must participate in vote
- **Approval Threshold**: 60% majority needed to approve projects
- **Vote Delegation**: Members can delegate voting rights to others

### Decision Types
1. **Project Funding**: Approval of new renewable energy investments
2. **Budget Allocation**: Distribution of cooperative funds
3. **Policy Changes**: Updates to cooperative rules and governance
4. **Member Issues**: Disputes and membership status changes
5. **Strategic Decisions**: Major changes to cooperative direction

## Technical Architecture

### Energy Data Integration
- **IoT Sensors**: Smart meters for real-time production/consumption data
- **Grid Integration**: Connection to local utility grid systems
- **Weather APIs**: Solar and wind forecasting for production planning
- **Market APIs**: Real-time energy price feeds from local markets

### Security Features
- **Multi-signature**: Large transactions require multiple approvals
- **Time Locks**: Delays on significant fund movements
- **Role-Based Access**: Different permissions for members and operators
- **Audit Logging**: All actions recorded immutably on blockchain

## Installation and Setup

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js and npm
- Access to energy meter data (for production deployment)

### Installation Steps

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd enerdao
   ```

2. **Install dependencies**
   ```bash
   npm install
   ```

3. **Check contract syntax**
   ```bash
   clarinet check
   ```

4. **Run tests**
   ```bash
   clarinet test
   ```

5. **Deploy to testnet**
   ```bash
   clarinet deploy --testnet
   ```

## Usage Examples

### Joining a Cooperative
```clarity
(contract-call? .energy-coop join-cooperative u1000000) ;; Invest 1 STX
```

### Creating an Energy Project
```clarity
(contract-call? .energy-coop create-project
  "Community Solar Farm"
  "50kW solar installation on community center roof"
  u1  ;; Solar project type
  u50 ;; 50kW capacity
  u50000000 ;; 50 STX cost
)
```

### Trading Energy
```clarity
(contract-call? .energy-trading create-energy-offer
  u100 ;; 100 kWh
  u50  ;; 0.05 STX per kWh
  u1   ;; Spot trade
  (+ burn-block-height u144) ;; Deliver in ~1 day
)
```

### Buying Energy
```clarity
(contract-call? .energy-trading buy-energy
  u1  ;; Trade ID
  u100 ;; 100 kWh
)
```

## Configuration

### Clarinet.toml
The project includes pre-configured settings for:
- Local development environment
- Testnet deployment
- Mainnet deployment (when ready)

### Environment Variables
Set the following environment variables:
- `COOP_ADMIN_ADDRESS`: Principal address for cooperative administrator
- `MIN_INVESTMENT_USTX`: Minimum investment to join (default: 100000000 = 100 STX)
- `MAX_OWNERSHIP_PERCENT`: Maximum ownership percentage per member (default: 20)
- `VOTING_PERIOD_BLOCKS`: Voting duration in blocks (default: 1008 = ~7 days)

## Testing

The project includes comprehensive tests for:
- Cooperative membership and governance
- Energy project creation and funding
- Democratic voting mechanisms
- Energy trading and marketplace functions
- Dividend distribution and profit sharing

Run tests with:
```bash
clarinet test
```

## Deployment

### Local Development
```bash
clarinet console
```

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## API Reference

### Error Codes
- `u100`: Unauthorized access
- `u101`: Invalid parameters
- `u102`: Member not found
- `u103`: Project not found
- `u104`: Insufficient funds
- `u105`: Invalid voting period
- `u106`: Project not operational
- `u107`: Trade not found
- `u108`: Energy balance insufficient
- `u109`: Maximum ownership exceeded
- `u110`: Minimum investment not met

### Events
The contracts emit events for:
- New member registrations
- Energy project proposals and approvals
- Energy trades and settlements
- Dividend distributions
- Governance votes

## Economic Benefits

### For Community Members
- **Reduced Energy Costs**: 20-40% savings on electricity bills
- **Investment Returns**: 5-8% annual dividends from energy sales
- **Energy Independence**: Reduced reliance on traditional utilities
- **Environmental Impact**: Direct contribution to renewable energy adoption

### For Communities
- **Local Economic Development**: Keeps energy dollars in community
- **Grid Resilience**: Distributed generation improves reliability
- **Environmental Benefits**: Reduced carbon footprint
- **Democratic Control**: Community ownership of energy infrastructure

## Regulatory Compliance

### Energy Regulations
- **Net Metering**: Compatible with existing net metering policies
- **Grid Interconnection**: Meets utility interconnection standards
- **Energy Trading**: Complies with local energy market regulations
- **Consumer Protection**: Transparent pricing and fair trading practices

### Financial Regulations
- **Securities Compliance**: Governance tokens structured as utility tokens
- **Anti-Money Laundering**: KYC procedures for large investments
- **Tax Reporting**: Automated reporting for dividend distributions
- **Consumer Finance**: Fair lending practices for energy financing

## Roadmap

### Phase 1: Core Platform
- ✅ Smart contract development
- ✅ Basic trading functionality
- ✅ Governance mechanisms
- 🔄 Community testing

### Phase 2: Integration
- 📅 IoT sensor integration
- 📅 Grid connectivity APIs
- 📅 Mobile applications
- 📅 Energy forecasting

### Phase 3: Expansion
- 📅 Multi-community networks
- 📅 Advanced trading features
- 📅 Carbon credit marketplace
- 📅 Energy storage optimization

### Phase 4: Scale
- 📅 Regional energy networks
- 📅 Utility partnerships
- 📅 Policy advocacy
- 📅 Global platform

## Support and Documentation

For additional support and documentation:
- Check the `tests/` directory for usage examples
- Review the inline comments in contract files
- Consult the Clarity language documentation
- Join the EnerDAO community forums
- Contact support for technical issues

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## Acknowledgments

- Thanks to the Stacks community for blockchain infrastructure
- Renewable energy advocates for inspiration and guidance
- Open source contributors for tools and libraries
- Community cooperatives for real-world testing and feedback

## Changelog

### v1.0.0 (Current)
- Initial release
- Core cooperative functionality
- Basic energy trading
- Democratic governance system
- Dividend distribution mechanism

### Future Versions
- Advanced trading features
- Grid integration capabilities
- Mobile application interface
- Cross-community energy sharing