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
