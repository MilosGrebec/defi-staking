// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {StakingPool} from "../src/StakingPool.sol";
import {IERC20Errors} from "openzeppelin-contracts/contracts/interfaces/draft-IERC6093.sol";

contract MockStakeToken is ERC20 {
    constructor() ERC20("Stake Token", "STAKE") {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract StakingPoolTest is Test {
    function test_StakeMovesTokensAndRecordsDeposit() public {
        address ana = makeAddr("ana");
        uint256 amount = 100 ether;

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);
        token.mint(ana, amount);

        vm.startPrank(ana);
        token.approve(address(pool), amount);
        pool.stake(amount);
        vm.stopPrank();

        assertEq(token.balanceOf(ana), 0);
        assertEq(token.balanceOf(address(pool)), amount);
        assertEq(pool.stakedBalance(ana), amount);
        assertEq(pool.totalStaked(), amount);
    }

    function test_WithdrawReturnsPartOfStake() public {
        address ana = makeAddr("ana");
        uint256 deposited = 100 ether;
        uint256 withdrawn = 40 ether;
        uint256 remaining = 60 ether;

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);
        token.mint(ana, deposited);

        vm.startPrank(ana);
        token.approve(address(pool), deposited);
        pool.stake(deposited);
        pool.withdraw(withdrawn);
        vm.stopPrank();

        assertEq(token.balanceOf(ana), withdrawn);
        assertEq(token.balanceOf(address(pool)), remaining);
        assertEq(pool.stakedBalance(ana), remaining);
        assertEq(pool.totalStaked(), remaining);
    }

    function test_RewardsSplitWhenSecondUserJoins() public {
        address ana = makeAddr("ana");
        address marko = makeAddr("marko");

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);

        token.mint(ana, 100 ether);
        token.mint(marko, 100 ether);
        rewardToken.mint(address(this), 100 ether);

        rewardToken.approve(address(pool), 100 ether);
        uint256 start = block.timestamp;
        pool.startRewards(1 ether, 100 seconds);

        vm.startPrank(ana);
        token.approve(address(pool), 100 ether);
        pool.stake(100 ether);
        vm.stopPrank();

        vm.warp(start + 20 seconds);
        assertEq(pool.earned(ana), 20 ether);

        vm.startPrank(marko);
        token.approve(address(pool), 100 ether);
        pool.stake(100 ether);
        vm.stopPrank();

        vm.warp(start + 120 seconds);
        assertEq(pool.earned(ana), 60 ether);
        assertEq(pool.earned(marko), 40 ether);

        vm.prank(ana);
        pool.claimReward();

        assertEq(rewardToken.balanceOf(ana), 60 ether);
        assertEq(pool.earned(ana), 0);
        assertEq(pool.stakedBalance(ana), 100 ether);
    }

    function test_WithdrawPreservesEarnedRewardsAndChangesFutureShare() public {
        address ana = makeAddr("ana");
        address marko = makeAddr("marko");

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);

        token.mint(ana, 100 ether);
        token.mint(marko, 100 ether);
        rewardToken.mint(address(this), 100 ether);

        rewardToken.approve(address(pool), 100 ether);
        pool.startRewards(1 ether, 100 seconds);
        uint256 start = block.timestamp;

        vm.startPrank(ana);
        token.approve(address(pool), 100 ether);
        pool.stake(100 ether);
        vm.stopPrank();

        vm.startPrank(marko);
        token.approve(address(pool), 100 ether);
        pool.stake(100 ether);
        vm.stopPrank();

        vm.warp(start + 20 seconds);
        vm.prank(ana);
        pool.withdraw(75 ether);

        assertEq(pool.stakedBalance(ana), 25 ether);
        assertEq(pool.totalStaked(), 125 ether);
        assertEq(pool.earned(ana), 10 ether);

        vm.warp(start + 70 seconds);
        vm.prank(ana);
        pool.withdraw(25 ether);

        assertEq(pool.stakedBalance(ana), 0);
        assertEq(pool.earned(ana), 20 ether);
        assertEq(token.balanceOf(ana), 100 ether);

        vm.warp(start + 100 seconds);
        assertEq(pool.earned(ana), 20 ether);
        assertEq(pool.earned(marko), 80 ether);

        vm.prank(ana);
        pool.claimReward();

        assertEq(rewardToken.balanceOf(ana), 20 ether);
        assertEq(pool.earned(ana), 0);
    }

    function test_FirstStakerEarnsOnlyAfterDepositing() public {
        address ana = makeAddr("ana");

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);

        token.mint(ana, 100 ether);
        rewardToken.mint(address(this), 100 ether);
        rewardToken.approve(address(pool), 100 ether);
        pool.startRewards(1 ether, 100 seconds);
        uint256 start = block.timestamp;

        vm.warp(start + 30 seconds);

        vm.startPrank(ana);
        token.approve(address(pool), 100 ether);
        pool.stake(100 ether);
        vm.stopPrank();

        assertEq(pool.totalStaked(), 100 ether);
        assertEq(pool.earned(ana), 0);

        vm.warp(start + 100 seconds);
        assertEq(pool.earned(ana), 70 ether);

        vm.prank(ana);
        pool.claimReward();

        assertEq(rewardToken.balanceOf(ana), 70 ether);
        assertEq(rewardToken.balanceOf(address(pool)), 30 ether);
    }

    function test_CampaignCanStartAfterFailedFunding() public {
        uint256 rate = 1 ether;
        uint256 duration = 100 seconds;
        uint256 budget = rate * duration;
        uint256 initialBalance = 99 ether;

        MockStakeToken token = new MockStakeToken();
        MockStakeToken rewardToken = new MockStakeToken();
        StakingPool pool = new StakingPool(token, rewardToken);

        rewardToken.mint(address(this), initialBalance);

        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(pool), 0, budget)
        );
        pool.startRewards(rate, duration);

        assertEq(pool.periodFinish(), 0);

        rewardToken.approve(address(pool), budget);

        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientBalance.selector, address(this), initialBalance, budget
            )
        );
        pool.startRewards(rate, duration);

        assertEq(pool.rewardRate(), 0);
        assertEq(pool.lastUpdateTime(), 0);
        assertEq(pool.periodFinish(), 0);
        assertEq(rewardToken.balanceOf(address(pool)), 0);
        assertEq(rewardToken.allowance(address(this), address(pool)), budget);

        rewardToken.mint(address(this), budget - initialBalance);
        uint256 start = block.timestamp;
        pool.startRewards(rate, duration);

        assertEq(pool.rewardRate(), rate);
        assertEq(pool.lastUpdateTime(), start);
        assertEq(pool.periodFinish(), start + duration);
        assertEq(rewardToken.balanceOf(address(pool)), budget);
    }
}
