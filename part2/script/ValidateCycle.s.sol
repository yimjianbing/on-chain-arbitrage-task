// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/ArbitrageValidator.sol";

contract ValidateCycleScript is Script {
    ArbitrageValidator validator;

    function run() external {
        validator = new ArbitrageValidator();
        console.log("=== Arbitrage Cycle Validator ===");
        console.log("Validator deployed at:", address(validator));
        console.log("");

        // Top 5 cycles from Part 1 (off-chain detection)
        _validateCycle1();
        _validateCycle2();
        _validateCycle3();
        _validateCycle4();
        _validateCycle5();
    }

    // Cycle #1: WETH -> USDT -> 0xd233... -> WETH
    // Off-chain profit: 116.15 ETH (input: 0.0005 ETH)
    function _validateCycle1() internal {
        console.log("--- Cycle #1: WETH -> USDT -> 0xd233 -> WETH ---");

        address[] memory tokens = new address[](4);
        tokens[0] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH
        tokens[1] = 0xdAC17F958D2ee523a2206206994597C13D831ec7; // USDT
        tokens[2] = 0xd233D1f6FD11640081aBB8db125f722b5dc729dc; // intermediate token
        tokens[3] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH

        address[] memory pools = new address[](3);
        pools[0] = 0x0d4a11d5EEaaC28EC3F61d100daF4d40471f1852; // WETH-USDT
        pools[1] = 0x50b6071561f068963Bcfe2B341126cd6aCcaFAFb; // USDT-0xd233
        pools[2] = 0x582E3DA39948C6339433008703211aD2c13EB2ac; // 0xd233-WETH

        uint256 amountIn = 502500000000000; // 0.0005025 ETH in wei
        _tryValidate(tokens, pools, amountIn);
    }

    // Cycle #2: WETH -> DAI -> 0xd233... -> WETH
    // Off-chain profit: 35.90 ETH (input: 20.53 ETH)
    function _validateCycle2() internal {
        console.log("--- Cycle #2: WETH -> DAI -> 0xd233 -> WETH ---");

        address[] memory tokens = new address[](4);
        tokens[0] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH
        tokens[1] = 0x6B175474E89094C44Da98b954EedeAC495271d0F; // DAI
        tokens[2] = 0xd233D1f6FD11640081aBB8db125f722b5dc729dc; // intermediate token
        tokens[3] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH

        address[] memory pools = new address[](3);
        pools[0] = 0xA478c2975Ab1Ea89e8196811F51A7B7Ade33eB11; // WETH-DAI
        pools[1] = 0x1d1126cc2C77384448913b41fbf308563AaE1f16; // DAI-0xd233
        pools[2] = 0x582E3DA39948C6339433008703211aD2c13EB2ac; // 0xd233-WETH

        uint256 amountIn = 20528952438209707000; // 20.529 ETH in wei
        _tryValidate(tokens, pools, amountIn);
    }

    // Cycle #3: WETH -> AMPL -> 0xd233... -> WETH
    // Off-chain profit: 35.08 ETH (input: 7.88 ETH)
    function _validateCycle3() internal {
        console.log("--- Cycle #3: WETH -> AMPL -> 0xd233 -> WETH ---");

        address[] memory tokens = new address[](4);
        tokens[0] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH
        tokens[1] = 0xD46bA6D942050d489DBd938a2C909A5d5039A161; // AMPL
        tokens[2] = 0xd233D1f6FD11640081aBB8db125f722b5dc729dc; // intermediate token
        tokens[3] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH

        address[] memory pools = new address[](3);
        pools[0] = 0xc5be99A02C6857f9Eac67BbCE58DF5572498F40c; // WETH-AMPL
        pools[1] = 0xAB7B749a56322E15ecD685077CcB69AC9FC5DC0e; // AMPL-0xd233
        pools[2] = 0x582E3DA39948C6339433008703211aD2c13EB2ac; // 0xd233-WETH

        uint256 amountIn = 7882302731969780000; // 7.882 ETH in wei
        _tryValidate(tokens, pools, amountIn);
    }

    // Cycle #4: WETH -> USDC -> 0xd233... -> WETH
    // Off-chain profit: 17.79 ETH (input: 10.44 ETH)
    function _validateCycle4() internal {
        console.log("--- Cycle #4: WETH -> USDC -> 0xd233 -> WETH ---");

        address[] memory tokens = new address[](4);
        tokens[0] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH
        tokens[1] = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48; // USDC
        tokens[2] = 0xd233D1f6FD11640081aBB8db125f722b5dc729dc; // intermediate token
        tokens[3] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH

        address[] memory pools = new address[](3);
        pools[0] = 0xB4e16d0168e52d35CaCD2c6185b44281Ec28C9Dc; // WETH-USDC
        pools[1] = 0xF6C0428F56F9CA7ed54bd824a4856E92c3A8e401; // USDC-0xd233
        pools[2] = 0x582E3DA39948C6339433008703211aD2c13EB2ac; // 0xd233-WETH

        uint256 amountIn = 10437379840788388000; // 10.437 ETH in wei
        _tryValidate(tokens, pools, amountIn);
    }

    // Cycle #5: WETH -> LINK -> 0xd233... -> WETH
    // Off-chain profit: 7.25 ETH (input: 14.03 ETH)
    function _validateCycle5() internal {
        console.log("--- Cycle #5: WETH -> LINK -> 0xd233 -> WETH ---");

        address[] memory tokens = new address[](4);
        tokens[0] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH
        tokens[1] = 0x514910771AF9Ca656af840dff83E8264EcF986CA; // LINK
        tokens[2] = 0xd233D1f6FD11640081aBB8db125f722b5dc729dc; // intermediate token
        tokens[3] = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2; // WETH

        address[] memory pools = new address[](3);
        pools[0] = 0xa2107FA5B38d9bbd2C461D6EDf11B11A50F6b974; // WETH-LINK
        pools[1] = 0x81a8bd7f2b29cEE72aAe18dA9B4637acf4Bc125A; // LINK-0xd233
        pools[2] = 0x582E3DA39948C6339433008703211aD2c13EB2ac; // 0xd233-WETH

        uint256 amountIn = 14026884437283010000; // 14.027 ETH in wei
        _tryValidate(tokens, pools, amountIn);
    }

    function _tryValidate(
        address[] memory tokens,
        address[] memory pools,
        uint256 amountIn
    ) internal {
        try validator.validateCycle(tokens, pools, amountIn, amountIn) returns (uint256 result) {
            console.log("  PROFITABLE! Output (wei):", result);
            console.log("  Input (wei):", amountIn);
            console.log("  Profit (wei):", result - amountIn);
        } catch {
            // Try with minOut = 0 to see actual output
            try validator.validateCycle(tokens, pools, amountIn, 0) returns (uint256 result) {
                console.log("  NOT PROFITABLE at current reserves");
                console.log("  Output (wei):", result);
                console.log("  Input (wei):", amountIn);
                if (result < amountIn) {
                    console.log("  Loss (wei):", amountIn - result);
                }
            } catch {
                console.log("  FAILED: cycle execution reverted");
            }
        }
        console.log("");
    }
}
