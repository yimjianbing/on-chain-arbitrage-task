#include <iostream>
#include <iomanip>
#include <fstream>
#include <nlohmann/json.hpp>
#include "pool.h"
#include "pool_parser.h"
#include "graph.h"
#include "amm.h"
#include "arbitrage.h"

using json = nlohmann::json;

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

    return 0;
}
