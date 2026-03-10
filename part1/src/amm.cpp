#include "amm.h"
#include "graph.h"

double getAmountOut(double amountIn, double reserveIn, double reserveOut) {
    if (amountIn <= 0 || reserveIn <= 0 || reserveOut <= 0) return 0;
    double amountInWithFee = amountIn * 997.0;
    double numerator = amountInWithFee * reserveOut;
    double denominator = reserveIn * 1000.0 + amountInWithFee;
    return numerator / denominator;
}

double simulateCycle(double amountIn,
                     const std::vector<std::string>& tokens,
                     const std::vector<const Pool*>& pools) {
    double amount = amountIn;
    for (size_t i = 0; i < pools.size(); i++) {
        auto [resIn, resOut] = getReserves(*pools[i], tokens[i]);
        amount = getAmountOut(amount, resIn, resOut);
        if (amount <= 0) return 0;
    }
    return amount;
}
