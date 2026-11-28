// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";

contract StakingPool {
    using SafeERC20 for IERC20;

    error ZeroAmount();
    error InsufficientStake(uint256 available, uint256 requested);
    error NotRewardAdmin();
    error CampaignAlreadyStarted();
    error InvalidRewardToken();

    uint256 private constant PRECISION = 1e18;

    IERC20 public immutable stakingToken;
    IERC20 public immutable rewardToken;

    address public immutable rewardAdmin;

    mapping(address => uint256) public stakedBalance;
    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;

    uint256 public totalStaked;
    uint256 public rewardRate;
    uint256 public periodFinish;
    uint256 public lastUpdateTime;
    uint256 public rewardPerTokenStored;

    event Staked(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event RewardPaid(address indexed user, uint256 amount);

    constructor(IERC20 stakingToken_, IERC20 rewardToken_) {
        if (address(rewardToken_) == address(0) || address(rewardToken_) == address(stakingToken_)) {
            revert InvalidRewardToken();
        }
        stakingToken = stakingToken_;
        rewardToken = rewardToken_;
        rewardAdmin = msg.sender;
    }

    function stake(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();

        _updateReward(msg.sender);
        stakedBalance[msg.sender] += amount;
        totalStaked += amount;

        stakingToken.safeTransferFrom(msg.sender, address(this), amount);

        emit Staked(msg.sender, amount);
    }

    function withdraw(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        _updateReward(msg.sender);
        uint256 balance = stakedBalance[msg.sender];
        if (amount > balance) revert InsufficientStake(balance, amount);
        stakedBalance[msg.sender] = balance - amount;
        totalStaked -= amount;
        stakingToken.safeTransfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function startRewards(uint256 rate, uint256 duration) external {
        if (msg.sender != rewardAdmin) revert NotRewardAdmin();
        if (periodFinish != 0) revert CampaignAlreadyStarted();
        if (rate == 0 || duration == 0) revert ZeroAmount();

        rewardRate = rate;
        lastUpdateTime = block.timestamp;
        periodFinish = block.timestamp + duration;

        rewardToken.safeTransferFrom(msg.sender, address(this), rate * duration);
    }

    function _rewardTime() private view returns (uint256) {
        if (block.timestamp < periodFinish) return block.timestamp;
        return periodFinish;
    }

    function rewardPerToken() public view returns (uint256) {
        if (totalStaked == 0) return rewardPerTokenStored;
        uint256 elapsed = _rewardTime() - lastUpdateTime;
        return rewardPerTokenStored + (elapsed * rewardRate * PRECISION) / totalStaked;
    }

    function earned(address user) public view returns (uint256) {
        uint256 rewardPerTokenDelta = rewardPerToken() - userRewardPerTokenPaid[user];
        return rewards[user] + (stakedBalance[user] * rewardPerTokenDelta) / PRECISION;
    }

    function _updateReward(address user) private {
        rewards[user] = earned(user);
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = _rewardTime();
        userRewardPerTokenPaid[user] = rewardPerTokenStored;
    }

    function claimReward() external {
        _updateReward(msg.sender);
        uint256 reward = rewards[msg.sender];
        if (reward == 0) return;
        rewards[msg.sender] = 0;
        rewardToken.safeTransfer(msg.sender, reward);
        emit RewardPaid(msg.sender, reward);
    }
}
