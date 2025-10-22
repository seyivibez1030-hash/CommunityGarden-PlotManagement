# CommunityGarden-PlotManagement

Shared garden space coordination with plot assignments, resource sharing, and harvest tracking.

## Overview

The CommunityGarden-PlotManagement system is a blockchain-based solution for coordinating shared community garden spaces. It provides transparent and efficient management of garden plots, shared resources, harvest donations, and community rewards, ensuring fair access and encouraging active participation in sustainable urban agriculture.

## System Architecture

This system consists of four independent smart contracts, each handling a specific aspect of community garden management:

### 1. Garden Plot Registry (`garden-plot-registry`)

Tracks plot assignments, waiting lists, size allocations, and accessibility features for community garden spaces.

**Key Features:**
- Plot assignment and tracking
- Waiting list management for plot availability
- Size allocation tracking (small, medium, large plots)
- Accessibility feature logging (wheelchair accessible, raised beds, etc.)
- Plot transfer and termination functionality
- Seasonal plot renewal tracking

### 2. Resource Sharing System (`resource-sharing-system`)

Manages tool libraries, water schedules, compost access, and seed exchanges to promote efficient resource utilization.

**Key Features:**
- Tool library management with check-in/check-out system
- Water schedule coordination to prevent conflicts
- Compost bin access tracking
- Seed exchange program management
- Resource availability status
- Maintenance and repair logging

### 3. Harvest Donation Tracker (`harvest-donation-tracker`)

Logs produce donations to food banks, tracks surplus sharing, and coordinates distribution to maximize community impact.

**Key Features:**
- Produce donation logging with quantities and types
- Food bank partnership tracking
- Surplus distribution coordination
- Seasonal harvest statistics
- Donation recipient verification
- Impact measurement and reporting

### 4. Gardening Community Rewards (`gardening-community-rewards`)

Token incentives for tool donors, composting volunteers, and food donation contributors to encourage community engagement.

**Key Features:**
- Token-based reward system
- Points for various contributions (tools, compost, donations)
- Volunteer hour tracking
- Reward redemption system
- Leaderboard functionality
- Seasonal reward distribution

## Technical Specifications

- **Language:** Clarity (Stacks Blockchain)
- **Framework:** Clarinet
- **Contract Architecture:** Independent contracts (no cross-contract calls)
- **Data Storage:** On-chain maps and variables

## Getting Started

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) installed
- Stacks wallet for deployment
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd CommunityGarden-PlotManagement
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

### Deployment

Deploy contracts to testnet or mainnet using Clarinet:

```bash
clarinet deploy --testnet
```

## Contract Interactions

Each contract provides public functions for:
- **Registration/Creation:** Add new plots, resources, donations, or members
- **Updates:** Modify existing records and status
- **Queries:** Read-only functions to retrieve data
- **Management:** Administrative functions for authorized users

## Use Cases

1. **Urban Gardeners:** Secure plot assignments and access shared resources
2. **Community Coordinators:** Manage garden operations transparently
3. **Food Banks:** Track donations and coordinate pickups
4. **Volunteers:** Earn rewards for community contributions
5. **Local Government:** Monitor community garden impact and engagement

## Security Considerations

- Owner-only administrative functions
- Input validation for all public functions
- Status checks to prevent invalid state transitions
- Read-only functions for public data access

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Test your changes with `clarinet check` and `clarinet test`
4. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For questions or issues, please open an issue on GitHub or contact the maintainers.

## Acknowledgments

Built with Clarinet and Clarity for the Stacks blockchain ecosystem, supporting sustainable urban agriculture and community engagement.
