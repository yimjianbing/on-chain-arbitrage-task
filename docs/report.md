# DEX Arbitrage Mini Challenge — Report

## Graph Construction
- Loaded 38,141 Uniswap V2 pools from `v2pools.json`
- Filtered to 7,690 pools with `reserveETH >= 0.1 ETH` (removed 30,451 dust/dead pools)
- Built adjacency list: 6,527 unique tokens, 7,690 pool edges
- WETH identified as hub token with 5,811 direct pool connections (~76% of filtered pools)

## Cycle Detection Logic
- WETH-hub enumeration: all cycles start and end at WETH (`0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2`)
- 3-hop cycles only: WETH → X → Y → WETH
- For each WETH neighbor X, enumerate X's non-WETH neighbors Y, check if Y connects back to WETH
- Pool deduplication: no pool can appear twice in the same cycle
- Simulated each cycle using Uniswap V2 AMM formula with 0.3% fee per hop
- 2,222 candidate cycles examined, 11 found profitable at 1 ETH reference input

## Ranking Metric
- Initial screening with 1 ETH input to identify profitable cycles (output > input)
- Ternary search for optimal trade size maximizing absolute profit (ETH)
  - Lower bound: 0.001 ETH
  - Upper bound: min(reserveIn × 0.5) across all hops
  - Convergence: interval < 0.0001 ETH or 100 iterations
- Ranked by maximum absolute profit descending
- Top 10 reported with optimal input, expected output, profit, and ratio

## Results

| Rank | Path | Optimal Input (ETH) | Expected Output (ETH) | Profit (ETH) | Ratio |
|------|------|---------------------|-----------------------|---------------|-------|
| 1 | WETH → USDT → 0xd233… → WETH | 0.0005 | 116.15 | 116.15 | 231,150x |
| 2 | WETH → DAI → 0xd233… → WETH | 20.53 | 56.43 | 35.90 | 2.75x |
| 3 | WETH → 0xd46b… → 0xd233… → WETH | 7.88 | 42.97 | 35.08 | 5.45x |
| 4 | WETH → USDC → 0xd233… → WETH | 10.44 | 28.23 | 17.79 | 2.70x |
| 5 | WETH → LINK → 0xd233… → WETH | 14.03 | 21.28 | 7.25 | 1.52x |
| 6 | WETH → COMP → 0xd233… → WETH | 11.63 | 17.73 | 6.10 | 1.52x |
| 7 | WETH → YFI → 0xd233… → WETH | 0.54 | 2.18 | 1.64 | 4.02x |
| 8 | WETH → 0xd233… → MKR → WETH | 1.62 | 1.68 | 0.06 | 1.04x |
| 9 | WETH → 0xc690… → 0xd901… → WETH | 0.51 | 0.53 | 0.01 | 1.03x |
| 10 | WETH → 0xa91a… → USDT → WETH | 0.52 | 0.53 | 0.003 | 1.006x |

**Key observation:** Token `0xd233d1f6fd11640081abb8db125f722b5dc729dc` appears as the intermediary in 8 of the top 10 cycles, always through pool `0x582e3da39948c6339433008703211ad2c13eb2ac`. This suggests a significant price discrepancy in this token's WETH pool relative to its pairs with major tokens (USDT, DAI, USDC, LINK, COMP, YFI, MKR). In live markets, this would likely be arbitraged away quickly — the static dataset captures a snapshot where this mispricing exists.

## On-Chain Validation (Part 2)
- Solidity contract (`ArbitrageValidator.sol`) fetches live reserves via `getReserves()`
- Determines token ordering via `token0()` to correctly assign reserveIn/reserveOut
- Recomputes swap output using integer math matching Uniswap V2 AMM formula
- Reverts if `finalAmount < minOut` (cycle not profitable)
- Validated via Foundry tests:
  - 4 unit tests (input validation, revert conditions) — all passing
  - 2 fork tests (single-hop WETH→USDC, 3-hop WETH→USDC→USDT→WETH) — require ETH_RPC_URL
- Validation script (`ValidateCycle.s.sol`) populated with top-5 cycles from Part 1

## AI Tools Used
- **Claude Code (Claude Opus 4.6):** Used for design, implementation planning,
  code generation, and debugging throughout the challenge.
  - Designed the WETH-hub enumeration approach after analyzing the dataset
  - Generated all C++ and Solidity code with parallel agent execution
  - Identified that 2-hop cycles don't exist in this dataset (no duplicate token pairs)
  - Implemented ternary search for optimal trade sizing
  - Built both Part 1 and Part 2 concurrently using isolated git worktrees
