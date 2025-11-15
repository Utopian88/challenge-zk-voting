// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// INI YANG SAYA PERBAIKI:
import "@zk-kit/lean-imt.sol/LeanIMT.sol";

import {IVerifier} from "./Verifier.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "hardhat/console.sol";

contract Voting is Ownable {
    using LeanIMT for LeanIMTData;

    // --- State Variables ---
    IVerifier public immutable i_verifier;
    string public s_question;
    mapping(address => bool) private s_voters; // Allowlist
    mapping(address => bool) private s_hasRegistered;
    mapping(uint256 => bool) private s_commitments;
    mapping(bytes32 => bool) private s_nullifierHashes;
    LeanIMTData private s_tree;
    uint256 public s_yesVotes;
    uint256 public s_noVotes;

    // --- Events ---
    event NewLeaf(uint256 indexed index, uint256 leaf);
    event VoteCast(bytes32 nullifierHash, address indexed voter, bool vote, uint256 timestamp, uint256 yesVotes, uint256 noVotes);

    // --- Errors ---
    error Voting__NotAllowedToVote();
    error Voting__CommitmentAlreadyAdded(uint256 commitment);
    error Voting__EmptyTree();
    error Voting__InvalidRoot();
    error Voting__InvalidProof();
    error Voting__NullifierHashAlreadyUsed(bytes32 nullifierHash);

    constructor(address _owner, address _verifier, string memory _question) Ownable(_owner) {
        s_question = _question;
        i_verifier = IVerifier(_verifier);
        s_voters[_owner] = true; // Menambahkan owner ke allowlist untuk tes
    }

    // --- External Functions ---

    function addToAllowlist(address _voter) external onlyOwner {
        s_voters[_voter] = true;
    }

    function register(uint256 _commitment) public {
        /// Checkpoint 2 ///
        if (!s_voters[msg.sender] || s_hasRegistered[msg.sender]) {
            revert Voting__NotAllowedToVote();
        }
        if (s_commitments[_commitment]) {
            revert Voting__CommitmentAlreadyAdded(_commitment);
        }
        s_commitments[_commitment] = true;
        s_hasRegistered[msg.sender] = true;
        s_tree.insert(_commitment);
        emit NewLeaf(s_tree.size - 1, _commitment);
    }

    function vote(bytes memory _proof, bytes32 _nullifierHash, bytes32 _root, bytes32 _vote, bytes32 _depth) public {
        /// Checkpoint 6 ///
        if (_root == bytes32(0)) {
            revert Voting__EmptyTree();
        }

        if (_root != bytes32(s_tree.root())) {
            revert Voting__InvalidRoot();
        }

        bytes32[] memory publicInputs = new bytes32[](4);
        publicInputs[0] = _nullifierHash;
        publicInputs[1] = _root;
        publicInputs[2] = _vote;
        publicInputs[3] = _depth;

        if (!i_verifier.verify(_proof, publicInputs)) {
            revert Voting__InvalidProof();
        }

        if (s_nullifierHashes[_nullifierHash]) {
            revert Voting__NullifierHashAlreadyUsed(_nullifierHash);
        }
        s_nullifierHashes[_nullifierHash] = true;

        if (_vote == bytes32(uint256(1))) {
            s_yesVotes++;
        } else {
            s_noVotes++;
        }

        emit VoteCast(_nullifierHash, msg.sender, _vote == bytes32(uint256(1)), block.timestamp, s_yesVotes, s_noVotes);
    }

    // --- View Functions ---

    function getVotingData()
        external
        view
        returns (string memory, uint256, uint256, uint256, uint256)
    {
        /// Checkpoint 2 ///
        return (
            s_question,
            s_yesVotes,
            s_noVotes,
            s_tree.size,
            s_tree.root()
        );
    }

    function getVoterData(address _voter) external view returns (bool, bool) {
        /// Checkpoint 2 ///
        return (s_voters[_voter], s_hasRegistered[_voter]);
    }
}