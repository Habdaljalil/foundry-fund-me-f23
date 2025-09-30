// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../../src/FundMe.sol";
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";

contract FundMeTest is Test {
    FundMe fundMe;
    DeployFundMe deployFundMe;

    address USER = makeAddr("user");
    address OWNER;

    uint256 constant SEND_VALUE = 0.1 ether;
    uint256 constant STARTING_BALANCE = 10 ether;
    uint256 constant GAS_PRICE = 1;

    function setUp() external {
        // us --> FundMeTest --> FundMe
        // First function to run in contract;
        // it's not an actual test
        vm.deal(USER, STARTING_BALANCE);

        deployFundMe = new DeployFundMe();
        fundMe = deployFundMe.run();
        OWNER = fundMe.getOwner();
        vm.deal(OWNER, STARTING_BALANCE);
    }

    function testMinimumDollarIsFive() public view {
        assertEq(fundMe.MINIMUM_USD(), 5e18);
    }

    function testOwnerIsMsgSender() public view {
        console.log("Owner:", OWNER);
        console.log("Msg.sender:", msg.sender);
        // FundMeTest is the owner, not the deployer(me)
        assertEq(OWNER, msg.sender);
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

    modifier funded() {
        vm.prank(USER);
        fundMe.fund{value: SEND_VALUE}();
        _;
    }

    function testWithdrawForNotOwner() public funded {
        vm.prank(USER); // USER != owner => msg.sender
        vm.expectRevert();
        fundMe.withdraw();
    }

    // function testWithdrawForOwner() public funded {
    //     uint256 ownerBalanceBefore = msg.sender.balance;
    //     // USER sends transaction(value);
    //     vm.prank(fundMe.i_owner());
    //     fundMe.withdraw();
    //     // Owner calls withdraw function
    //     uint256 ownerBalanceAfter = msg.sender.balance;
    //     assertEq(ownerBalanceBefore, ownerBalanceAfter - SEND_VALUE);
    //     // Owner should have more eth because they're getting the ETH from User(minue gas fees)
    // }
    // DEPRECATED

    function testWithdrawWithASingleFunder() public funded {
        // Arrange
        uint256 startingOwnerBalance = OWNER.balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        // Act
        // uint256 gasStart = gasleft(); // 1000
        // // gasLeft = built in solidity function --> how much gas left in call

        vm.txGasPrice(GAS_PRICE);
        vm.prank(OWNER);
        fundMe.withdraw(); // c: 200

        // uint256 gasEnd = gasleft(); //800
        // uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
        // console.log(gasUsed);
        // Assert
        uint256 endingOwnerBalance = OWNER.balance;
        uint256 endingFundMeBalance = address(fundMe).balance;
        assertEq(endingFundMeBalance, 0);
        assertEq(startingFundMeBalance + startingOwnerBalance, endingOwnerBalance);
    }

    function testWithdrawFromMultipleFunders() public funded {
        uint160 numberOfFunders = 100;
        uint160 startingFunderIndex = 1;
        // address(0) --> reverts; we start at 1
        for (uint160 i = startingFunderIndex; i < numberOfFunders; i++) {
            // vm.prank new address
            // vm.deal new addresss
            // fund the fundMe
            hoax(address(i), SEND_VALUE);
            fundMe.fund{value: SEND_VALUE}();
            // must use uint160 because it has the
            // same # of bytes as address(castable)
        }

        uint256 startingOwnerBalance = OWNER.balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        vm.startPrank(OWNER);
        fundMe.withdraw(); // Should have spent gas?
        // Anvil gas price = 0; not realistic
        vm.stopPrank();
        // Anything between start/stop uses OWNER

        assertEq(address(fundMe).balance, 0);
        assertEq(startingFundMeBalance + startingOwnerBalance, OWNER.balance);
    }

    function testWithdrawFromMultipleFundersCheaper() public funded {
        uint160 numberOfFunders = 100;
        uint160 startingFunderIndex = 1;
        // address(0) --> reverts; we start at 1
        for (uint160 i = startingFunderIndex; i < numberOfFunders; i++) {
            // vm.prank new address
            // vm.deal new addresss
            // fund the fundMe
            hoax(address(i), SEND_VALUE);
            fundMe.fund{value: SEND_VALUE}();
            // must use uint160 because it has the
            // same # of bytes as address(castable)
        }

        uint256 startingOwnerBalance = OWNER.balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        vm.startPrank(OWNER);
        fundMe.cheaperWithdraw(); // Should have spent gas?
        // Anvil gas price = 0; not realistic
        vm.stopPrank();
        // Anything between start/stop uses OWNER

        assertEq(address(fundMe).balance, 0);
        assertEq(startingFundMeBalance + startingOwnerBalance, OWNER.balance);
    }
}
