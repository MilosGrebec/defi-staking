// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {DemoToken} from "../src/DemoToken.sol";
import {StakeFaucet} from "../src/StakeFaucet.sol";

contract StakeFaucetTest is Test {
    function test_EachAddressCanClaimOnce() public {
        address ana = makeAddr("ana");
        address marko = makeAddr("marko");

        DemoToken token = new DemoToken("Stake Token", "STAKE", 200 ether);
        StakeFaucet faucet = new StakeFaucet(token);
        token.transfer(address(faucet), 200 ether);

        vm.prank(ana);
        faucet.claim();

        assertEq(token.balanceOf(ana), 100 ether);
        assertTrue(faucet.hasClaimed(ana));

        vm.expectRevert(StakeFaucet.AlreadyClaimed.selector);
        vm.prank(ana);
        faucet.claim();

        vm.prank(marko);
        faucet.claim();

        assertEq(token.balanceOf(ana), 100 ether);
        assertEq(token.balanceOf(marko), 100 ether);
        assertEq(token.balanceOf(address(faucet)), 0);
    }
}
