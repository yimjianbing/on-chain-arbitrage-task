#pragma once
#include <string>
#include <vector>

struct Pool {
    std::string id;          // pool address
    std::string token0;      // token0 address
    std::string token1;      // token1 address
    double reserve0;         // human-readable reserve
    double reserve1;         // human-readable reserve
    double reserveETH;
};

struct Cycle {
    std::vector<std::string> tokens;  // e.g., [WETH, X, Y, WETH]
    std::vector<const Pool*> pools;   // pools used at each hop
    double optimalInput;     // optimal trade size in ETH
    double expectedOutput;   // output in ETH
    double profit;           // expectedOutput - optimalInput
    double profitRatio;      // expectedOutput / optimalInput
};

const std::string WETH = "0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2";
