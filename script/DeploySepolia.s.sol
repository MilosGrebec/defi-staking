// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {DeployLocal} from "./DeployLocal.s.sol";

contract DeploySepolia is DeployLocal {
    function run() external override {
        require(block.chainid == 11_155_111, "Expected Sepolia");
        uint256 duration = vm.envOr("CAMPAIGN_DURATION_SECONDS", uint256(1 days));
        require(duration > 0, "Campaign duration must be positive");

        _deploy(duration);
    }
}
