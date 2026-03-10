// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/ArbitrageValidator.sol";

contract ArbitrageValidatorTest is Test {
    ArbitrageValidator validator;

    function setUp() public {
        validator = new ArbitrageValidator();
    }

    function test_RevertOnZeroInput() public {
        address[] memory tokens = new address[](2);
        tokens[0] = address(1);
        tokens[1] = address(2);
        address[] memory pools = new address[](1);
        pools[0] = address(3);

        vm.expectRevert("Zero input");
        validator.validateCycle(tokens, pools, 0, 0);
    }

    function test_RevertOnLengthMismatch() public {
        address[] memory tokens = new address[](3);
        address[] memory pools = new address[](1);

        vm.expectRevert("Pools length mismatch");
        validator.validateCycle(tokens, pools, 1 ether, 0);
    }

    function test_RevertOnTooFewTokens() public {
        address[] memory tokens = new address[](1);
        tokens[0] = address(1);
        address[] memory pools = new address[](0);

        vm.expectRevert("Need at least 2 tokens");
        validator.validateCycle(tokens, pools, 1 ether, 0);
    }

    function test_RevertOnUnprofitableCycle() public {
        string memory rpcUrl = vm.envOr("ETH_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) return;

        vm.createSelectFork(rpcUrl);

        address weth = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
        address usdc = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
        address wethUsdcPool = 0xB4e16d0168e52d35CaCD2c6185b44281Ec28C9Dc;

        address[] memory tokens = new address[](2);
        tokens[0] = weth;
        tokens[1] = usdc;
        address[] memory pools = new address[](1);
        pools[0] = wethUsdcPool;

        vm.expectRevert("Cycle not profitable");
        validator.validateCycle(tokens, pools, 1 ether, type(uint256).max);
    }
}
