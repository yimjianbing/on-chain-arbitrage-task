# DEX Arbitrage Cycle Detector

Off-chain arbitrage cycle detection (C++) and on-chain validation (Solidity/Foundry) for Uniswap V2 pools.

Loads ~38K Uniswap V2 pools, builds a token adjacency graph, enumerates WETH→X→Y→WETH 3-hop cycles, simulates profit via the AMM constant-product formula, and ranks the top opportunities. A Solidity contract validates candidates against live on-chain reserves.

## Prerequisites

- **C++17 compiler** (clang++ or g++)
- **CMake** >= 3.16
- **nlohmann-json** — `brew install nlohmann-json`
- **Foundry** (forge, cast) — `curl -L https://foundry.paradigm.xyz | bash && foundryup`

## Project Structure

```
├── part1/                    # C++ off-chain detector
│   ├── CMakeLists.txt
│   ├── include/              # Headers (pool.h, graph.h, amm.h, arbitrage.h, pool_parser.h)
│   └── src/                  # Source (main.cpp, pool_parser.cpp, graph.cpp, amm.cpp, arbitrage.cpp)
├── part2/                    # Solidity on-chain validator
│   ├── foundry.toml
│   ├── src/                  # ArbitrageValidator.sol
│   ├── test/                 # ArbitrageValidator.t.sol
│   └── script/               # ValidateCycle.s.sol (top-5 cycles hardcoded)
├── v2pools.json              # Input data (38,141 Uniswap V2 pools)
├── top10_cycles.json         # Output from Part 1
└── docs/
    └── report.md             # Challenge writeup
```

## Part 1: Off-Chain Detection (C++)

### Build

```bash
cd part1
mkdir -p build && cd build
cmake ..
make
```

### Run

```bash
./dex_arbitrage [path_to_pools_json]
```

| Argument | Default | Description |
|----------|---------|-------------|
| `path_to_pools_json` | `../../v2pools.json` | Path to the Uniswap V2 pool data file |

The default path assumes you run from `part1/build/` and `v2pools.json` is at the repo root.

### Example

```bash
# From part1/build/, using default path
./dex_arbitrage

# Explicit path
./dex_arbitrage /path/to/v2pools.json
```

### Output

- **Console:** Prints pool loading stats, graph construction info, and a ranked table of the top 10 profitable arbitrage cycles with optimal trade sizes.
- **JSON file:** Writes `top10_cycles.json` in the current working directory.

```json
{
  "cycles": [
    {
      "rank": 1,
      "path": ["0xc02aaa39...", "0xdac17f95...", "0xd233d1f6...", "0xc02aaa39..."],
      "pools": ["0x0d4a11d5...", "0x50b60715...", "0x582e3da3..."],
      "optimal_input_eth": 0.0005,
      "expected_output_eth": 116.15,
      "profit_eth": 116.15,
      "profit_ratio": 231150.75
    }
  ]
}
```

### Configuration

The minimum liquidity filter is hardcoded at `0.1 ETH` (`reserveETH >= 0.1`). To change it, modify the default parameter in `part1/include/pool_parser.h`:

```cpp
std::vector<Pool> loadPools(const std::string& filePath, double minReserveETH = 0.1);
```

## Part 2: On-Chain Validation (Solidity)

### Build

```bash
cd part2
forge build
```

### Run Tests

```bash
# Unit tests (no RPC needed)
forge test -v

# Fork tests (requires Ethereum RPC)
ETH_RPC_URL=https://eth.llamarpc.com forge test -v --match-test "Fork"
```

### Run Validation Script

The validation script validates the top 5 cycles from Part 1 against live on-chain reserves:

```bash
forge script script/ValidateCycle.s.sol --fork-url https://eth.llamarpc.com -vvvv
```

For each cycle it reports whether it's still profitable at current reserves, or shows the actual output if not.

## How It Works

1. **Load & filter** — Parse `v2pools.json`, discard pools with < 0.1 ETH liquidity (~7,700 survive)
2. **Build graph** — Adjacency list mapping each token to its pools
3. **Enumerate cycles** — For each WETH neighbor X, find X's neighbors Y that connect back to WETH (3-hop: WETH→X→Y→WETH)
4. **Simulate** — Apply Uniswap V2 AMM formula (`amountOut = 997 * amountIn * reserveOut / (1000 * reserveIn + 997 * amountIn)`) at each hop
5. **Optimize** — Ternary search for optimal trade size maximizing absolute profit
6. **Validate** — Solidity contract fetches live reserves via `getReserves()` and recomputes swaps with integer math
