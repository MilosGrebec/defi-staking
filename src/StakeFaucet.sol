// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";

contract StakeFaucet {
    using SafeERC20 for IERC20;

    error AlreadyClaimed();

    uint256 public constant CLAIM_AMOUNT = 100 ether;

    IERC20 public immutable stakingToken;
    mapping(address => bool) public hasClaimed;

    event TokensClaimed(address indexed user, uint256 amount);

    constructor(IERC20 stakingToken_) {
        stakingToken = stakingToken_;
    }

    function claim() external {
        if (hasClaimed[msg.sender]) revert AlreadyClaimed();

        hasClaimed[msg.sender] = true;
        stakingToken.safeTransfer(msg.sender, CLAIM_AMOUNT);

        emit TokensClaimed(msg.sender, CLAIM_AMOUNT);
    }
}
