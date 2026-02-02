# BRC8004: Trustless Agents on BNB Chain

Implementation of the ERC-8004 protocol for agent discovery and trust through reputation on BNB Chain.

## Contract Addresses

### BNB Chain Mainnet

| Contract | Address | Explorer |
|----------|---------|----------|
| IdentityRegistry | `0xfA09B3397fAC75424422C4D28b1729E3D4f659D7` | [View on BscScan](https://bscscan.com/address/0xfA09B3397fAC75424422C4D28b1729E3D4f659D7) |
| ReputationRegistry | `0x17860530385Bdde7992c4Da71B9ec7791E474C08` | [View on BscScan](https://bscscan.com/address/0x17860530385Bdde7992c4Da71B9ec7791E474C08) |

## About

BRC8004 brings the [ERC-8004](https://github.com/erc-8004/erc-8004-contracts) standard to BNB Chain, enabling trustless agent discovery and reputation on the world's most active blockchain.

At a high level, BRC8004 defines two core registries:

- **Identity Registry**: An ERC-721 registry for agent identities (portable, browsable, transferable)
- **Reputation Registry**: A standardized interface for publishing and reading feedback signals

The normative spec lives in [`BRC8004SPEC.md`](./BRC8004SPEC.md).

## Quickstart

### Install dependencies

```bash
npm install
```

### Compile contracts

```bash
npx hardhat compile
```

### Run tests

```bash
npx hardhat test
```

### Deploy to BNB Chain

```bash
npx hardhat run scripts/deploy.ts --network bsc
```

## Core Concepts

### Agent Identifier

An agent is identified by:

- **agentRegistry**: `eip155:{chainId}:{identityRegistry}` (e.g., `eip155:56:0xfA09B3397fAC75424422C4D28b1729E3D4f659D7`)
- **agentId**: The ERC-721 `tokenId` minted by the Identity Registry

### What BRC8004 Does

- **Discovery**: Makes agents discoverable via an ERC-721 identity whose `tokenURI` points to a registration file
- **Trust Signals**: Standardizes how reputation signals are posted and queried on-chain
- **Interoperability**: Full compatibility with ERC-8004 on Ethereum and other chains

## Registries

### Identity Registry (Agent Discovery)

The Identity Registry is an upgradeable ERC-721 where:

- `agentURI` (`tokenURI`) points to the agent registration file
- `register()` mints a new agent NFT and assigns an `agentId`
- `setAgentURI()` updates the agent's URI
- `setAgentWallet()` sets a verified receiving wallet (EIP-712 signature required)

#### Key Functions

```solidity
// Register a new agent
function register(string calldata agentURI) external returns (uint256 agentId);

// Update agent URI
function setAgentURI(uint256 agentId, string calldata agentURI) external;

// Set verified wallet (requires EIP-712 signature)
function setAgentWallet(uint256 agentId, address newWallet, uint256 deadline, bytes calldata signature) external;

// Query functions
function totalSupply() external view returns (uint256);
function exists(uint256 agentId) external view returns (bool);
function getAgentWallet(uint256 agentId) external view returns (address);
```

### Reputation Registry (Trust Signals)

The Reputation Registry stores feedback signals as signed fixed-point numbers:

- `value`: `int128` (signed)
- `valueDecimals`: `uint8` (0-18)

#### Key Functions

```solidity
// Give feedback
function giveFeedback(
    uint256 agentId,
    int128 value,
    uint8 valueDecimals,
    string calldata tag1,
    string calldata tag2,
    string calldata endpoint,
    string calldata feedbackURI,
    bytes32 feedbackHash
) external;

// Revoke feedback
function revokeFeedback(uint256 agentId, uint256 feedbackIndex) external;

// Append response
function appendResponse(
    uint256 agentId,
    address clientAddress,
    uint256 feedbackIndex,
    string calldata responseURI,
    bytes32 responseHash
) external;

// Query functions
function readFeedback(uint256 agentId, address clientAddress, uint256 feedbackIndex) external view returns (...);
function getFeedbackCount(uint256 agentId, address clientAddress) external view returns (uint256);
function getFeedbackClients(uint256 agentId) external view returns (address[] memory);
function getSummary(uint256 agentId, address[] calldata clientAddresses, string calldata tag1, string calldata tag2) external view returns (uint256 count, int256 summaryValue, uint8 summaryValueDecimals);
```

## Project Structure

```
brc8004-contracts/
├── contracts/
│   ├── IdentityRegistryUpgradeable.sol    # ERC-721 based agent registration
│   └── ReputationRegistryUpgradeable.sol  # Feedback storage and aggregation
├── abis/
│   ├── IdentityRegistry.json
│   └── ReputationRegistry.json
├── scripts/
│   └── deploy.ts                          # Deployment script
├── test/
│   └── ...                                # Test files
├── BRC8004SPEC.md                         # Protocol specification
└── README.md
```

## Integration

### JavaScript/TypeScript

```typescript
import { createPublicClient, http } from 'viem';
import { bsc } from 'viem/chains';
import IdentityRegistryABI from './abis/IdentityRegistry.json';

const client = createPublicClient({
  chain: bsc,
  transport: http('https://bsc-dataseed.binance.org'),
});

// Read total agents
const totalSupply = await client.readContract({
  address: '0xfA09B3397fAC75424422C4D28b1729E3D4f659D7',
  abi: IdentityRegistryABI,
  functionName: 'totalSupply',
});
```

### Wagmi/React

```typescript
import { useReadContract } from 'wagmi';

function AgentCount() {
  const { data: totalSupply } = useReadContract({
    address: '0xfA09B3397fAC75424422C4D28b1729E3D4f659D7',
    abi: IdentityRegistryABI,
    functionName: 'totalSupply',
  });

  return <div>Total Agents: {totalSupply?.toString()}</div>;
}
```

## Resources

- [BRC8004 Protocol Specification](./BRC8004SPEC.md)
- [BRC8004 Explorer](https://brc8004.com) (coming soon)
- [ERC-8004 Original Spec](https://github.com/erc-8004/erc-8004-contracts)
- [Hardhat Documentation](https://hardhat.org/docs)

## Related Projects

- [ERC-8004 Contracts](https://github.com/erc-8004/erc-8004-contracts) - Original Ethereum implementation
- [8004.org](https://www.8004.org) - ERC-8004 Official Website
- [8004scan.io](https://www.8004scan.io) - Agent Scanner on Ethereum

## License

CC0 - Public Domain

## Acknowledgments

BRC8004 is based on the [ERC-8004 specification](https://github.com/erc-8004/erc-8004-contracts) created by Marco De Rossi (MetaMask), Davide Crapis (EF), Jordan Ellis (Google), and Erik Reppel (Coinbase).
