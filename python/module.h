// ===========================================================================
// layout-core Python 绑定的函数声明
//
// 实现在 module.cpp，注册（PYBIND11_MODULE）在 layout_core.cpp。
// 新增函数：这里加声明 -> module.cpp 写实现 -> layout_core.cpp 加一行 m.def。
// ===========================================================================
#pragma once

#include <pybind11/pybind11.h>

#include <memory>
#include <string>

#include "geoLayout.h"

namespace layout_core_detail
{

// ---------------------------------------------------------------------------
// 已读入的版图句柄（Python 侧：layout_core.Layout）
//
// 持有真正的 geo::Layout，因此读入后可反复查询，而不像 layout_info 那样
// 读完即丢。属性均为只读：dbu / cells / layers / cell_names / layer_info。
// ---------------------------------------------------------------------------
class PyLayout
{
public:
  explicit PyLayout (const std::string &path);

  const std::string &path () const { return m_path; }
  double dbu () const { return m_layout.dbu (); }
  unsigned int cells () const { return m_layout.cells (); }
  unsigned int layers () const { return m_layout.layers (); }

  pybind11::list cell_names () const;
  pybind11::list layer_info () const;

private:
  std::string m_path;
  geo::Layout m_layout;
};

// 读入版图并返回 PyLayout（用 unique_ptr 返回，避免深拷贝整个 Layout）
std::unique_ptr<PyLayout> read_layout (const std::string &path);

void write_sample (const std::string &path);

pybind11::dict layout_info (const std::string &path);

void convert (const std::string &src, const std::string &dst);

pybind11::dict shape_counts (const std::string &path, const std::string &cell_name);

}  // namespace layout_core_detail
