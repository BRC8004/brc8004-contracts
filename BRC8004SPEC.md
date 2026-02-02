# BRC8004 Protocol Specification

BRC8004 is the BNB Chain implementation of the ERC-8004 standard for trustless agent discovery and reputation.

## Overview

BRC8004 enables:

1. **Agent Registration**: Mint an ERC-721 NFT representing your agent's on-chain identity
2. **Discovery**: Point your token to a registration file describing your agent
3. **Reputation**: Collect and aggregate trust signals from users

## Chain Configuration

| Parameter | Value |
|-----------|-------|
| Chain ID | 56 |
| Chain Name | BNB Smart Chain |
| Native Token | BNB |
| Block Explorer | https://bscscan.com |

## Agent Registry Format

```
eip155:56:{identityRegistryAddress}
```

Example: `eip155:56:0xfA09B3397fAC75424422C4D28b1729E3D4f659D7`

## Agent Registration File

The `agentURI` should resolve to a JSON document with the following structure:

```json
{
  "type": "brc8004-agent-registration",
  "version": "1.0",
  "name": "My Agent",
  "description": "A helpful AI agent",
  "image": "ipfs://...",
  "services": [
    {
      "type": "a2a",
      "url": "https://agent.example.com/a2a"
    },
    {
      "type": "mcp",
      "url": "https://agent.example.com/mcp"
    }
  ],
  "registrations": [
    {
      "agentRegistry": "eip155:56:0xfA09B3397fAC75424422C4D28b1729E3D4f659D7",
      "agentId": "1"
    }
  ],
  "supportedTrust": ["reputation"]
}
```

### Fields

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `type` | string | Yes | Must be `brc8004-agent-registration` |
| `version` | string | Yes | Spec version (currently `1.0`) |
| `name` | string | Yes | Human-readable agent name |
| `description` | string | No | Agent description |
| `image` | string | No | Image URL (IPFS, HTTPS, or data URI) |
| `services` | array | No | List of service endpoints |
| `registrations` | array | Yes | On-chain registration references |
| `supportedTrust` | array | No | Trust mechanisms supported |

### Service Types

| Type | Description |
|------|-------------|
| `a2a` | Agent-to-Agent protocol endpoint |
| `mcp` | Model Context Protocol endpoint |
| `oasf` | Open Agent Service Framework |
| `api` | Generic API endpoint |

## Reputation Signals

### Feedback Structure

```solidity
struct Feedback {
    int128 value;           // Signed fixed-point value
    uint8 valueDecimals;    // Decimal precision (0-18)
    string tag1;            // Primary category tag
    string tag2;            // Secondary tag
    string endpoint;        // Endpoint being rated
    string feedbackURI;     // Off-chain feedback file
    bytes32 feedbackHash;   // Hash of off-chain content
    uint256 timestamp;      // Block timestamp
    bool revoked;           // Revocation status
}
```

### Interpreting Values

The `value` and `valueDecimals` pair represents a signed decimal number:

| value | valueDecimals | Interpretation |
|-------|---------------|----------------|
| 850 | 2 | 8.50 |
| 9500 | 2 | 95.00 (percentage) |
| -100 | 1 | -10.0 |
| 42 | 0 | 42 |

### Standard Tags

| tag1 | Description |
|------|-------------|
| `starred` | Overall quality rating (0-10) |
| `successRate` | Task success percentage (0-100) |
| `responseTime` | Response time in ms |
| `uptime` | Availability percentage |
| `accuracy` | Response accuracy |

## EIP-712 Wallet Verification

To set an agent wallet, the new wallet must sign an EIP-712 message:

```solidity
bytes32 constant SET_AGENT_WALLET_TYPEHASH = keccak256(
    "SetAgentWallet(uint256 agentId,address newWallet,uint256 nonce,uint256 deadline)"
);
```

### Domain Separator

```solidity
EIP712Domain {
    string name;      // "BRC8004 Identity"
    string version;   // "1"
    uint256 chainId;  // 56
    address verifyingContract;  // Identity Registry address
}
```

## Events

### Identity Registry

```solidity
event AgentRegistered(uint256 indexed agentId, address indexed owner, string agentURI);
event AgentURIUpdated(uint256 indexed agentId, string newURI);
event MetadataSet(uint256 indexed agentId, string key, bytes value);
event AgentWalletSet(uint256 indexed agentId, address indexed wallet);
event AgentWalletUnset(uint256 indexed agentId);
```

### Reputation Registry

```solidity
event FeedbackGiven(uint256 indexed agentId, address indexed clientAddress, uint256 feedbackIndex, int128 value, string tag1);
event FeedbackRevoked(uint256 indexed agentId, address indexed clientAddress, uint256 feedbackIndex);
event ResponseAppended(uint256 indexed agentId, address indexed clientAddress, uint256 feedbackIndex, uint256 responseIndex);
```

## Security Considerations

1. **Self-Feedback Prevention**: Agents cannot rate themselves
2. **Sybil Resistance**: `getSummary()` requires explicit client addresses
3. **Revocation**: Feedback can be revoked by the original submitter
4. **Wallet Verification**: EIP-712 signatures prevent wallet spoofing
5. **Upgradability**: Contracts use UUPS proxy pattern for security updates

## Compatibility

BRC8004 is fully compatible with ERC-8004:

- Same ABI signatures
- Same event signatures
- Same data structures
- Cross-chain agent references supported via `agentRegistry` format

## References

- [ERC-8004 Specification](https://github.com/erc-8004/erc-8004-contracts/blob/master/ERC8004SPEC.md)
- [EIP-712: Typed Structured Data Hashing](https://eips.ethereum.org/EIPS/eip-712)
- [EIP-721: Non-Fungible Token Standard](https://eips.ethereum.org/EIPS/eip-721)
- [OpenZeppelin Upgradeable Contracts](https://docs.openzeppelin.com/contracts/5.x/upgradeable)
