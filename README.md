# RealYield

A tokenized inflation hedge protocol using synthetic assets to track real returns and purchasing power preservation across global markets. Built on Stacks blockchain using Clarity smart contracts.

## Overview

RealYield is a decentralized protocol that enables the creation and management of synthetic assets designed to hedge against inflation. By tracking real returns across global markets with purchasing power preservation mechanisms, RealYield provides users with a tool to protect their wealth from the erosive effects of inflation.

The protocol introduces fungible tokens that represent positions in various synthetic asset markets, each tracking different base assets with real-time price feeds and inflation-adjusted valuations.

## Features

- **Multi-Market Support**: Create and manage multiple synthetic asset markets, each tracking different base assets
- **Inflation-Adjusted Valuations**: Automatic purchasing power index adjustments based on real-time inflation data
- **Oracle Integration**: Decentralized price feed system with authorized oracles per market
- **Real Yield Tracking**: Calculate and track real yields accounting for inflation rates
- **Position Management**: Mint and burn synthetic tokens with automatic position tracking
- **Fee System**: Configurable protocol fees with accumulated fee tracking and withdrawal
- **Emergency Controls**: Owner-controlled pause mechanism for emergency situations
- **Comprehensive Analytics**: Read-only functions for position valuation and market data

## Technical Specifications

### Blockchain Details
- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Token Standard**: SIP-010 compatible fungible token
- **Contract Version**: 1.0.0

### Token Economics
- **Token Name**: real-yield-token
- **Decimals**: 6
- **Minimum Mint Amount**: 1,000,000 (1 token)
- **Maximum Supply**: 1,000,000,000,000,000 (1 billion tokens)
- **Default Protocol Fee**: 0.25% (25 basis points)
- **Maximum Fee**: 10% (1000 basis points)

### Data Structures

#### Markets
Each market represents a synthetic asset tracking a specific base asset:
- Market ID (unique identifier)
- Name (up to 64 ASCII characters)
- Base asset identifier (up to 32 ASCII characters)
- Active status
- Total minted/burned statistics
- Creation block height and creator principal

#### Price Feeds
Real-time oracle data for each market:
- Current price (6 decimals)
- Inflation rate (4 decimals, can be negative)
- Real yield (4 decimals, can be negative)
- Last update block height
- Authorized oracle principal

#### User Positions
Track individual user holdings per market:
- Token amount held
- Entry price
- Entry block height
- Accumulated yield

#### Purchasing Power Index
Tracks inflation-adjusted value:
- Index value (base 100,000 = 100.000)
- Last adjustment block height

## Installation

### Prerequisites

1. **Clarinet**: Install the Clarity development toolkit
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.8.0/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

2. **Node.js**: Required for package management (v16 or higher)
```bash
# Using nvm
nvm install 16
nvm use 16
```

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd RealYield
```

2. Navigate to the contract directory:
```bash
cd RealYield_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating a Market

Only the contract owner can create new markets:

```clarity
(contract-call? .RealYield create-market
    "US-TIPS-10Y"           ;; Market name
    "TIPS"                  ;; Base asset
    'SP2ABC...XYZ)          ;; Oracle principal
```

### Minting Synthetic Tokens

Users can mint tokens by specifying the market ID and amount:

```clarity
(contract-call? .RealYield mint-synthetic
    u1                      ;; Market ID
    u10000000)             ;; Amount (10 tokens with 6 decimals)
```

### Burning Synthetic Tokens

Redeem positions by burning tokens:

```clarity
(contract-call? .RealYield burn-synthetic
    u1                      ;; Market ID
    u5000000)              ;; Amount (5 tokens with 6 decimals)
```

### Updating Price Feeds (Oracle Only)

Authorized oracles update market data:

```clarity
(contract-call? .RealYield update-price-feed
    u1                      ;; Market ID
    u1050000               ;; Price (1.05 with 6 decimals)
    250                    ;; Inflation rate (2.5% with 4 decimals)
    450)                   ;; Real yield (4.5% with 4 decimals)
```

### Querying Market Data

Read market information:

```clarity
(contract-call? .RealYield get-market u1)
(contract-call? .RealYield get-price-feed u1)
(contract-call? .RealYield get-user-position tx-sender u1)
(contract-call? .RealYield get-purchasing-power-index u1)
```

### Calculating Position Value

Calculate the current value of a user's position:

```clarity
(contract-call? .RealYield calculate-position-value tx-sender u1)
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions (Owner Only)

**create-market**
```clarity
(define-public (create-market (name (string-ascii 64)) (base-asset (string-ascii 32)) (oracle principal)))
```
Creates a new synthetic asset market with an authorized oracle.

**toggle-market**
```clarity
(define-public (toggle-market (market-id uint)))
```
Activates or deactivates a market.

**set-oracle-authorization**
```clarity
(define-public (set-oracle-authorization (market-id uint) (oracle principal) (authorized bool)))
```
Authorizes or deauthorizes an oracle for a specific market.

**set-fee-rate**
```clarity
(define-public (set-fee-rate (new-rate uint)))
```
Updates the protocol fee rate (max 10%).

**withdraw-fees**
```clarity
(define-public (withdraw-fees (recipient principal)))
```
Withdraws accumulated protocol fees to a recipient address.

**toggle-pause**
```clarity
(define-public (toggle-pause))
```
Emergency pause/unpause mechanism for the entire protocol.

#### User Functions

**mint-synthetic**
```clarity
(define-public (mint-synthetic (market-id uint) (amount uint)))
```
Mints synthetic tokens for a specific market. Requires minimum mint amount. Charges protocol fee.

**burn-synthetic**
```clarity
(define-public (burn-synthetic (market-id uint) (amount uint)))
```
Burns synthetic tokens and updates position. Charges protocol fee.

#### Oracle Functions

**update-price-feed**
```clarity
(define-public (update-price-feed (market-id uint) (price uint) (inflation-rate int) (real-yield int)))
```
Updates price feed data for a market. Only authorized oracles can call this function. Automatically adjusts purchasing power index.

### Read-Only Functions

**get-market**
```clarity
(define-read-only (get-market (market-id uint)))
```
Returns market configuration and statistics.

**get-price-feed**
```clarity
(define-read-only (get-price-feed (market-id uint)))
```
Returns current price feed data for a market.

**get-user-position**
```clarity
(define-read-only (get-user-position (user principal) (market-id uint)))
```
Returns user's position details for a specific market.

**get-purchasing-power-index**
```clarity
(define-read-only (get-purchasing-power-index (market-id uint)))
```
Returns the purchasing power index for a market.

**calculate-position-value**
```clarity
(define-read-only (calculate-position-value (user principal) (market-id uint)))
```
Calculates comprehensive position value including current price, real yield, and accumulated yield.

**get-total-markets**
```clarity
(define-read-only (get-total-markets))
```
Returns the total number of markets created.

**get-fee-rate**
```clarity
(define-read-only (get-fee-rate))
```
Returns the current protocol fee rate.

**get-accumulated-fees**
```clarity
(define-read-only (get-accumulated-fees))
```
Returns the total accumulated fees.

**is-paused**
```clarity
(define-read-only (is-paused))
```
Returns the protocol pause status.

**is-oracle-authorized**
```clarity
(define-read-only (is-oracle-authorized (market-id uint) (oracle principal)))
```
Checks if an oracle is authorized for a specific market.

**get-balance**
```clarity
(define-read-only (get-balance (account principal)))
```
Returns the token balance for an account.

**get-total-supply**
```clarity
(define-read-only (get-total-supply))
```
Returns the total supply of minted tokens.

**get-contract-owner**
```clarity
(define-read-only (get-contract-owner))
```
Returns the contract owner principal.

## Deployment Guide

### Local Deployment (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy .RealYield
```

3. Interact with the contract in the console.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Steps

1. **Verify Contract**: Confirm the contract is deployed and accessible
```bash
clarinet contracts verify
```

2. **Create Initial Markets**: As contract owner, create the first synthetic asset markets

3. **Authorize Oracles**: Set up and authorize oracle principals for each market

4. **Monitor Operations**: Set up monitoring for oracle updates and market activity

5. **Document Addresses**: Record the deployed contract address and share with users

## Security Notes

### Access Control
- **Owner Privileges**: The contract owner (deployer) has exclusive access to administrative functions including market creation, oracle authorization, fee management, and emergency pause
- **Oracle Authorization**: Only explicitly authorized oracles can update price feeds for specific markets
- **User Permissions**: All users can mint and burn tokens in active markets when the protocol is not paused

### Safety Mechanisms
- **Emergency Pause**: Owner can pause all minting and burning operations in case of emergencies
- **Market Toggle**: Individual markets can be deactivated without affecting other markets
- **Minimum Amounts**: Enforced minimum mint amount prevents dust positions
- **Fee Caps**: Maximum fee rate limited to 10% to prevent excessive fees

### Oracle Security
- **Stale Data Risk**: The contract does not enforce maximum age for price feed updates. Consider implementing off-chain monitoring for stale oracle data
- **Single Oracle Risk**: Each market relies on its authorized oracle(s). Consider implementing multi-oracle consensus in production
- **Oracle Authorization**: Carefully vet and authorize only trusted oracle sources

### Known Limitations
- **No Oracle Staleness Check**: The contract accepts price updates regardless of time elapsed since last update
- **No Price Bounds**: Price updates are not bounded, potentially allowing extreme values
- **Centralization**: Owner has significant control over protocol parameters and market operations
- **No Slippage Protection**: Minting and burning occur at current price without slippage limits
- **Fee on Burn**: Burning tokens incurs a protocol fee, reducing redemption value

### Best Practices
1. **Audit**: Conduct a thorough security audit before mainnet deployment
2. **Multi-Sig**: Consider using a multi-signature wallet for the contract owner
3. **Timelock**: Implement a timelock mechanism for sensitive parameter changes
4. **Oracle Redundancy**: Deploy multiple independent oracles per market
5. **Monitoring**: Implement comprehensive monitoring for price updates, market activity, and anomalies
6. **Gradual Rollout**: Start with limited markets and gradually expand
7. **Insurance**: Consider protocol insurance mechanisms for edge cases
8. **Documentation**: Maintain clear documentation of all oracle sources and update frequencies

### Recommended Audits
- Access control verification
- Integer overflow/underflow analysis
- Price manipulation scenarios
- Oracle failure modes
- Emergency procedure testing
- Gas optimization review

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Function can only be called by contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-insufficient-balance | Insufficient token balance |
| u103 | err-invalid-amount | Invalid amount provided |
| u104 | err-already-exists | Resource already exists |
| u105 | err-unauthorized | Caller not authorized for this operation |
| u106 | err-market-inactive | Market is not active |
| u107 | err-oracle-stale | Oracle data is stale (reserved for future use) |
| u108 | err-below-minimum | Amount below required minimum |

## License

Please refer to the LICENSE file in the repository for licensing information.

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## Support

For questions, issues, or support:
- Open an issue in the GitHub repository
- Review existing documentation
- Contact the development team

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language. Thanks to the Stacks community for their tools and support.
