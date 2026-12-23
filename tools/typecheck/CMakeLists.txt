cmake_minimum_required(VERSION 3.16)
project(antcheck CXX)
set(CMAKE_CXX_STANDARD 17)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()
# LUAU = path to a directory holding Luau's Analysis, Ast, Common, ... folders
set(LUAU "" CACHE PATH "Luau source root")
file(GLOB SRC
  ${LUAU}/Common/src/*.cpp ${LUAU}/Ast/src/*.cpp ${LUAU}/VM/src/*.cpp
  ${LUAU}/Compiler/src/*.cpp ${LUAU}/Config/src/*.cpp ${LUAU}/Analysis/src/*.cpp)
add_executable(antcheck main.cpp ${SRC})
target_compile_definitions(antcheck PRIVATE LUAI_MAXCSTACK=1000000 LUA_VECTOR_SIZE=3)
target_compile_options(antcheck PRIVATE -w -fno-math-errno)
target_include_directories(antcheck PRIVATE
  ${LUAU}/Common/include ${LUAU}/Ast/include ${LUAU}/VM/include ${LUAU}/VM/src
  ${LUAU}/Compiler/include ${LUAU}/Config/include ${LUAU}/Analysis/include)
