#pragma once
#include "pool.h"
#include <vector>
#include <string>

std::vector<Pool> loadPools(const std::string& filePath, double minReserveETH = 0.1);
