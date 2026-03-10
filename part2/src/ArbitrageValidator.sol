// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IUniswapV2Pair {
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

contract ArbitrageValidator {
    /// @notice Validate an arbitrage cycle by fetching on-chain reserves
    /// @param tokens Token addresses in cycle order [A, B, C, A]
    /// @param pools Pool addresses for each hop [pool_AB, pool_BC, pool_CA]
    /// @param amountIn Starting amount in wei (for first token)
    /// @param minOut Minimum acceptable output; reverts if not met
    /// @return finalAmount The simulated output amount
    function validateCycle(
        address[] calldata tokens,
        address[] calldata pools,
        uint256 amountIn,
        uint256 minOut
    ) external view returns (uint256 finalAmount) {
        require(tokens.length >= 2, "Need at least 2 tokens");
        require(pools.length == tokens.length - 1, "Pools length mismatch");
        require(amountIn > 0, "Zero input");

        uint256 amount = amountIn;

        for (uint256 i = 0; i < pools.length; i++) {
            IUniswapV2Pair pair = IUniswapV2Pair(pools[i]);
            (uint112 reserve0, uint112 reserve1, ) = pair.getReserves();

            address tokenIn = tokens[i];
            address t0 = pair.token0();

            uint256 reserveIn;
            uint256 reserveOut;
            if (tokenIn == t0) {
                reserveIn = uint256(reserve0);
                reserveOut = uint256(reserve1);
            } else {
                reserveIn = uint256(reserve1);
                reserveOut = uint256(reserve0);
            }

            // Uniswap V2 getAmountOut
            uint256 amountInWithFee = amount * 997;
            uint256 numerator = amountInWithFee * reserveOut;
            uint256 denominator = reserveIn * 1000 + amountInWithFee;
            amount = numerator / denominator;
        }

        require(amount >= minOut, "Cycle not profitable");
        return amount;
    }
}
