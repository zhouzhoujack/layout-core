// ===========================================================================
// layout-core Python 绑定的函数声明
//
// 实现在 module.cpp，注册（PYBIND11_MODULE）在 layout_core.cpp。
// 新增函数：这里加声明 -> module.cpp 写实现 -> layout_core.cpp 加一行 m.def。
// ===========================================================================
#pragma once

#include <pybind11/pybind11.h>

#include <string>

namespace layout_core_detail
{

void write_sample (const std::string &path);

pybind11::dict layout_info (const std::string &path);

void convert (const std::string &src, const std::string &dst);

pybind11::dict shape_counts (const std::string &path, const std::string &cell_name);

}  // namespace layout_core_detail
