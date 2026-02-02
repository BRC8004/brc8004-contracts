// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.24;

import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

/**
 * @title IIdentityRegistry
 * @notice Interface for Identity Registry
 */
interface IIdentityRegistry {
    function ownerOf(uint256 tokenId) external view returns (address);
    function isApprovedForAll(address owner, address operator) external view returns (bool);
    function getApproved(uint256 tokenId) external view returns (address);
}

/**
 * @title ReputationRegistryUpgradeable
 * @notice BRC8004 Reputation Registry - Feedback storage on BNB Chain
 * @dev Implements ERC-8004 specification for reputation signals
 *      Based on https://github.com/erc-8004/erc-8004-contracts
 */
contract ReputationRegistryUpgradeable is Initializable, OwnableUpgradeable, UUPSUpgradeable {
    // ============ Structs ============

    /// @notice Feedback data structure
    struct Feedback {
        int128 value;
        uint8 valueDecimals;
        string tag1;
        string tag2;
        string endpoint;
        string feedbackURI;
        bytes32 feedbackHash;
        uint256 timestamp;
        bool revoked;
    }

    /// @notice Response data structure
    struct Response {
        string responseURI;
        bytes32 responseHash;
        uint256 timestamp;
    }

    // ============ State Variables ============

    /// @notice Identity Registry contract
    IIdentityRegistry public identityRegistry;

    /// @notice Mapping: agentId => clientAddress => feedbacks
    mapping(uint256 => mapping(address => Feedback[])) private _feedbacks;

    /// @notice Mapping: agentId => clientAddress => feedbackIndex => responses
    mapping(uint256 => mapping(address => mapping(uint256 => Response[]))) private _responses;

    /// @notice Mapping: agentId => list of client addresses that gave feedback
    mapping(uint256 => address[]) private _feedbackClients;

    /// @notice Mapping: agentId => clientAddress => has given feedback
    mapping(uint256 => mapping(address => bool)) private _hasFeedback;

    // ============ Events ============

    /// @notice Emitted when feedback is given
    event FeedbackGiven(
        uint256 indexed agentId,
        address indexed clientAddress,
        uint256 feedbackIndex,
        int128 value,
        string tag1
    );

    /// @notice Emitted when feedback is revoked
    event FeedbackRevoked(uint256 indexed agentId, address indexed clientAddress, uint256 feedbackIndex);

    /// @notice Emitted when response is appended
    event ResponseAppended(
        uint256 indexed agentId,
        address indexed clientAddress,
        uint256 feedbackIndex,
        uint256 responseIndex
    );

    // ============ Errors ============

    error InvalidIdentityRegistry();
    error AgentDoesNotExist();
    error SelfFeedbackNotAllowed();
    error FeedbackDoesNotExist();
    error FeedbackAlreadyRevoked();
    error NotFeedbackOwner();
    error InvalidFeedbackIndex();

    // ============ Initializer ============

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the contract
     * @param identityRegistry_ Address of Identity Registry
     */
    function initialize(address identityRegistry_) public initializer {
        if (identityRegistry_ == address(0)) revert InvalidIdentityRegistry();

        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();

        identityRegistry = IIdentityRegistry(identityRegistry_);
    }

    // ============ External Functions ============

    /**
     * @notice Give feedback to an agent
     * @param agentId Agent ID
     * @param value Feedback value (signed fixed-point)
     * @param valueDecimals Decimal precision
     * @param tag1 Primary tag
     * @param tag2 Secondary tag
     * @param endpoint Endpoint being rated
     * @param feedbackURI URI to off-chain feedback file
     * @param feedbackHash Hash of off-chain content
     */
    function giveFeedback(
        uint256 agentId,
        int128 value,
        uint8 valueDecimals,
        string calldata tag1,
        string calldata tag2,
        string calldata endpoint,
        string calldata feedbackURI,
        bytes32 feedbackHash
    ) external {
        // Check agent exists
        address agentOwner;
        try identityRegistry.ownerOf(agentId) returns (address owner) {
            agentOwner = owner;
        } catch {
            revert AgentDoesNotExist();
        }

        // Prevent self-feedback
        if (_isOwnerOrOperator(msg.sender, agentId, agentOwner)) {
            revert SelfFeedbackNotAllowed();
        }

        // Create feedback
        Feedback memory feedback = Feedback({
            value: value,
            valueDecimals: valueDecimals,
            tag1: tag1,
            tag2: tag2,
            endpoint: endpoint,
            feedbackURI: feedbackURI,
            feedbackHash: feedbackHash,
            timestamp: block.timestamp,
            revoked: false
        });

        // Store feedback
        _feedbacks[agentId][msg.sender].push(feedback);
        uint256 feedbackIndex = _feedbacks[agentId][msg.sender].length - 1;

        // Track client if first feedback
        if (!_hasFeedback[agentId][msg.sender]) {
            _feedbackClients[agentId].push(msg.sender);
            _hasFeedback[agentId][msg.sender] = true;
        }

        emit FeedbackGiven(agentId, msg.sender, feedbackIndex, value, tag1);
    }

    /**
     * @notice Revoke feedback
     * @param agentId Agent ID
     * @param feedbackIndex Index of feedback to revoke
     */
    function revokeFeedback(uint256 agentId, uint256 feedbackIndex) external {
        if (feedbackIndex >= _feedbacks[agentId][msg.sender].length) {
            revert FeedbackDoesNotExist();
        }

        Feedback storage feedback = _feedbacks[agentId][msg.sender][feedbackIndex];
        if (feedback.revoked) revert FeedbackAlreadyRevoked();

        feedback.revoked = true;

        emit FeedbackRevoked(agentId, msg.sender, feedbackIndex);
    }

    /**
     * @notice Append response to feedback
     * @param agentId Agent ID
     * @param clientAddress Client who gave feedback
     * @param feedbackIndex Feedback index
     * @param responseURI URI to response
     * @param responseHash Hash of response content
     */
    function appendResponse(
        uint256 agentId,
        address clientAddress,
        uint256 feedbackIndex,
        string calldata responseURI,
        bytes32 responseHash
    ) external {
        if (feedbackIndex >= _feedbacks[agentId][clientAddress].length) {
            revert FeedbackDoesNotExist();
        }

        Response memory response = Response({
            responseURI: responseURI,
            responseHash: responseHash,
            timestamp: block.timestamp
        });

        _responses[agentId][clientAddress][feedbackIndex].push(response);
        uint256 responseIndex = _responses[agentId][clientAddress][feedbackIndex].length - 1;

        emit ResponseAppended(agentId, clientAddress, feedbackIndex, responseIndex);
    }

    // ============ View Functions ============

    /**
     * @notice Read single feedback
     * @param agentId Agent ID
     * @param clientAddress Client address
     * @param feedbackIndex Feedback index
     */
    function readFeedback(
        uint256 agentId,
        address clientAddress,
        uint256 feedbackIndex
    )
        external
        view
        returns (
            int128 value,
            uint8 valueDecimals,
            string memory tag1,
            string memory tag2,
            string memory endpoint,
            string memory feedbackURI,
            bytes32 feedbackHash,
            uint256 timestamp,
            bool revoked
        )
    {
        if (feedbackIndex >= _feedbacks[agentId][clientAddress].length) {
            revert InvalidFeedbackIndex();
        }

        Feedback storage f = _feedbacks[agentId][clientAddress][feedbackIndex];
        return (f.value, f.valueDecimals, f.tag1, f.tag2, f.endpoint, f.feedbackURI, f.feedbackHash, f.timestamp, f.revoked);
    }

    /**
     * @notice Get feedback count for a client
     * @param agentId Agent ID
     * @param clientAddress Client address
     * @return Count
     */
    function getFeedbackCount(uint256 agentId, address clientAddress) external view returns (uint256) {
        return _feedbacks[agentId][clientAddress].length;
    }

    /**
     * @notice Get all client addresses that gave feedback to an agent
     * @param agentId Agent ID
     * @return Array of client addresses
     */
    function getFeedbackClients(uint256 agentId) external view returns (address[] memory) {
        return _feedbackClients[agentId];
    }

    /**
     * @notice Get summary of feedbacks
     * @param agentId Agent ID
     * @param clientAddresses Array of client addresses to include
     * @param tag1 Filter by tag1 (empty = all)
     * @param tag2 Filter by tag2 (empty = all)
     * @return count Number of matching feedbacks
     * @return summaryValue Sum of values
     * @return summaryValueDecimals Decimals (uses first feedback's decimals)
     */
    function getSummary(
        uint256 agentId,
        address[] calldata clientAddresses,
        string calldata tag1,
        string calldata tag2
    ) external view returns (uint256 count, int256 summaryValue, uint8 summaryValueDecimals) {
        bool filterTag1 = bytes(tag1).length > 0;
        bool filterTag2 = bytes(tag2).length > 0;
        bytes32 tag1Hash = keccak256(bytes(tag1));
        bytes32 tag2Hash = keccak256(bytes(tag2));

        for (uint256 i = 0; i < clientAddresses.length; i++) {
            address client = clientAddresses[i];
            Feedback[] storage feedbacks = _feedbacks[agentId][client];

            for (uint256 j = 0; j < feedbacks.length; j++) {
                Feedback storage f = feedbacks[j];

                // Skip revoked
                if (f.revoked) continue;

                // Filter by tags
                if (filterTag1 && keccak256(bytes(f.tag1)) != tag1Hash) continue;
                if (filterTag2 && keccak256(bytes(f.tag2)) != tag2Hash) continue;

                // Use first feedback's decimals
                if (count == 0) {
                    summaryValueDecimals = f.valueDecimals;
                }

                summaryValue += f.value;
                count++;
            }
        }
    }

    /**
     * @notice Get responses for a feedback
     * @param agentId Agent ID
     * @param clientAddress Client address
     * @param feedbackIndex Feedback index
     * @return Array of responses
     */
    function getResponses(
        uint256 agentId,
        address clientAddress,
        uint256 feedbackIndex
    ) external view returns (Response[] memory) {
        return _responses[agentId][clientAddress][feedbackIndex];
    }

    // ============ Internal Functions ============

    /**
     * @notice Check if address is owner or operator of agent
     */
    function _isOwnerOrOperator(address addr, uint256 agentId, address agentOwner) internal view returns (bool) {
        if (addr == agentOwner) return true;
        if (identityRegistry.isApprovedForAll(agentOwner, addr)) return true;
        if (identityRegistry.getApproved(agentId) == addr) return true;
        return false;
    }

    /**
     * @notice Authorize upgrade (only owner)
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
