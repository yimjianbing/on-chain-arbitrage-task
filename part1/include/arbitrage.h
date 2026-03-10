#pragma once
#include "pool.h"
#include "graph.h"
#include <vector>

std::vector<Cycle> findArbitrageCycles(const AdjacencyList& graph);
void optimizeTradeSize(Cycle& cycle);
std::vector<Cycle> rankCycles(std::vector<Cycle>& cycles, size_t topN = 10);
