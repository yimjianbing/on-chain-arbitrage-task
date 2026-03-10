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

    std::unordered_map<std::string, std::vector<const Pool*>> wethNeighbors;
    for (const auto* pool : wethPools) {
        std::string neighbor = otherToken(*pool, WETH);
        wethNeighbors[neighbor].push_back(pool);
    }

    std::cout << "WETH neighbors: " << wethNeighbors.size() << std::endl;

    int candidateCount = 0;
    int profitableCount = 0;

    for (const auto& [tokenX, wethToXPools] : wethNeighbors) {
        auto xIt = graph.find(tokenX);
        if (xIt == graph.end()) continue;

        for (const auto* xToYPool : xIt->second) {
            std::string tokenY = otherToken(*xToYPool, tokenX);
            if (tokenY == WETH || tokenY == tokenX) continue;

            auto yToWethIt = wethNeighbors.find(tokenY);
            if (yToWethIt == wethNeighbors.end()) continue;

            for (const auto* wethToXPool : wethToXPools) {
                for (const auto* yToWethPool : yToWethIt->second) {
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
    double lo = 0.001;
    double maxReserve = 1e18;
    for (size_t i = 0; i < cycle.pools.size(); i++) {
        auto [resIn, resOut] = getReserves(*cycle.pools[i], cycle.tokens[i]);
        maxReserve = std::min(maxReserve, resIn * 0.5);
    }
    double hi = maxReserve;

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

    double bestInput = (lo + hi) / 2.0;
    double out = simulateCycle(bestInput, cycle.tokens, cycle.pools);

    cycle.optimalInput = bestInput;
    cycle.expectedOutput = out;
    cycle.profit = out - bestInput;
    cycle.profitRatio = out / bestInput;
}

std::vector<Cycle> rankCycles(std::vector<Cycle>& cycles, size_t topN) {
    for (auto& c : cycles) {
        optimizeTradeSize(c);
    }

    std::sort(cycles.begin(), cycles.end(),
              [](const Cycle& a, const Cycle& b) { return a.profit > b.profit; });

    if (cycles.size() > topN) {
        cycles.resize(topN);
    }
    return cycles;
}
