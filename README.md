# AdvisorScore

A decentralized reputation oracle for advisory specialists built on the Stacks blockchain. AdvisorScore provides transparent, portfolio-backed reputation scoring that measures project success rates, client satisfaction, and industry expertise with time-decay mechanisms to maintain score relevance.

## Overview

AdvisorScore enables advisors to build verifiable on-chain reputations while giving clients the tools to evaluate and select qualified advisors based on proven track records. The system automatically calculates reputation scores using a composite formula that weighs both project success rates and client ratings, with built-in time decay to ensure scores reflect current performance.

## Features

- **Advisor Registration**: Professionals can register on-chain with their expertise areas
- **Project Tracking**: Complete lifecycle management from project creation to completion
- **Success Rate Metrics**: Automated tracking of successful vs total projects
- **Client Rating System**: 5-star rating system for completed projects with duplicate prevention
- **Composite Reputation Scoring**: Algorithmic scoring combining success rates (50%) and average ratings (50%)
- **Time-Decay Mechanism**: Scores decay at 5% per month to reflect recent performance
- **Portfolio Verification**: On-chain project history provides verifiable track records
- **Advisor Profile Management**: Update expertise areas and activate/deactivate accounts
- **Anti-Gaming Protections**: One rating per client per project, completion verification required

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0

### Scoring Algorithm

The reputation score is calculated using the following formula:

```
Score = (Success Rate × 50) + (Average Rating × 20)
```

- Success Rate: Percentage of successful projects (0-100)
- Average Rating: Client ratings on 1-5 scale, multiplied by 100 (0-500)
- Maximum Score: 10,000 points (for precision)

### Time Decay

Scores decay over time to prioritize recent performance:
- Decay Rate: 5% per month (95% retention)
- Block-based calculation: ~4,320 blocks per month (assuming 10-minute block times)
- Decay applies automatically when scores are queried

### Data Structure

**Advisor Profile**:
- Registration timestamp
- Expertise areas (up to 256 characters)
- Total projects count
- Successful projects count
- Total rating points
- Rating count
- Active status

**Project Record**:
- Advisor principal
- Client principal
- Creation timestamp
- Completion timestamp (optional)
- Success status
- Rating (1-5 scale, optional)
- Description (up to 256 characters)
- Rating status flag

**Reputation Score**:
- Base score (0-10,000)
- Last updated block height
- Success rate percentage
- Average rating (×100)

## Installation

### Prerequisites

- Node.js 18 or higher
- Clarinet CLI
- Stacks Wallet

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AdvisorScore
```

2. Install dependencies:
```bash
cd AdvisorScore_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Register as an Advisor

```clarity
(contract-call? .AdvisorScore register-advisor "Blockchain Development, Smart Contract Auditing, DeFi Strategy")
```

### Update Expertise

```clarity
(contract-call? .AdvisorScore update-expertise "Web3 Consulting, Tokenomics Design")
```

### Create a Project

Clients create projects and assign them to advisors:

```clarity
(contract-call? .AdvisorScore create-project 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM "Smart contract development for DEX")
```

### Complete a Project

Either the advisor or client can mark a project as complete:

```clarity
(contract-call? .AdvisorScore complete-project u1 true)
```
- `u1`: Project ID
- `true`: Success status

### Rate an Advisor

Clients rate advisors after project completion:

```clarity
(contract-call? .AdvisorScore rate-advisor u1 u5)
```
- `u1`: Project ID
- `u5`: Rating (1-5 scale)

### Query Advisor Profile

```clarity
(contract-call? .AdvisorScore get-advisor 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Get Reputation Score

Returns the current score with time decay applied:

```clarity
(contract-call? .AdvisorScore get-reputation-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Get Advisor's Projects

```clarity
(contract-call? .AdvisorScore get-advisor-projects 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Deactivate Account

```clarity
(contract-call? .AdvisorScore deactivate-advisor)
```

### Reactivate Account

```clarity
(contract-call? .AdvisorScore reactivate-advisor)
```

## Contract Functions Documentation

### Public Functions

#### `register-advisor`
**Parameters**: `expertise (string-ascii 256)`

Registers a new advisor with their expertise areas. Returns error if already registered or expertise is empty.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-INVALID-PARAMETERS` (u105): Empty expertise string
- `ERR-ALREADY-REGISTERED` (u107): Advisor already registered

---

#### `update-expertise`
**Parameters**: `expertise (string-ascii 256)`

Updates an existing advisor's expertise areas.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered
- `ERR-INVALID-PARAMETERS` (u105): Empty expertise string

---

#### `create-project`
**Parameters**:
- `advisor (principal)`: The advisor's address
- `description (string-ascii 256)`: Project description

Creates a new project assigned to an advisor. Caller becomes the client.

**Returns**: `(ok project-id)` on success

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered or inactive
- `ERR-INVALID-PARAMETERS` (u105): Empty description

---

#### `complete-project`
**Parameters**:
- `project-id (uint)`: The project ID
- `success (bool)`: Whether the project was successful

Marks a project as complete. Can be called by either the advisor or client.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-PROJECT-NOT-FOUND` (u103): Invalid project ID
- `ERR-NOT-AUTHORIZED` (u100): Caller is not advisor or client
- `ERR-INVALID-PARAMETERS` (u105): Project already completed

---

#### `rate-advisor`
**Parameters**:
- `project-id (uint)`: The project ID
- `rating (uint)`: Rating from 1-5

Allows clients to rate advisors for completed projects. One rating per project.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-PROJECT-NOT-FOUND` (u103): Invalid project ID
- `ERR-INVALID-RATING` (u104): Rating not in 1-5 range
- `ERR-NOT-AUTHORIZED` (u100): Caller is not the client
- `ERR-INVALID-PARAMETERS` (u105): Project not completed
- `ERR-PROJECT-ALREADY-RATED` (u106): Project already rated

---

#### `deactivate-advisor`
**Parameters**: None

Deactivates the caller's advisor account. Prevents new projects but maintains history.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered

---

#### `reactivate-advisor`
**Parameters**: None

Reactivates a previously deactivated advisor account.

**Returns**: `(ok true)` on success

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered

---

### Read-Only Functions

#### `get-advisor`
**Parameters**: `advisor (principal)`

Returns the complete advisor profile data.

**Returns**: `(optional advisor-data)`

---

#### `get-project`
**Parameters**: `project-id (uint)`

Returns complete project details.

**Returns**: `(optional project-data)`

---

#### `get-advisor-projects`
**Parameters**: `advisor (principal)`

Returns a list of project IDs for the advisor.

**Returns**: `(optional (list 100 uint))`

---

#### `get-reputation-score`
**Parameters**: `advisor (principal)`

Returns the current reputation score with time decay applied.

**Returns**: `(optional {score: uint, success-rate: uint, avg-rating: uint, last-updated: uint})`

---

#### `get-advisor-count`
**Parameters**: None

Returns the total number of registered advisors.

**Returns**: `(ok uint)`

---

#### `get-project-count`
**Parameters**: None

Returns the total number of projects created.

**Returns**: `(ok uint)`

---

#### `get-success-rate`
**Parameters**: `advisor (principal)`

Returns the advisor's success rate as a percentage.

**Returns**: `(ok uint)` - percentage (0-100)

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered

---

#### `get-average-rating`
**Parameters**: `advisor (principal)`

Returns the advisor's average rating multiplied by 100.

**Returns**: `(ok uint)` - rating × 100 (0-500)

**Errors**:
- `ERR-ADVISOR-NOT-FOUND` (u101): Advisor not registered

---

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract in console:
```clarity
(contract-call? .AdvisorScore register-advisor "Your Expertise")
```

### Testnet Deployment

1. Configure your deployment account in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet check
```

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet deployment settings

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract on Stacks Explorer

### Post-Deployment

After deployment, record the following:
- Contract address
- Deployment transaction ID
- Block height at deployment
- Initial contract owner

## Security Notes

### Access Controls

- **Advisor Registration**: Open to all principals, one registration per address
- **Project Creation**: Any principal can create projects for registered advisors
- **Project Completion**: Only the assigned advisor or project client can mark completion
- **Rating Submission**: Only the project client can submit ratings
- **Profile Updates**: Only the advisor can update their own expertise or account status

### Anti-Gaming Mechanisms

1. **One Rating Per Project**: The `has-been-rated` flag prevents multiple ratings for the same project
2. **Completion Verification**: Projects must be marked complete before rating
3. **Time Decay**: Prevents reputation inflation from old successes
4. **Portfolio Backing**: All scores are tied to verifiable on-chain project history
5. **Immutable Project Records**: Once created, core project data cannot be altered

### Known Limitations

1. **List Size Caps**:
   - Advisors can have maximum 100 projects tracked
   - This is a Clarity limitation for list types

2. **Time Decay Granularity**:
   - Decay calculation is simplified for months 3+
   - Assumes 10-minute block times (may vary)

3. **No Project Disputes**:
   - No mechanism for resolving disagreements about project success
   - Both parties can mark completion (first one wins)

4. **Rating Scale**:
   - Fixed 1-5 scale cannot be customized
   - No detailed feedback storage beyond numeric rating

### Best Practices

1. **Advisor Registration**: Use clear, specific expertise descriptions
2. **Project Descriptions**: Include sufficient detail for transparency
3. **Success Criteria**: Establish clear success criteria before project creation
4. **Timely Rating**: Rate projects promptly after completion for accurate decay calculations
5. **Regular Activity**: Maintain recent projects to prevent score decay
6. **Profile Management**: Keep expertise areas updated as skills evolve

### Audit Recommendations

Before mainnet deployment, consider auditing:
- Reputation score calculation logic
- Time decay implementation
- Access control enforcement
- Integer overflow/underflow protections (Clarity provides built-in safety)
- Map iteration and list handling

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission for action |
| u101 | ERR-ADVISOR-NOT-FOUND | Advisor not registered or inactive |
| u102 | ERR-ADVISOR-ALREADY-EXISTS | Deprecated - not used |
| u103 | ERR-PROJECT-NOT-FOUND | Invalid project ID |
| u104 | ERR-INVALID-RATING | Rating outside 1-5 range |
| u105 | ERR-INVALID-PARAMETERS | Invalid input parameters |
| u106 | ERR-PROJECT-ALREADY-RATED | Project has already been rated |
| u107 | ERR-ALREADY-REGISTERED | Advisor already registered |

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with clear description

## License

ISC

## Support

For issues, questions, or contributions, please open an issue in the repository.
