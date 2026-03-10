#pragma once
#include "pool.h"
#include <string>

double getAmountOut(double amountIn, double reserveIn, double reserveOut);
double simulateCycle(double amountIn,
                     const std::vector<std::string>& tokens,
                     const std::vector<const Pool*>& pools);
