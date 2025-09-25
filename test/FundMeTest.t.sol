// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../src/FundMe.sol";
import {DeployFundMe} from "../script/DeployFundMe.s.sol";

contract FundMeTest is Test {
    FundMe fundMe;
    DeployFundMe deployFundMe;

    address USER = makeAddr("user");
    uint256 constant SEND_VALUE = 0.1 ether;
    uint256 constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        // us --> FundMeTest --> FundMe
        // First function to run in contract;
        // it's not an actual test
        vm.deal(USER, STARTING_BALANCE);

        deployFundMe = new DeployFundMe();
        fundMe = deployFundMe.run();
    }

    function testMinimumDollarIsFive() public view {
        assertEq(fundMe.MINIMUM_USD(), 5e18);
    }

    function testOwnerIsMsgSender() public view {
        console.log("Owner:", fundMe.i_owner());
        console.log("Msg.sender:", msg.sender);
        // FundMeTest is the owner, not the deployer(me)
        assertEq(fundMe.i_owner(), msg.sender);
    }

    function testPriceFeedVersionIsAccurate() public view {
        if (block.chainid == 11155111) {
            uint256 version = fundMe.getVersion();
            assertEq(version, 4);
        } else if (block.chainid == 1) {
            uint256 version = fundMe.getVersion();
            assertEq(version, 6);
        }
    }

    function testFundFailsWithoutEnoughETH() public {
        vm.expectRevert(); // the next line should revert
        // assert(this.tx reverts)
        fundMe.fund(); // 0 < 5 USD
    }

    function testFundUpdatesFundedDataStructure() public {
        vm.prank(USER); // The next TX sent by user
        fundMe.fund{value: SEND_VALUE}();
        uint256 amountFunded = fundMe.getAddressToAmountFunded(USER);
        assertEq(amountFunded, SEND_VALUE);
    }

    function testAddsFunderToArrayofFunders() public {
        vm.prank(USER);
        fundMe.fund{value: SEND_VALUE}();
        address funder = fundMe.getFunder(0);
        // This will be the first transaction
        assertEq(funder, USER); 
    }

    function testWithdrawForNotOwner() public {
        vm.prank(USER); // USER != owner => msg.sender
        vm.expectRevert();
        fundMe.withdraw();
    }

    function testWithdrawForOwner() public {
        console.log(msg.sender, fundMe.i_owner());
        uint256 ownerBalanceBefore = msg.sender.balance;
        fundMe.fund{value: SEND_VALUE}();
        fundMe.withdraw();
        uint256 ownerBalanceAfter = msg.sender.balance;
        assertEq(ownerBalanceBefore, ownerBalanceAfter - SEND_VALUE);
    }
}