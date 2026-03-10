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
