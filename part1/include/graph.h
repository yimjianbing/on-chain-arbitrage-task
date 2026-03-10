#pragma once
#include "pool.h"
#include <unordered_map>
#include <vector>
#include <string>

using AdjacencyList = std::unordered_map<std::string, std::vector<const Pool*>>;

AdjacencyList buildGraph(const std::vector<Pool>& pools);
std::string otherToken(const Pool& pool, const std::string& token);
std::pair<double, double> getReserves(const Pool& pool, const std::string& tokenIn);
