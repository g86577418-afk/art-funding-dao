
A decentralized autonomous organization built on Stacks blockchain that enables community-driven funding for public art projects. Artists submit proposals for their creative visions, and token holders vote to determine which projects receive funding from the community treasury.

## Overview

The Art Funding DAO contract provides a complete governance system where:

- Artists can submit detailed proposals for public art projects with funding requests
- Community members holding governance tokens can vote on active proposals
- Proposals that meet quorum and approval thresholds receive automatic funding
- The DAO maintains a transparent treasury funded by community contributions
- Multiple proposals can run concurrently with configurable voting periods

## Core Features

### Proposal Submission
Artists submit proposals containing:
- Project title and detailed description
- Funding amount requested in microSTX
- Expected completion timeline
- Artist wallet address for fund distribution

### Community Voting
- Token-weighted voting system where voting power corresponds to token holdings
- Each address can vote once per proposal (for or against)
- Configurable voting periods (default: 1440 blocks ~10 days)
- Real-time vote tallying and result tracking

### Treasury Management
- Community members can contribute STX to the treasury
- Automatic fund distribution when proposals pass
- Transparent balance tracking
- Security measures preventing unauthorized withdrawals

### Proposal Lifecycle
1. **Submitted** - Artist creates proposal, voting begins
2. **Active** - Community voting period is open
3. **Passed** - Met quorum and approval threshold, funds distributed
4. **Rejected** - Failed to meet voting requirements
5. **Expired** - Voting period ended without reaching quorum

## Technical Architecture

### Data Structures

**Proposals**
- Unique ID tracking
- Artist information
- Funding details
- Vote counts (for/against)
- Status and timestamps
- Voting period configuration

**Governance Tokens**
- SIP-010 compliant token standard
- Transferable voting rights
- Initial distribution to founding members
- Balance tracking per address

**Treasury**
- STX balance management
- Contribution tracking
- Distribution records

### Key Functions

**Public Functions**
- `submit-proposal` - Artists create funding requests
- `vote-on-proposal` - Token holders cast votes
- `finalize-proposal` - Close voting and execute results
- `contribute-to-treasury` - Add funds to the DAO
- `transfer-tokens` - Move governance tokens between addresses

**Read-Only Functions**
- `get-proposal` - Retrieve proposal details
- `get-proposal-status` - Check current state
- `get-vote-count` - View vote tallies
- `get-treasury-balance` - Check available funds
- `get-token-balance` - View voting power

### Governance Parameters

- **Quorum Requirement**: 30% of total token supply must participate
- **Approval Threshold**: 66% of votes must be in favor
- **Voting Period**: 1440 blocks (~10 days)
- **Minimum Proposal Amount**: 1 STX
- **Maximum Proposal Amount**: Limited by treasury balance

## Usage Examples

### Submitting a Proposal
```clarity
(contract-call? .art-funding-dao submit-proposal 
    "Downtown Mural Project"
    "A vibrant 40-foot mural celebrating local culture and history"
    u10000000000
    u30)
```

### Voting on a Proposal
```clarity
(contract-call? .art-funding-dao vote-on-proposal u1 true)
```

### Contributing to Treasury
```clarity
(contract-call? .art-funding-dao contribute-to-treasury u5000000000)
```

### Checking Proposal Status
```clarity
(contract-call? .art-funding-dao get-proposal u1)
```

## Security Considerations

- Proposals cannot be modified after submission
- Double voting prevention per address
- Treasury funds only released to approved proposals
- Voting period enforcement prevents premature finalization
- Integer overflow protection on all arithmetic operations

## Development

Built with Clarinet development framework for Clarity smart contracts on Stacks blockchain.

### Requirements
- Clarinet CLI
- Node.js and npm

### Testing
```bash
clarinet check
clarinet test
```

## License

MIT License - Open source for community benefit
