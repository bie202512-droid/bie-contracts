# BIE Contracts

Smart contracts for the BIE Network ecosystem.

## Overview

This repository contains the core smart contracts deployed on the BIE Network:

| Contract | Description |
|----------|-------------|
| **BIEToken** | Native BIE token (ERC-20) |
| **BIESavings** | Savings/yield protocol |
| **StakingContract** | BIE staking mechanism |
| **AuctionContract** | On-chain auction system |

## Contracts

### BIEToken.sol

The native BIE token implementing ERC-20 standard with additional features:
- Standard ERC-20 functionality
- Minting capability (owner only)
- Burning mechanism

### BIESavings.sol

Savings protocol allowing users to deposit BIE and earn yield:
- Deposit and withdraw BIE
- Yield distribution
- Configurable APY

### StakingContract.sol

Staking mechanism for BIE token holders:
- Stake BIE to earn rewards
- Configurable lock periods
- Reward distribution

### AuctionContract.sol

On-chain auction system:
- Create auctions
- Place bids
- Automatic settlement

## Development

### Prerequisites

- Node.js 18+
- Hardhat

### Installation

```bash
npm install
```

### Compile

```bash
npx hardhat compile
```

### Test

```bash
npx hardhat test
```

### Deploy

```bash
# Deploy to local network
npx hardhat run scripts/deploy.js --network localhost

# Deploy to BIE mainnet
npx hardhat run scripts/deploy.js --network bie
```

## Configuration

Create a `.env` file based on `ENV_TEMPLATE.txt`:

```bash
cp ENV_TEMPLATE.txt .env
```

Configure your environment:

```env
PRIVATE_KEY=your_private_key
BIE_RPC_URL=https://rpc.bie.ai
```

## Network Configuration

### BIE Mainnet

| Property | Value |
|----------|-------|
| Chain ID | 1342 |
| RPC URL | https://rpc.bie.ai |
| Explorer | https://app.bie.ai/explorer |

### BIE Testnet

| Property | Value |
|----------|-------|
| Chain ID | 13420 |
| RPC URL | https://testnet-rpc.bie.ai |
| Explorer | https://testnet.bie.ai/explorer |

## Deployed Addresses

### Mainnet

| Contract | Address |
|----------|---------|
| BIEToken | `0x...` |
| BIESavings | `0x...` |
| StakingContract | `0x...` |
| AuctionContract | `0x...` |

## Security

These contracts have been:
- Internally reviewed
- Tested extensively

For security concerns, please contact: security@bie.ai

## Contributing

Contributions are welcome! Please read our contributing guidelines first.

## License

MIT

## Links

- Website: https://bie.ai
- Documentation: https://docs.bie.ai
- Discord: https://discord.gg/bie
- Twitter: [@BIE_Chain](https://twitter.com/BIE_Chain)

