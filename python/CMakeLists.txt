cmake_minimum_required(VERSION 3.16)

# ===========================================================================
# layout-core 的 Python 绑定（pybind11），用于 AT 自动化测试
#
# 独立于 src/ 主构建：消费的是“已安装”的 layout-core 包，和外部用户一样
# 用 find_package(layout-core) + layout-core::xxx，因此也必须先跑 ./compile.sh。
#
#   ./compile.sh --python
#   # 等价于：
#   cmake -S python -B build-python \
#       -DCMAKE_PREFIX_PATH=<prefix> \
#       -Dlayout-core_DIR=<prefix>/lib/cmake/layout-core \
#       -Dpybind11_DIR=$(python3 -m pybind11 --cmakedir)
#   cmake --build build-python -j3
#   cmake --install build-python --prefix <prefix>                  # 安装到 <prefix>/python/
#   PYTHONPATH=<prefix>/python python3 -m pytest -q smoke_test       # 冒烟测试
#
# 产物：<prefix>/python/layout_core*.so（import layout_core）
# ===========================================================================

project(layout-core-python LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 14)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

include("/home/hz/toolchain/cmake/toolchain.cmake")

find_package(layout-core REQUIRED COMPONENTS utils data db-io io)
find_package(pybind11 CONFIG REQUIRED)

pybind11_add_module(layout_core
    layout_core.cpp
    module.cpp
)

target_link_libraries(layout_core PRIVATE
    layout-core::db-io
    layout-core::io
)

# io 只做格式注册（静态初始化），绑定层不直接引用其符号，
# 需要 --no-as-needed 防止链接器把它丢掉。
target_link_options(layout_core PRIVATE "-Wl,--no-as-needed")

# 安装到 <prefix>/python；运行期依赖 <prefix>/lib 与 toolchain/Qt 的库，
# 用 $ORIGIN/../lib + 链接路径自动写入 RPATH，否则 import 时找不到 libutils 等。
set_target_properties(layout_core PROPERTIES
    INSTALL_RPATH "$ORIGIN/../lib"
    INSTALL_RPATH_USE_LINK_PATH TRUE)

install(TARGETS layout_core
    LIBRARY DESTINATION python
    RUNTIME DESTINATION python)
