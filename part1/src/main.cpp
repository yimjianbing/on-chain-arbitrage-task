#include <iostream>
#include "pool.h"
#include "pool_parser.h"
#include "graph.h"
#include "amm.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;

    auto pools = loadPools(dataPath);
    if (pools.empty()) {
        std::cerr << "No pools loaded." << std::endl;
        return 1;
    }

    auto graph = buildGraph(pools);
    std::cout << "WETH neighbors: " << graph[WETH].size() << std::endl;

    // AMM sanity test
    double out = getAmountOut(1.0, 1000.0, 2000.0);
    std::cout << "AMM test: 1.0 in (1000/2000 pool) -> " << out << " out" << std::endl;

    return 0;
}
