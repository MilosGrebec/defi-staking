// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {DemoToken} from "../src/DemoToken.sol";
import {StakingPool} from "../src/StakingPool.sol";
import {StakeFaucet} from "../src/StakeFaucet.sol";

contract DeployLocal is Script {
    function run() external virtual {
        _deploy(1 days);
    }

    function _deploy(uint256 duration) internal {
        uint256 rate = 0.01 ether;
        uint256 budget = rate * duration;

        vm.startBroadcast();

        DemoToken stakeToken = new DemoToken("Stake Token", "STAKE", 101_000 ether);
        DemoToken rewardToken = new DemoToken("Reward Token", "RWD", budget);
        StakingPool pool = new StakingPool(stakeToken, rewardToken);

        StakeFaucet faucet = new StakeFaucet(stakeToken);
        require(stakeToken.transfer(address(faucet), 100_000 ether), "Faucet funding failed");

        rewardToken.approve(address(pool), budget);
        pool.startRewards(rate, duration);

        vm.stopBroadcast();

        console2.log("STAKE:", address(stakeToken));
        console2.log("RWD:", address(rewardToken));
        console2.log("Pool:", address(pool));
        console2.log("Faucet:", address(faucet));
    }
}
