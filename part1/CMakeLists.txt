cmake_minimum_required(VERSION 3.16)
project(dex_arbitrage CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(nlohmann_json REQUIRED)

add_executable(dex_arbitrage
    src/main.cpp
    src/pool_parser.cpp
    src/graph.cpp
    src/amm.cpp
    src/arbitrage.cpp
)

target_include_directories(dex_arbitrage PRIVATE include)
target_link_libraries(dex_arbitrage PRIVATE nlohmann_json::nlohmann_json)
