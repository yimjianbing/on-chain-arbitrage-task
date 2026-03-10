# DEX Arbitrage Cycle Detection — Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a C++ off-chain arbitrage cycle detector and a Solidity on-chain validator for Uniswap V2 pools.

**Architecture:** WETH-hub 3-hop cycle enumeration over ~38K Uniswap V2 pools. Part 1 loads pool data, builds a token adjacency graph, enumerates WETH→X→Y→WETH cycles, simulates profit via the AMM formula, and outputs top-10 ranked results as JSON. Part 2 validates candidate cycles on-chain using a Foundry-based Solidity contract that fetches live reserves.

**Tech Stack:** C++17 (clang++), CMake, nlohmann/json. Solidity 0.8.x, Foundry (forge/cast).

**Spec:** `docs/superpowers/specs/2026-03-10-dex-arbitrage-design.md`

---

## Chunk 1: Part 1 — C++ Off-Chain Detection

### Task 1: Project Scaffolding & Dependencies

**Files:**
- Create: `part1/CMakeLists.txt`
- Create: `part1/include/pool.h`
- Create: `part1/src/main.cpp`

- [ ] **Step 1: Install nlohmann-json**

```bash
brew install nlohmann-json
```

Expected: nlohmann-json installed at `/opt/homebrew/include/nlohmann/json.hpp`

- [ ] **Step 2: Create CMakeLists.txt**

```cmake
cmake_minimum_required(VERSION 3.16)
project(dex_arbitrage CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(nlohmann_json REQUIRED)

add_executable(dex_arbitrage
    src/main.cpp
    src/pool_parser.cpp
    src/graph.cpp
    src/amm.cpp
    src/arbitrage.cpp
)

target_include_directories(dex_arbitrage PRIVATE include)
target_link_libraries(dex_arbitrage PRIVATE nlohmann_json::nlohmann_json)
```

- [ ] **Step 3: Create pool.h with data structures**

```cpp
#pragma once
#include <string>
#include <vector>

struct Pool {
    std::string id;          // pool address
    std::string token0;      // token0 address
    std::string token1;      // token1 address
    double reserve0;         // human-readable reserve
    double reserve1;         // human-readable reserve
    double reserveETH;
};

struct Cycle {
    std::vector<std::string> tokens;  // e.g., [WETH, X, Y, WETH]
    std::vector<const Pool*> pools;   // pools used at each hop
    double optimalInput;     // optimal trade size in ETH
    double expectedOutput;   // output in ETH
    double profit;           // expectedOutput - optimalInput
    double profitRatio;      // expectedOutput / optimalInput
};

const std::string WETH = "0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2";
```

- [ ] **Step 4: Create minimal main.cpp**

```cpp
#include <iostream>
#include "pool.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;
    std::cout << "Data: " << dataPath << std::endl;
    return 0;
}
```

- [ ] **Step 5: Build and verify**

```bash
cd part1 && mkdir -p build && cd build
cmake .. && make
./dex_arbitrage
```

Expected: Prints "DEX Arbitrage Detector" and "Data: ../v2pools.json"

- [ ] **Step 6: Commit**

```bash
git add part1/CMakeLists.txt part1/include/pool.h part1/src/main.cpp
git commit -m "feat(part1): scaffold C++ project with CMake and pool data structures"
```

---

### Task 2: Pool Parser — Load & Filter JSON

**Files:**
- Create: `part1/include/pool_parser.h`
- Create: `part1/src/pool_parser.cpp`
- Modify: `part1/src/main.cpp`

- [ ] **Step 1: Create pool_parser.h**

```cpp
#pragma once
#include "pool.h"
#include <vector>
#include <string>

std::vector<Pool> loadPools(const std::string& filePath, double minReserveETH = 0.1);
```

- [ ] **Step 2: Create pool_parser.cpp**

```cpp
#include "pool_parser.h"
#include <nlohmann/json.hpp>
#include <fstream>
#include <iostream>

using json = nlohmann::json;

std::vector<Pool> loadPools(const std::string& filePath, double minReserveETH) {
    std::ifstream file(filePath);
    if (!file.is_open()) {
        std::cerr << "Error: Cannot open " << filePath << std::endl;
        return {};
    }

    json data = json::parse(file);
    std::vector<Pool> pools;
    pools.reserve(data.size());

    int skipped = 0;
    for (const auto& p : data) {
        double reserveETH = std::stod(p["reserveETH"].get<std::string>());
        if (reserveETH < minReserveETH) {
            skipped++;
            continue;
        }

        Pool pool;
        pool.id = p["id"].get<std::string>();
        pool.token0 = p["token0"]["id"].get<std::string>();
        pool.token1 = p["token1"]["id"].get<std::string>();
        pool.reserve0 = std::stod(p["reserve0"].get<std::string>());
        pool.reserve1 = std::stod(p["reserve1"].get<std::string>());
        pool.reserveETH = reserveETH;
        pools.push_back(pool);
    }

    std::cout << "Loaded " << pools.size() << " pools (filtered " << skipped << " below " << minReserveETH << " ETH)" << std::endl;
    return pools;
}
```

- [ ] **Step 3: Update main.cpp to load pools**

```cpp
#include <iostream>
#include "pool.h"
#include "pool_parser.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;

    auto pools = loadPools(dataPath);
    if (pools.empty()) {
        std::cerr << "No pools loaded." << std::endl;
        return 1;
    }

    return 0;
}
```

- [ ] **Step 4: Build and run**

```bash
cd part1/build && cmake .. && make && ./dex_arbitrage
```

Expected: "Loaded ~7700 pools (filtered ~30400 below 0.1 ETH)"

- [ ] **Step 5: Commit**

```bash
git add part1/include/pool_parser.h part1/src/pool_parser.cpp part1/src/main.cpp
git commit -m "feat(part1): add pool parser with JSON loading and liquidity filtering"
```

---

### Task 3: Graph Construction

**Files:**
- Create: `part1/include/graph.h`
- Create: `part1/src/graph.cpp`
- Modify: `part1/src/main.cpp`

- [ ] **Step 1: Create graph.h**

```cpp
#pragma once
#include "pool.h"
#include <unordered_map>
#include <vector>
#include <string>

// Maps token address -> list of pools involving that token
using AdjacencyList = std::unordered_map<std::string, std::vector<const Pool*>>;

AdjacencyList buildGraph(const std::vector<Pool>& pools);

// Get the "other" token in a pool given one token
std::string otherToken(const Pool& pool, const std::string& token);

// Get reserves oriented for a swap: (reserveIn, reserveOut) given the input token
std::pair<double, double> getReserves(const Pool& pool, const std::string& tokenIn);
```

- [ ] **Step 2: Create graph.cpp**

```cpp
#include "graph.h"
#include <iostream>

AdjacencyList buildGraph(const std::vector<Pool>& pools) {
    AdjacencyList adj;
    for (const auto& pool : pools) {
        adj[pool.token0].push_back(&pool);
        adj[pool.token1].push_back(&pool);
    }
    std::cout << "Graph: " << adj.size() << " tokens, "
              << pools.size() << " edges" << std::endl;
    return adj;
}

std::string otherToken(const Pool& pool, const std::string& token) {
    return (pool.token0 == token) ? pool.token1 : pool.token0;
}

std::pair<double, double> getReserves(const Pool& pool, const std::string& tokenIn) {
    if (pool.token0 == tokenIn) {
        return {pool.reserve0, pool.reserve1};
    }
    return {pool.reserve1, pool.reserve0};
}
```

- [ ] **Step 3: Update main.cpp to build graph**

Add after pool loading:

```cpp
#include "graph.h"
// ...
auto graph = buildGraph(pools);
std::cout << "WETH neighbors: " << graph[WETH].size() << std::endl;
```

- [ ] **Step 4: Build and run**

```bash
cd part1/build && cmake .. && make && ./dex_arbitrage
```

Expected: "Graph: ~X tokens, ~7700 edges" and "WETH neighbors: ~5800"

- [ ] **Step 5: Commit**

```bash
git add part1/include/graph.h part1/src/graph.cpp part1/src/main.cpp
git commit -m "feat(part1): build token adjacency graph from filtered pools"
```

---

### Task 4: AMM Swap Math

**Files:**
- Create: `part1/include/amm.h`
- Create: `part1/src/amm.cpp`

- [ ] **Step 1: Create amm.h**

```cpp
#pragma once
#include "pool.h"
#include <string>

// Uniswap V2 swap: amountOut = (997 * amountIn * reserveOut) / (1000 * reserveIn + 997 * amountIn)
double getAmountOut(double amountIn, double reserveIn, double reserveOut);

// Simulate a full cycle: returns final amount after all swaps
// tokens = [WETH, X, Y, WETH], pools = [pool0, pool1, pool2]
double simulateCycle(double amountIn,
                     const std::vector<std::string>& tokens,
                     const std::vector<const Pool*>& pools);
```

- [ ] **Step 2: Create amm.cpp**

```cpp
#include "amm.h"
#include "graph.h"

double getAmountOut(double amountIn, double reserveIn, double reserveOut) {
    if (amountIn <= 0 || reserveIn <= 0 || reserveOut <= 0) return 0;
    double amountInWithFee = amountIn * 997.0;
    double numerator = amountInWithFee * reserveOut;
    double denominator = reserveIn * 1000.0 + amountInWithFee;
    return numerator / denominator;
}

double simulateCycle(double amountIn,
                     const std::vector<std::string>& tokens,
                     const std::vector<const Pool*>& pools) {
    double amount = amountIn;
    for (size_t i = 0; i < pools.size(); i++) {
        auto [resIn, resOut] = getReserves(*pools[i], tokens[i]);
        amount = getAmountOut(amount, resIn, resOut);
        if (amount <= 0) return 0;
    }
    return amount;
}
```

- [ ] **Step 3: Quick sanity test in main.cpp**

Add a temporary test after graph construction:

```cpp
#include "amm.h"
// ...
// Sanity check: swap 1.0 through a known pool
double out = getAmountOut(1.0, 1000.0, 2000.0);
std::cout << "AMM test: 1.0 in (1000/2000 pool) -> " << out << " out" << std::endl;
// Expected: ~1.99 (fee reduces it from 2.0)
```

- [ ] **Step 4: Build and verify**

```bash
cd part1/build && cmake .. && make && ./dex_arbitrage
```

Expected: "AMM test: 1.0 in (1000/2000 pool) -> 1.99... out"

- [ ] **Step 5: Commit**

```bash
git add part1/include/amm.h part1/src/amm.cpp part1/src/main.cpp
git commit -m "feat(part1): implement Uniswap V2 AMM swap formula and cycle simulation"
```

---

### Task 5: Cycle Enumeration & Profit Ranking

**Files:**
- Create: `part1/include/arbitrage.h`
- Create: `part1/src/arbitrage.cpp`
- Modify: `part1/src/main.cpp`

- [ ] **Step 1: Create arbitrage.h**

```cpp
#pragma once
#include "pool.h"
#include "graph.h"
#include <vector>

// Find all profitable 3-hop cycles starting/ending at WETH
std::vector<Cycle> findArbitrageCycles(const AdjacencyList& graph);

// Optimize trade size for a cycle using binary search
void optimizeTradeSize(Cycle& cycle);

// Rank cycles by profit descending, return top N
std::vector<Cycle> rankCycles(std::vector<Cycle>& cycles, size_t topN = 10);
```

- [ ] **Step 2: Create arbitrage.cpp**

```cpp
#include "arbitrage.h"
#include "amm.h"
#include <algorithm>
#include <iostream>
#include <unordered_set>

std::vector<Cycle> findArbitrageCycles(const AdjacencyList& graph) {
    std::vector<Cycle> profitable;

    auto wethIt = graph.find(WETH);
    if (wethIt == graph.end()) return profitable;

    const auto& wethPools = wethIt->second;

    // Build set of tokens that have a direct pool to WETH, mapped to their pools
    std::unordered_map<std::string, std::vector<const Pool*>> wethNeighbors;
    for (const auto* pool : wethPools) {
        std::string neighbor = otherToken(*pool, WETH);
        wethNeighbors[neighbor].push_back(pool);
    }

    std::cout << "WETH neighbors: " << wethNeighbors.size() << std::endl;

    int candidateCount = 0;
    int profitableCount = 0;

    // Enumerate 3-hop: WETH -> X -> Y -> WETH
    for (const auto& [tokenX, wethToXPools] : wethNeighbors) {
        auto xIt = graph.find(tokenX);
        if (xIt == graph.end()) continue;

        for (const auto* xToYPool : xIt->second) {
            std::string tokenY = otherToken(*xToYPool, tokenX);
            if (tokenY == WETH || tokenY == tokenX) continue;

            // Check if Y connects back to WETH
            auto yToWethIt = wethNeighbors.find(tokenY);
            if (yToWethIt == wethNeighbors.end()) continue;

            // Try all pool combinations for this cycle
            for (const auto* wethToXPool : wethToXPools) {
                for (const auto* yToWethPool : yToWethIt->second) {
                    // Avoid reusing the same pool
                    if (wethToXPool->id == xToYPool->id ||
                        xToYPool->id == yToWethPool->id ||
                        wethToXPool->id == yToWethPool->id) continue;

                    candidateCount++;

                    std::vector<std::string> tokens = {WETH, tokenX, tokenY, WETH};
                    std::vector<const Pool*> pools = {wethToXPool, xToYPool, yToWethPool};

                    double out = simulateCycle(1.0, tokens, pools);
                    if (out > 1.0) {
                        Cycle cycle;
                        cycle.tokens = tokens;
                        cycle.pools = pools;
                        cycle.profit = out - 1.0;
                        cycle.profitRatio = out;
                        profitable.push_back(cycle);
                        profitableCount++;
                    }
                }
            }
        }
    }

    std::cout << "Candidates: " << candidateCount
              << ", Profitable (1 ETH): " << profitableCount << std::endl;
    return profitable;
}

void optimizeTradeSize(Cycle& cycle) {
    // Binary search for optimal input amount
    double lo = 0.001;

    // Upper bound: half the smallest reserve on the input side
    double maxReserve = 1e18;
    for (size_t i = 0; i < cycle.pools.size(); i++) {
        auto [resIn, resOut] = getReserves(*cycle.pools[i], cycle.tokens[i]);
        maxReserve = std::min(maxReserve, resIn * 0.5);
    }
    double hi = maxReserve;

    double bestInput = lo;
    double bestProfit = 0;

    // Binary search: find the input where marginal profit is zero
    // Profit(x) = simulateCycle(x) - x, which is concave
    // Use ternary search on the concave profit function
    for (int iter = 0; iter < 100 && (hi - lo) > 0.0001; iter++) {
        double m1 = lo + (hi - lo) / 3.0;
        double m2 = hi - (hi - lo) / 3.0;

        double p1 = simulateCycle(m1, cycle.tokens, cycle.pools) - m1;
        double p2 = simulateCycle(m2, cycle.tokens, cycle.pools) - m2;

        if (p1 < p2) {
            lo = m1;
        } else {
            hi = m2;
        }
    }

    bestInput = (lo + hi) / 2.0;
    double out = simulateCycle(bestInput, cycle.tokens, cycle.pools);
    bestProfit = out - bestInput;

    cycle.optimalInput = bestInput;
    cycle.expectedOutput = out;
    cycle.profit = bestProfit;
    cycle.profitRatio = out / bestInput;
}

std::vector<Cycle> rankCycles(std::vector<Cycle>& cycles, size_t topN) {
    // Optimize trade size for each
    for (auto& c : cycles) {
        optimizeTradeSize(c);
    }

    // Sort by profit descending
    std::sort(cycles.begin(), cycles.end(),
              [](const Cycle& a, const Cycle& b) { return a.profit > b.profit; });

    if (cycles.size() > topN) {
        cycles.resize(topN);
    }
    return cycles;
}
```

- [ ] **Step 3: Update main.cpp to run detection and ranking**

```cpp
#include <iostream>
#include <iomanip>
#include "pool.h"
#include "pool_parser.h"
#include "graph.h"
#include "amm.h"
#include "arbitrage.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;

    auto pools = loadPools(dataPath);
    if (pools.empty()) return 1;

    auto graph = buildGraph(pools);

    auto profitable = findArbitrageCycles(graph);
    auto top10 = rankCycles(profitable, 10);

    std::cout << "\n=== Top 10 Arbitrage Opportunities ===" << std::endl;
    std::cout << std::fixed << std::setprecision(6);
    for (size_t i = 0; i < top10.size(); i++) {
        const auto& c = top10[i];
        std::cout << "\n#" << (i + 1) << ":" << std::endl;
        std::cout << "  Path: ";
        for (size_t j = 0; j < c.tokens.size(); j++) {
            if (j > 0) std::cout << " -> ";
            std::cout << c.tokens[j].substr(0, 10) << "...";
        }
        std::cout << std::endl;
        std::cout << "  Pools: ";
        for (const auto* p : c.pools) {
            std::cout << p->id.substr(0, 10) << "... ";
        }
        std::cout << std::endl;
        std::cout << "  Optimal input: " << c.optimalInput << " ETH" << std::endl;
        std::cout << "  Expected output: " << c.expectedOutput << " ETH" << std::endl;
        std::cout << "  Profit: " << c.profit << " ETH" << std::endl;
        std::cout << "  Ratio: " << c.profitRatio << "x" << std::endl;
    }

    return 0;
}
```

- [ ] **Step 4: Build and run**

```bash
cd part1/build && cmake .. && make && ./dex_arbitrage
```

Expected: Prints top-10 profitable cycles with profit > 0

- [ ] **Step 5: Commit**

```bash
git add part1/include/arbitrage.h part1/src/arbitrage.cpp part1/src/main.cpp
git commit -m "feat(part1): implement 3-hop cycle enumeration and profit ranking"
```

---

### Task 6: JSON Output

**Files:**
- Modify: `part1/src/main.cpp`

- [ ] **Step 1: Add JSON output after ranking**

Add to the end of main(), after printing to console:

```cpp
#include <nlohmann/json.hpp>
#include <fstream>
// ...

// Write JSON output
json output;
output["cycles"] = json::array();
for (size_t i = 0; i < top10.size(); i++) {
    const auto& c = top10[i];
    json entry;
    entry["rank"] = i + 1;
    entry["path"] = c.tokens;
    json poolIds = json::array();
    for (const auto* p : c.pools) poolIds.push_back(p->id);
    entry["pools"] = poolIds;
    entry["optimal_input_eth"] = c.optimalInput;
    entry["expected_output_eth"] = c.expectedOutput;
    entry["profit_eth"] = c.profit;
    entry["profit_ratio"] = c.profitRatio;
    output["cycles"].push_back(entry);
}

std::string outPath = "top10_cycles.json";
std::ofstream outFile(outPath);
outFile << output.dump(2) << std::endl;
std::cout << "\nResults written to " << outPath << std::endl;
```

- [ ] **Step 2: Build and run**

```bash
cd part1/build && cmake .. && make && ./dex_arbitrage
cat top10_cycles.json
```

Expected: Valid JSON with cycle data

- [ ] **Step 3: Commit**

```bash
git add part1/src/main.cpp
git commit -m "feat(part1): add JSON output for top-10 cycles"
```

---

## Chunk 2: Part 2 — Solidity On-Chain Validation

### Task 7: Foundry Project Setup

**Files:**
- Create: `part2/foundry.toml`
- Create: `part2/src/ArbitrageValidator.sol`

- [ ] **Step 1: Install Foundry**

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

Expected: `forge --version` shows Foundry installed

- [ ] **Step 2: Initialize Foundry project**

```bash
cd part2
forge init --no-commit --no-git .
```

This creates `foundry.toml`, `src/`, `test/`, `script/` directories.

- [ ] **Step 3: Create foundry.toml**

```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
solc_version = "0.8.24"

[rpc_endpoints]
mainnet = "${ETH_RPC_URL}"
```

- [ ] **Step 4: Commit**

```bash
git add part2/
git commit -m "feat(part2): scaffold Foundry project"
```

---

### Task 8: ArbitrageValidator Contract

**Files:**
- Create: `part2/src/ArbitrageValidator.sol`

- [ ] **Step 1: Create the validator contract**

```solidity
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
```

- [ ] **Step 2: Compile**

```bash
cd part2 && forge build
```

Expected: Compilation successful

- [ ] **Step 3: Commit**

```bash
git add part2/src/ArbitrageValidator.sol
git commit -m "feat(part2): implement ArbitrageValidator contract"
```

---

### Task 9: Foundry Tests

**Files:**
- Create: `part2/test/ArbitrageValidator.t.sol`

- [ ] **Step 1: Create test file**

```solidity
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
        // This test requires a fork to call real pools
        string memory rpcUrl = vm.envOr("ETH_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) return;

        vm.createSelectFork(rpcUrl);

        // Single hop WETH->USDC with minOut set impossibly high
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
```

- [ ] **Step 2: Run tests**

```bash
cd part2 && forge test -v
```

Expected: All 3 tests pass

- [ ] **Step 3: Commit**

```bash
git add part2/test/ArbitrageValidator.t.sol
git commit -m "test(part2): add ArbitrageValidator unit tests"
```

---

### Task 10: Mainnet Fork Test

**Files:**
- Modify: `part2/test/ArbitrageValidator.t.sol`

- [ ] **Step 1: Add fork test using a known Uniswap V2 pool**

Append to the test contract:

```solidity
function test_ValidateCycleOnFork() public {
    // Fork mainnet - use a public RPC or set ETH_RPC_URL
    // This test only runs if ETH_RPC_URL is set
    string memory rpcUrl = vm.envOr("ETH_RPC_URL", string(""));
    if (bytes(rpcUrl).length == 0) return;

    vm.createSelectFork(rpcUrl);

    // WETH/USDC pool (a well-known Uniswap V2 pair)
    // This is a single-hop validation test, not a full arb cycle
    address weth = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address usdc = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address wethUsdcPool = 0xB4e16d0168e52d35CaCD2c6185b44281Ec28C9Dc;

    address[] memory tokens = new address[](2);
    tokens[0] = weth;
    tokens[1] = usdc;
    address[] memory pools = new address[](1);
    pools[0] = wethUsdcPool;

    // Validate a single swap (1 ETH -> USDC), minOut = 0 (just check it runs)
    uint256 result = validator.validateCycle(tokens, pools, 1 ether, 0);
    assertGt(result, 0, "Should return non-zero USDC");
    console.log("1 ETH -> USDC:", result);
}

function test_ValidateFullCycleOnFork() public {
    string memory rpcUrl = vm.envOr("ETH_RPC_URL", string(""));
    if (bytes(rpcUrl).length == 0) return;

    vm.createSelectFork(rpcUrl);

    // 3-hop cycle: WETH -> USDC -> USDT -> WETH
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

    // minOut = 0, just validate the cycle executes end-to-end
    uint256 result = validator.validateCycle(tokens, pools, 1 ether, 0);
    assertGt(result, 0, "Should complete full 3-hop cycle");
    console.log("3-hop cycle output (wei):", result);
    console.log("Profitable:", result > 1 ether);
}
```

- [ ] **Step 2: Run fork test (requires ETH_RPC_URL)**

```bash
cd part2 && ETH_RPC_URL=https://eth.llamarpc.com forge test -v --match-test test_ValidateCycleOnFork
```

Expected: Passes, shows USDC output amount

- [ ] **Step 3: Commit**

```bash
git add part2/test/ArbitrageValidator.t.sol
git commit -m "test(part2): add mainnet fork integration test"
```

---

### Task 11: Validation Script

**Files:**
- Create: `part2/script/ValidateCycle.s.sol`

- [ ] **Step 1: Create the validation script**

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/ArbitrageValidator.sol";

contract ValidateCycleScript is Script {
    function run() external {
        ArbitrageValidator validator = new ArbitrageValidator();

        // Example: validate a 3-hop cycle
        // In production, these would be read from the Part 1 JSON output
        // For now, hardcode a sample cycle for demonstration

        // This script is meant to be run with:
        //   forge script script/ValidateCycle.s.sol --fork-url $ETH_RPC_URL -vvvv

        console.log("=== Arbitrage Cycle Validator ===");
        console.log("Deploy validator at:", address(validator));

        // Cycles would be populated from Part 1 output
        // Example structure (addresses must be replaced with real results):
        //
        // address[] memory tokens = new address[](4);
        // tokens[0] = WETH;
        // tokens[1] = TOKEN_X;
        // tokens[2] = TOKEN_Y;
        // tokens[3] = WETH;
        //
        // address[] memory pools = new address[](3);
        // pools[0] = POOL_WETH_X;
        // pools[1] = POOL_X_Y;
        // pools[2] = POOL_Y_WETH;
        //
        // uint256 amountIn = OPTIMAL_INPUT_WEI;
        // uint256 minOut = amountIn; // profitable if output > input
        //
        // try validator.validateCycle(tokens, pools, amountIn, minOut) returns (uint256 result) {
        //     console.log("Profitable! Output:", result);
        // } catch {
        //     console.log("Not profitable at current reserves");
        // }

        console.log("Script ready. Populate with Part 1 results to validate.");
    }
}
```

- [ ] **Step 2: Build**

```bash
cd part2 && forge build
```

Expected: Compilation successful

- [ ] **Step 3: Commit**

```bash
git add part2/script/ValidateCycle.s.sol
git commit -m "feat(part2): add validation script for cycle submission"
```

---

## Chunk 3: Report & Final Cleanup

### Task 12: Write Report

**Files:**
- Create: `docs/report.md`

- [ ] **Step 1: Create the report**

The report should document (to be written after Part 1 runs and produces results):

```markdown
# DEX Arbitrage Mini Challenge — Report

## Graph Construction
- Loaded 38,141 Uniswap V2 pools from v2pools.json
- Filtered to ~7,700 pools with reserveETH >= 0.1 ETH
- Built adjacency list mapping each token to its pools
- WETH identified as hub token (83% of pools)

## Cycle Detection Logic
- WETH-hub enumeration: start and end all cycles at WETH
- 3-hop cycles: WETH → X → Y → WETH
- For each WETH neighbor X, enumerate X's neighbors Y, check if Y connects back to WETH
- Simulate each cycle using Uniswap V2 AMM formula with 0.3% fee per hop

## Ranking Metric
- Initial screening with 1 ETH input to identify profitable cycles
- Ternary search for optimal trade size maximizing absolute profit (ETH)
- Ranked by maximum absolute profit descending
- Top 10 reported with optimal input, expected output, profit, and ratio

## On-Chain Validation (Part 2)
- Solidity contract fetches live reserves via getReserves()
- Recomputes swap using integer math matching Uniswap V2
- Reverts if final output < minOut (not profitable)
- Validated via Foundry script with mainnet fork

## AI Tools Used
- **Claude Code (Claude Opus 4.6):** Used for design, implementation planning,
  code generation, and debugging throughout the challenge.
  - Designed the WETH-hub enumeration approach after analyzing the dataset
  - Generated all C++ and Solidity code
  - Identified that 2-hop cycles don't exist in this dataset (no duplicate pairs)
  - Helped optimize the ternary search for trade sizing

## Results
[To be populated after running Part 1]
```

- [ ] **Step 2: Commit**

```bash
git add docs/report.md
git commit -m "docs: add challenge report"
```

---

### Task 13: Populate Validation Script with Real Results

**Files:**
- Modify: `part2/script/ValidateCycle.s.sol`

- [ ] **Step 1: After Part 1 produces `top10_cycles.json`, update the validation script**

Update `ValidateCycle.s.sol` to hardcode the top 3-5 cycles from the Part 1 JSON output. For each cycle, add a `validateCycle` call with the actual token addresses, pool addresses, `amountIn` in wei (`optimal_input_eth * 1e18`), and `minOut = amountIn` (profitable means output > input). Wrap each call in try/catch to report which cycles are still profitable.

- [ ] **Step 2: Run the validation script**

```bash
cd part2 && forge script script/ValidateCycle.s.sol --fork-url https://eth.llamarpc.com -vvvv
```

Expected: Some cycles validated, some may revert (stale data vs live reserves)

- [ ] **Step 3: Update report with results**

Add actual cycle data and validation outcomes to `docs/report.md`.

- [ ] **Step 4: Commit**

```bash
git add part2/script/ValidateCycle.s.sol docs/report.md
git commit -m "feat: populate validation script with Part 1 results and update report"
```

---

### Task 14: Final Git Cleanup

- [ ] **Step 1: Add .gitignore**

```
part1/build/
part2/out/
part2/cache/
part2/lib/
.DS_Store
~$*
*.o
```

- [ ] **Step 2: Final commit**

```bash
git add .gitignore
git commit -m "chore: add .gitignore"
```
