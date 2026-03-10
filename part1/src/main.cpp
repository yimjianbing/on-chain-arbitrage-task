#include <iostream>
#include "pool.h"
#include "pool_parser.h"
#include "graph.h"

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

    return 0;
}
