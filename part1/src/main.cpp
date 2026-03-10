#include <iostream>
#include "pool.h"

int main(int argc, char* argv[]) {
    std::string dataPath = (argc > 1) ? argv[1] : "../v2pools.json";
    std::cout << "DEX Arbitrage Detector" << std::endl;
    std::cout << "Data: " << dataPath << std::endl;
    return 0;
}
