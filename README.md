# FeedbackDAO

On-chain feedback aggregation protocol for application improvements using token-weighted user voting and feature prioritization via oracle-fed usage analytics.

## Overview

FeedbackDAO is a decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using Clarity. It enables communities to propose, vote on, and prioritize feature requests through a transparent, token-weighted governance system. The protocol integrates oracle-fed usage analytics to calculate feature priority scores, ensuring that both community sentiment and real-world usage data inform development decisions.

## Features

- **Token-Weighted Voting**: Users vote with their feedback tokens, where voting power is proportional to token holdings
- **Feature Proposals**: Token holders can propose new features with title, description, and category
- **Oracle Integration**: External oracles feed usage analytics (page views, user interactions, error reports) to inform feature prioritization
- **Priority Scoring**: Automatic calculation of feature priority based on votes, usage metrics, and category weights
- **Token Locking**: Tokens are locked during active voting periods to prevent double-voting
- **Quorum Requirements**: Features must meet a configurable quorum threshold to pass
- **Category-Based Weighting**: Administrators can assign weights to categories for priority calculations
- **Feedback Submissions**: Users can submit detailed feedback with ratings (1-5) for any feature
- **Governance Controls**: Configurable parameters for minimum tokens, voting period, and quorum percentage

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity (Version 3) |
| Token Standard | SIP-010 Fungible Token |
| Default Voting Period | 1,440 blocks (~10 days) |
| Default Quorum | 10% of total supply |
| Default Minimum Tokens to Propose | 100 tokens |

### Feature Status Lifecycle

| Status Code | Status | Description |
|-------------|--------|-------------|
| 0 | PROPOSED | Initial state, open for voting |
| 1 | ACTIVE | Passed voting, approved for implementation |
| 2 | IMPLEMENTED | Feature has been built and deployed |
| 3 | REJECTED | Did not meet quorum or was voted down |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR_NOT_FOUND | Requested resource does not exist |
| u102 | ERR_ALREADY_EXISTS | Resource already exists |
| u103 | ERR_INVALID_INPUT | Invalid input parameters |
| u104 | ERR_VOTING_CLOSED | Voting period has ended |
| u105 | ERR_ALREADY_VOTED | User has already voted on this feature |
| u106 | ERR_INSUFFICIENT_TOKENS | User lacks required token balance |
| u107 | ERR_ORACLE_ONLY | Function restricted to oracle address |
| u108 | ERR_INVALID_STATUS | Feature is in an invalid state for this operation |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0.0 or higher)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/FeedbackDAO.git
cd FeedbackDAO
```

2. Navigate to the contract directory:
```bash
cd FeedbackDAO_contract
```

3. Install dependencies and check the contract:
```bash
clarinet check
```

4. Run the test suite:
```bash
clarinet test
```

5. Launch the local development console:
```bash
clarinet console
```

## Usage Examples

### Minting Tokens (Admin Only)

```clarity
;; Mint 1000 tokens to a user
(contract-call? .FeedbackDAO mint-tokens 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1000)
```

### Proposing a Feature

```clarity
;; Propose a new dark mode feature
(contract-call? .FeedbackDAO propose-feature
  "Dark Mode Support"
  "Add a dark mode theme option to reduce eye strain during nighttime usage. Should include automatic switching based on system preferences."
  "UI/UX"
)
;; Returns: (ok u1) - the new feature ID
```

### Voting on a Feature

```clarity
;; Vote in favor of feature #1
(contract-call? .FeedbackDAO vote-on-feature u1 true)

;; Vote against feature #1
(contract-call? .FeedbackDAO vote-on-feature u1 false)
```

### Submitting Feedback

```clarity
;; Submit feedback with a 5-star rating
(contract-call? .FeedbackDAO submit-feedback
  u1
  "This feature would greatly improve accessibility. Consider also adding high contrast mode."
  u5
)
```

### Querying Feature Information

```clarity
;; Get feature details
(contract-call? .FeedbackDAO get-feature u1)

;; Check if voting is still active
(contract-call? .FeedbackDAO is-voting-active u1)

;; Get feature priority score
(contract-call? .FeedbackDAO get-feature-priority u1)

;; Get usage analytics
(contract-call? .FeedbackDAO get-usage-analytics u1)
```

### Oracle: Updating Usage Analytics

```clarity
;; Update analytics for feature #1 (oracle only)
(contract-call? .FeedbackDAO update-usage-analytics
  u1      ;; feature-id
  u5000   ;; page-views
  u1200   ;; user-interactions
  u15     ;; error-reports
)
```

### Finalizing Voting

```clarity
;; Finalize voting after the voting period ends
(contract-call? .FeedbackDAO finalize-voting u1)
```

### Unlocking Tokens After Voting

```clarity
;; Unlock tokens after voting period ends
(contract-call? .FeedbackDAO unlock-tokens u1)
```

## Contract Functions Documentation

### Public Functions

#### Token Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `mint-tokens` | `recipient: principal, amount: uint` | Mint feedback tokens to a user (admin only) |

#### Feature Lifecycle

| Function | Parameters | Description |
|----------|------------|-------------|
| `propose-feature` | `title: string-ascii(100), description: string-ascii(500), category: string-ascii(50)` | Create a new feature proposal |
| `vote-on-feature` | `feature-id: uint, vote-for: bool` | Cast a token-weighted vote on a feature |
| `finalize-voting` | `feature-id: uint` | Close voting and determine outcome |
| `mark-implemented` | `feature-id: uint` | Mark an active feature as implemented (admin only) |

#### User Actions

| Function | Parameters | Description |
|----------|------------|-------------|
| `submit-feedback` | `feature-id: uint, feedback: string-ascii(500), rating: uint` | Submit feedback with rating (1-5) |
| `unlock-tokens` | `feature-id: uint` | Reclaim locked tokens after voting ends |

#### Oracle Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `update-usage-analytics` | `feature-id: uint, page-views: uint, user-interactions: uint, error-reports: uint` | Update feature usage metrics (oracle only) |

#### Administration

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-oracle-address` | `new-oracle: principal` | Update the oracle address (admin only) |
| `set-category-weight` | `category: string-ascii(50), weight: uint` | Set priority weight for a category (0-100) |
| `update-governance-params` | `new-min-tokens: uint, new-voting-period: uint, new-quorum: uint` | Update governance parameters (admin only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-feature` | `feature-id: uint` | Feature details or none |
| `get-user-vote` | `feature-id: uint, voter: principal` | User's vote details or none |
| `get-user-balance` | `user: principal` | User's token balance and locked amount |
| `get-usage-analytics` | `feature-id: uint` | Analytics data for a feature |
| `get-user-feedback` | `feature-id: uint, user: principal` | User's feedback for a feature |
| `get-category-weight` | `category: string-ascii(50)` | Weight for a category (default: 50) |
| `get-feature-count` | none | Total number of features proposed |
| `get-governance-params` | none | Current governance configuration |
| `get-total-supply` | none | Total feedback token supply |
| `is-voting-active` | `feature-id: uint` | Boolean indicating if voting is open |
| `get-feature-priority` | `feature-id: uint` | Priority score for a feature |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks wallet and ensure you have testnet STX tokens.

2. Update the `Clarinet.toml` if needed for deployment settings.

3. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing has been completed on testnet.

2. Generate the mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully, then apply:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

After deployment, the contract owner should:

1. Set up the oracle address:
```clarity
(contract-call? .FeedbackDAO set-oracle-address 'SP_ORACLE_ADDRESS)
```

2. Configure category weights:
```clarity
(contract-call? .FeedbackDAO set-category-weight "Security" u100)
(contract-call? .FeedbackDAO set-category-weight "Performance" u90)
(contract-call? .FeedbackDAO set-category-weight "UI/UX" u70)
(contract-call? .FeedbackDAO set-category-weight "Feature" u50)
```

3. Mint initial tokens to early participants:
```clarity
(contract-call? .FeedbackDAO mint-tokens 'SP_USER_ADDRESS u1000)
```

4. Adjust governance parameters if needed:
```clarity
(contract-call? .FeedbackDAO update-governance-params u50 u2880 u15)
;; min-tokens: 50, voting-period: 2880 blocks (~20 days), quorum: 15%
```

## Security Considerations

### Access Control

- **Contract Owner**: Only the deployer can mint tokens, update governance parameters, set oracle address, configure category weights, and mark features as implemented.
- **Oracle Restriction**: Usage analytics can only be updated by the designated oracle address.
- **Token Requirements**: Users must hold sufficient tokens to propose features or vote.

### Voting Integrity

- **Single Vote per Feature**: Users can only vote once per feature proposal.
- **Token Locking**: Tokens used for voting are locked until the voting period ends, preventing the same tokens from being used multiple times across different votes.
- **Quorum Enforcement**: Features must achieve a minimum percentage of total token supply participation to be valid.

### Input Validation

- All string inputs are validated for non-zero length.
- Ratings are constrained to the range 1-5.
- Category weights are capped at 100.
- Token amounts must be greater than zero for minting.

### Best Practices

1. **Oracle Security**: Use a trusted, decentralized oracle solution for usage analytics to prevent manipulation.
2. **Gradual Token Distribution**: Distribute tokens gradually to prevent concentration of voting power.
3. **Monitor Governance Parameters**: Regularly review and adjust voting period, quorum, and minimum tokens based on community participation.
4. **Audit Trail**: All on-chain actions are transparent and auditable via Stacks blockchain explorers.

### Known Limitations

- Token transfers are not implemented; tokens are minted directly to users.
- Category weights default to 50 if not explicitly set.
- The priority scoring algorithm is fixed and cannot be upgraded without redeployment.

## Project Structure

```
FeedbackDAO/
├── README.md
└── FeedbackDAO_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── FeedbackDAO.clar
    └── .cache/
```

## License

This project is open source. Please review the license file for specific terms and conditions.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.
