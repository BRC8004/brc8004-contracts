// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.24;

import "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721URIStorageUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/cryptography/EIP712Upgradeable.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/**
 * @title IdentityRegistryUpgradeable
 * @notice BRC8004 Identity Registry - ERC-721 based agent registration on BNB Chain
 * @dev Implements ERC-8004 specification for agent discovery
 *      Based on https://github.com/erc-8004/erc-8004-contracts
 */
contract IdentityRegistryUpgradeable is
    Initializable,
    ERC721URIStorageUpgradeable,
    OwnableUpgradeable,
    UUPSUpgradeable,
    EIP712Upgradeable
{
    using ECDSA for bytes32;

    // ============ Constants ============

    /// @notice Reserved metadata key for agent wallet
    string public constant AGENT_WALLET_KEY = "agentWallet";

    /// @notice EIP-712 typehash for setAgentWallet
    bytes32 public constant SET_AGENT_WALLET_TYPEHASH =
        keccak256("SetAgentWallet(uint256 agentId,address newWallet,uint256 nonce,uint256 deadline)");

    // ============ State Variables ============

    /// @notice Counter for generating unique agent IDs
    uint256 private _nextAgentId;

    /// @notice Mapping from agentId => metadataKey => metadataValue
    mapping(uint256 => mapping(string => bytes)) private _metadata;

    /// @notice Mapping from agentId => agent wallet address
    mapping(uint256 => address) private _agentWallets;

    /// @notice Nonces for EIP-712 signatures
    mapping(address => uint256) public nonces;

    // ============ Events ============

    /// @notice Emitted when an agent is registered
    event AgentRegistered(uint256 indexed agentId, address indexed owner, string agentURI);

    /// @notice Emitted when agent URI is updated
    event AgentURIUpdated(uint256 indexed agentId, string newURI);

    /// @notice Emitted when metadata is set
    event MetadataSet(uint256 indexed agentId, string key, bytes value);

    /// @notice Emitted when agent wallet is set
    event AgentWalletSet(uint256 indexed agentId, address indexed wallet);

    /// @notice Emitted when agent wallet is unset
    event AgentWalletUnset(uint256 indexed agentId);

    // ============ Errors ============

    error NotAgentOwnerOrApproved();
    error InvalidAgentURI();
    error InvalidWalletAddress();
    error InvalidSignature();
    error SignatureExpired();
    error AgentDoesNotExist();

    // ============ Initializer ============

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the contract
     * @param name_ Token name
     * @param symbol_ Token symbol
     */
    function initialize(string memory name_, string memory symbol_) public initializer {
        __ERC721_init(name_, symbol_);
        __ERC721URIStorage_init();
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();
        __EIP712_init(name_, "1");
        _nextAgentId = 1;
    }

    // ============ External Functions ============

    /**
     * @notice Register a new agent
     * @param agentURI URI pointing to agent registration file
     * @return agentId The ID of the newly registered agent
     */
    function register(string calldata agentURI) external returns (uint256 agentId) {
        if (bytes(agentURI).length == 0) revert InvalidAgentURI();

        agentId = _nextAgentId++;
        _safeMint(msg.sender, agentId);
        _setTokenURI(agentId, agentURI);

        // Set initial agent wallet to owner
        _agentWallets[agentId] = msg.sender;

        emit AgentRegistered(agentId, msg.sender, agentURI);
        emit AgentWalletSet(agentId, msg.sender);
    }

    /**
     * @notice Update agent URI
     * @param agentId Agent ID
     * @param agentURI New URI
     */
    function setAgentURI(uint256 agentId, string calldata agentURI) external {
        if (!_isApprovedOrOwner(msg.sender, agentId)) revert NotAgentOwnerOrApproved();
        if (bytes(agentURI).length == 0) revert InvalidAgentURI();

        _setTokenURI(agentId, agentURI);
        emit AgentURIUpdated(agentId, agentURI);
    }

    /**
     * @notice Set metadata for an agent
     * @param agentId Agent ID
     * @param key Metadata key
     * @param value Metadata value
     */
    function setMetadata(uint256 agentId, string calldata key, bytes calldata value) external {
        if (!_isApprovedOrOwner(msg.sender, agentId)) revert NotAgentOwnerOrApproved();

        // agentWallet is managed separately
        if (keccak256(bytes(key)) == keccak256(bytes(AGENT_WALLET_KEY))) {
            revert InvalidAgentURI(); // Use setAgentWallet instead
        }

        _metadata[agentId][key] = value;
        emit MetadataSet(agentId, key, value);
    }

    /**
     * @notice Get metadata for an agent
     * @param agentId Agent ID
     * @param key Metadata key
     * @return Metadata value
     */
    function getMetadata(uint256 agentId, string calldata key) external view returns (bytes memory) {
        return _metadata[agentId][key];
    }

    /**
     * @notice Set agent wallet with EIP-712 signature proof
     * @param agentId Agent ID
     * @param newWallet New wallet address
     * @param deadline Signature deadline
     * @param signature EIP-712 signature from newWallet
     */
    function setAgentWallet(
        uint256 agentId,
        address newWallet,
        uint256 deadline,
        bytes calldata signature
    ) external {
        if (!_isApprovedOrOwner(msg.sender, agentId)) revert NotAgentOwnerOrApproved();
        if (newWallet == address(0)) revert InvalidWalletAddress();
        if (block.timestamp > deadline) revert SignatureExpired();

        // Verify signature from new wallet
        bytes32 structHash = keccak256(
            abi.encode(SET_AGENT_WALLET_TYPEHASH, agentId, newWallet, nonces[newWallet]++, deadline)
        );
        bytes32 hash = _hashTypedDataV4(structHash);
        address signer = hash.recover(signature);

        if (signer != newWallet) revert InvalidSignature();

        _agentWallets[agentId] = newWallet;
        emit AgentWalletSet(agentId, newWallet);
    }

    /**
     * @notice Unset agent wallet
     * @param agentId Agent ID
     */
    function unsetAgentWallet(uint256 agentId) external {
        if (!_isApprovedOrOwner(msg.sender, agentId)) revert NotAgentOwnerOrApproved();

        delete _agentWallets[agentId];
        emit AgentWalletUnset(agentId);
    }

    /**
     * @notice Get agent wallet
     * @param agentId Agent ID
     * @return Agent wallet address
     */
    function getAgentWallet(uint256 agentId) external view returns (address) {
        return _agentWallets[agentId];
    }

    /**
     * @notice Get total number of registered agents
     * @return Total supply
     */
    function totalSupply() external view returns (uint256) {
        return _nextAgentId - 1;
    }

    /**
     * @notice Check if agent exists
     * @param agentId Agent ID
     * @return True if agent exists
     */
    function exists(uint256 agentId) external view returns (bool) {
        return _ownerOf(agentId) != address(0);
    }

    // ============ Internal Functions ============

    /**
     * @notice Check if address is owner or approved for agent
     */
    function _isApprovedOrOwner(address spender, uint256 agentId) internal view returns (bool) {
        address owner = _ownerOf(agentId);
        if (owner == address(0)) revert AgentDoesNotExist();
        return (spender == owner || isApprovedForAll(owner, spender) || getApproved(agentId) == spender);
    }

    /**
     * @notice Clear agent wallet on transfer
     */
    function _update(address to, uint256 tokenId, address auth) internal override returns (address) {
        address from = super._update(to, tokenId, auth);

        // Clear agent wallet on transfer (new owner must re-verify)
        if (from != address(0) && to != address(0) && from != to) {
            delete _agentWallets[tokenId];
            emit AgentWalletUnset(tokenId);
        }

        return from;
    }

    /**
     * @notice Authorize upgrade (only owner)
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    // ============ View Functions ============

    /**
     * @notice Get EIP-712 domain separator
     */
    function DOMAIN_SEPARATOR() external view returns (bytes32) {
        return _domainSeparatorV4();
    }
}
