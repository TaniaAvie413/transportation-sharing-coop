# Transportation Sharing Cooperative

A decentralized cooperative platform for shared community transportation built on the Stacks blockchain using Clarity smart contracts.

## Overview

The Transportation Sharing Cooperative enables communities to collectively own and manage shared transportation resources including cars, bikes, and other vehicles. The platform promotes sustainable transportation through ride coordination, fair pricing based on actual usage, and community governance models.

## Core Features

### Vehicle Sharing
- **Fleet Management**: Track and manage a diverse fleet of shared vehicles (cars, bikes, scooters)
- **Reservation System**: Members can reserve vehicles for specific time periods
- **Access Control**: Secure vehicle access through blockchain-verified permissions
- **Usage Tracking**: Monitor individual and collective usage patterns
- **Maintenance Coordination**: Schedule and track maintenance activities
- **Dynamic Pricing**: Fair pricing calculations based on usage, vehicle type, and demand

### Ride Coordination
- **Carpooling**: Match community members traveling similar routes
- **Commute Coordination**: Regular ride sharing for daily commutes
- **Event Transportation**: Organize group transportation for community events
- **Carbon Footprint Tracking**: Monitor and celebrate environmental impact reduction
- **Cost Sharing**: Automatically calculate and distribute fuel and maintenance costs
- **Traveler Matching**: Connect compatible travelers based on routes, schedules, and preferences

## Technology Stack

- **Blockchain**: Stacks blockchain
- **Smart Contracts**: Clarity programming language
- **Development Tool**: Clarinet

## Smart Contracts

### vehicle-sharing.clar
Manages the shared vehicle fleet including:
- Vehicle registration and metadata
- Reservation management
- Usage tracking and pricing
- Maintenance scheduling
- Member access control

### ride-coordination.clar
Coordinates ride sharing among members:
- Ride posting and matching
- Traveler compatibility
- Cost distribution
- Carbon footprint calculations
- Community impact metrics

## Benefits

- **Cost Efficiency**: Share transportation costs across the community
- **Environmental Impact**: Reduce carbon emissions through optimized vehicle usage
- **Community Building**: Foster connections among community members
- **Flexible Access**: Use vehicles when needed without ownership burden
- **Transparent Pricing**: Blockchain-based fair pricing and cost distribution
- **Democratic Governance**: Community-owned and operated model

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- [Stacks wallet](https://www.hiro.so/wallet) for transaction signing

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd transportation-sharing-coop

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Development

```bash
# Start Clarinet console
clarinet console

# Deploy to testnet
clarinet deploy --testnet
```

## Contract Architecture

The system uses two independent contracts without cross-contract calls or trait dependencies:

1. **Vehicle Sharing Contract**: Handles all vehicle-related operations
2. **Ride Coordination Contract**: Manages ride sharing and carpooling

Both contracts maintain their own state and can be used independently or together for a complete transportation sharing solution.

## Use Cases

- **Urban Communities**: Neighborhood car sharing programs
- **University Campuses**: Student transportation cooperatives
- **Rural Areas**: Community vehicle pools for essential services
- **Coworking Spaces**: Shared commute coordination
- **Eco-Villages**: Sustainable transportation initiatives

## Community Governance

The cooperative model ensures:
- Democratic decision-making on fleet expansion
- Fair pricing policy determination
- Maintenance priority voting
- Conflict resolution mechanisms
- Transparent financial management

## Contributing

Contributions are welcome! Please ensure:
- All contracts pass `clarinet check`
- Code follows Clarity best practices
- Changes maintain backward compatibility
- Documentation is updated accordingly

## License

MIT License - See LICENSE file for details

## Support

For questions, issues, or suggestions, please open an issue in the repository.

## Roadmap

- [ ] Mobile app integration
- [ ] Real-time vehicle availability tracking
- [ ] Integration with electric vehicle charging stations
- [ ] Multi-city cooperative network
- [ ] Enhanced matching algorithms for ride coordination
- [ ] Gamification for environmental impact
