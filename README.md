# Creator-Fan Patronage Platform

A direct fan-to-creator support platform eliminating platform fees and payment processor markups. This decentralized system empowers creators with transparent earnings and fans with direct access to exclusive content.

## Overview

The Creator-Fan Patronage Platform is built on the Stacks blockchain using Clarity smart contracts. It provides a trustless, transparent infrastructure for fan-to-creator relationships without intermediaries taking excessive cuts.

## Features

### For Fans
- **Monthly Subscriptions**: Support creators through recurring subscriptions with tiered benefits
- **One-Time Tips**: Send instant tips during live streams and content releases
- **Exclusive Content Access**: Unlock patron-only content based on subscription status
- **Gift Subscriptions**: Purchase memberships for other fans
- **Multi-Creator Bundles**: Subscribe to multiple creators at reduced combined prices
- **Transparent Tracking**: View exactly where your support goes

### For Creators
- **Predictable Income**: Recurring subscription revenue with churn forecasting
- **Minimal Fees**: Keep more of what you earn compared to traditional platforms
- **Flexible Tiers**: Create custom membership levels with different benefits
- **Project Funding**: Set milestone-based goals for specific projects
- **Collaboration Support**: Automated revenue sharing for creator collaborations
- **Professional Treatment**: Tax documents and earnings dashboards provided

## Smart Contracts

### subscription-manager
Manages all aspects of fan subscriptions including:
- Recurring billing with flexible cycles (monthly, annual)
- Membership tier management and transitions
- Pro-rated billing for upgrades/downgrades
- Gift subscription functionality
- Access control for exclusive content
- Subscription analytics and forecasting

### patronage-distributor
Handles all payment distribution including:
- Instant tip processing during live events
- Low-fee subscription revenue distribution
- Multi-creator bundle revenue splitting
- Project-based milestone funding
- Transparent earnings dashboards
- Collaboration revenue sharing
- Tax document generation

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Version Control**: Git/GitHub

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js and npm

### Installation

```bash
git clone <repository-url>
cd creator-fan-patronage
clarinet check
```

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Architecture

The platform uses two independent smart contracts working in tandem:

1. **Subscription Manager**: Acts as the access control and membership system, tracking active subscriptions, tier levels, and content permissions.

2. **Patronage Distributor**: Functions as the payment processor and financial backend, handling all monetary transactions and revenue distribution.

This separation ensures security, modularity, and easier auditing of financial operations.

## Revenue Model

Unlike traditional platforms that take 30-50% of creator earnings:
- Platform fee: ~5% (one of the lowest in the industry)
- Payment processing: Blockchain transaction fees only
- No hidden charges or surprise deductions
- Complete transparency on all financial flows

## Security

All smart contracts are:
- Open source and auditable
- Immutable once deployed
- Non-custodial (creators control their funds)
- Tested extensively before mainnet deployment

## Roadmap

- [x] Core subscription system
- [x] Payment distribution infrastructure
- [ ] Frontend web application
- [ ] Mobile apps (iOS/Android)
- [ ] Content hosting integration
- [ ] Advanced analytics dashboard
- [ ] Multi-chain support

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for any improvements.

## License

MIT License - see LICENSE file for details

## Support

For questions, issues, or feature requests, please open an issue on GitHub or contact the development team.

## Acknowledgments

Built with support from the Stacks community and inspired by the creator economy movement.
