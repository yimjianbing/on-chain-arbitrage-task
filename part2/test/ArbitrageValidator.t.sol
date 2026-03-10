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

    function test_ValidateCycleOnFork() public {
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

        uint256 result = validator.validateCycle(tokens, pools, 1 ether, 0);
        assertGt(result, 0, "Should return non-zero USDC");
        console.log("1 ETH -> USDC:", result);
    }

    function test_ValidateFullCycleOnFork() public {
        string memory rpcUrl = vm.envOr("ETH_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) return;

        vm.createSelectFork(rpcUrl);

        address weth = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
        address usdc = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
        address usdt = 0xdAC17F958D2ee523a2206206994597C13D831ec7;

        address wethUsdc = 0xB4e16d0168e52d35CaCD2c6185b44281Ec28C9Dc;
        address usdcUsdt = 0x3041CbD36888bECc7bbCBc0045E3B1f144466f5f;
        address usdtWeth = 0x0d4a11d5EEaaC28EC3F61d100daF4d40471f1852;

        address[] memory tokens = new address[](4);
        tokens[0] = weth;
        tokens[1] = usdc;
        tokens[2] = usdt;
        tokens[3] = weth;

        address[] memory pools = new address[](3);
        pools[0] = wethUsdc;
        pools[1] = usdcUsdt;
        pools[2] = usdtWeth;

        uint256 result = validator.validateCycle(tokens, pools, 1 ether, 0);
        assertGt(result, 0, "Should complete full 3-hop cycle");
        console.log("3-hop cycle output (wei):", result);
        console.log("Profitable:", result > 1 ether);
    }
}
