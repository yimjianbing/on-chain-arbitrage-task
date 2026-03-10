# DEX Arbitrage Mini Challenge — Design Spec

## Overview

Build an off-chain arbitrage cycle detector (C++) and on-chain validator (Solidity/Foundry) for Uniswap V2 pools.

**Input:** `v2pools.json` — 38,141 Uniswap V2 pools, 33,356 unique tokens, 31,790 WETH pools.

## Part 1: Off-Chain Cycle Detection (C++)

### Data Pipeline

1. Parse `v2pools.json` using nlohmann/json (header-only).
2. Filter pools with `reserveETH < 0.1` to remove dust/dead pools (~7,700 pools survive). This threshold removes negligible-liquidity pools where arbitrage profit would be immaterial.
3. Parse reserves as `double`. Note: JSON reserves are already human-readable (divided by `10^decimals`), so no decimal conversion is needed in Part 1. `double` provides ~15-17 significant digits, sufficient for profit ranking (not executing real trades).
4. Build adjacency list: `unordered_map<string, vector<Pool*>>` keyed by token address.

### Cycle Detection (WETH-Hub Enumeration)

WETH (`0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2`) is the start/end token.

- **3-hop (WETH→X→Y→WETH):** For each WETH neighbor X, enumerate X's non-WETH neighbors Y. Check if Y has a pool back to WETH. Simulate the full 3-swap cycle.

Note: 2-hop cycles (WETH→X→WETH via two distinct pools) are theoretically possible but this dataset contains no duplicate token pairs, so only 3-hop cycles are enumerated.

### AMM Swap Formula

Uniswap V2 constant product with 0.3% fee:

```
amountOut = (997 * amountIn * reserveOut) / (1000 * reserveIn + 997 * amountIn)
```

Applied sequentially at each hop.

### Profit Simulation & Ranking

- Simulate each cycle with 1 ETH reference input to identify profitable cycles (`amountOut > amountIn`).
- For profitable cycles, binary search for optimal input that maximizes absolute profit (`amountOut - amountIn`), constrained by pool reserves.
- Rank by maximum absolute profit (ETH) descending.
- Output top 10.

### Trade Size Recommendation

Binary search over input amount. As input grows, slippage reduces the profit ratio — the optimal trade size balances profit ratio against absolute return.

- **Lower bound:** 0.001 ETH
- **Upper bound:** min(reserveOut of first pool * 0.5) — never attempt to drain more than half a pool
- **Convergence:** stop when input interval < 0.0001 ETH

## Part 2: On-Chain Validation (Solidity/Foundry)

### Smart Contract (`ArbitrageValidator.sol`)

```solidity
function validateCycle(
    address[] calldata tokens,
    address[] calldata pools,
    uint256 amountIn,
    uint256 minOut
) external view returns (uint256 finalAmount)
```

- Fetches live reserves via `IUniswapV2Pair(pool).getReserves()` — returns raw `uint112` values (not decimal-adjusted)
- Determines token0/token1 ordering per Uniswap convention (lower address = token0)
- Recomputes swap output using AMM formula on-chain (integer math, truncating division)
- Reverts if `finalAmount < minOut`
- `amountIn` and `minOut` are in wei (raw token units). Part 1's `optimal_input_eth` must be converted: `amountIn = optimal_input_eth * 1e18`

### Validation Script

- Reads top-10 cycles from Part 1 output (JSON)
- Encodes and calls `validateCycle` for each
- Uses `forge script --fork-url <mainnet_rpc>` for live state

### Testing

- Fork mainnet via `vm.createSelectFork()`
- Test profitable and unprofitable cycles
- Test revert conditions (insufficient output, invalid inputs)

## Project Structure

```
on-chain-arbitrage/
├── part1/
│   ├── CMakeLists.txt
│   ├── src/
│   │   ├── main.cpp
│   │   ├── pool_parser.cpp
│   │   ├── graph.cpp
│   │   ├── amm.cpp
│   │   └── arbitrage.cpp
│   └── include/
│       ├── pool.h
│       ├── graph.h
│       ├── amm.h
│       └── arbitrage.h
├── part2/
│   ├── foundry.toml
│   ├── src/
│   │   └── ArbitrageValidator.sol
│   ├── test/
│   │   └── ArbitrageValidator.t.sol
│   └── script/
│       └── ValidateCycle.s.sol
├── v2pools.json
└── docs/
    └── report.md
```

## Output Format

```json
{
  "cycles": [
    {
      "rank": 1,
      "path": ["0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2", "0xabc...", "0xdef...", "0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2"],
      "pools": ["0x111...", "0x222...", "0x333..."],
      "optimal_input_eth": 2.5,
      "expected_output_eth": 2.53,
      "profit_eth": 0.03,
      "profit_ratio": 1.012
    }
  ]
}
```

## Approach Rationale

WETH-hub enumeration was chosen because:
- 83% of pools contain WETH — it's the natural liquidity hub
- Dramatically reduces search space vs. full graph enumeration
- Matches real-world DEX arbitrage patterns (most arb starts/ends with ETH)
- 3-hop cycles capture the vast majority of profitable opportunities
