#include <iostream>
#include <iomanip>
#include "pool.h"
#include "pool_parser.h"
#include "graph.h"
#include "amm.h"
#include "arbitrage.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;
    std::cout << "=======================" << std::endl;

    // Load pools
    auto pools = loadPools(dataPath);
    if (pools.empty()) {
        std::cerr << "No pools loaded." << std::endl;
        return 1;
    }

    // Build graph
    auto graph = buildGraph(pools);

    // AMM sanity test
    double out = getAmountOut(1.0, 1000.0, 2000.0);
    std::cout << "AMM test: 1.0 in (1000/2000 pool) -> " << out << " out" << std::endl;

    // Find arbitrage cycles
    std::cout << "\nSearching for arbitrage cycles..." << std::endl;
    auto cycles = findArbitrageCycles(graph);

    if (cycles.empty()) {
        std::cout << "No profitable cycles found." << std::endl;
        return 0;
    }

    // Optimize and rank
    std::cout << "Optimizing trade sizes for " << cycles.size() << " cycles..." << std::endl;
    auto top10 = rankCycles(cycles, 10);

    // Display results
    std::cout << "\n========== TOP " << top10.size() << " ARBITRAGE CYCLES ==========" << std::endl;
    for (size_t i = 0; i < top10.size(); i++) {
        const auto& c = top10[i];
        std::cout << "\n--- Cycle #" << (i + 1) << " ---" << std::endl;
        std::cout << "Path: ";
        for (size_t j = 0; j < c.tokens.size(); j++) {
            if (j > 0) std::cout << " -> ";
            std::cout << c.tokens[j].substr(0, 10) << "...";
        }
        std::cout << std::endl;
        std::cout << "Pools: ";
        for (size_t j = 0; j < c.pools.size(); j++) {
            if (j > 0) std::cout << " -> ";
            std::cout << c.pools[j]->id.substr(0, 10) << "...";
        }
        std::cout << std::endl;
        std::cout << std::fixed << std::setprecision(6);
        std::cout << "Optimal Input: " << c.optimalInput << " ETH" << std::endl;
        std::cout << "Expected Output: " << c.expectedOutput << " ETH" << std::endl;
        std::cout << "Profit: " << c.profit << " ETH" << std::endl;
        std::cout << "Profit Ratio: " << c.profitRatio << "x" << std::endl;
    }

    return 0;
}
