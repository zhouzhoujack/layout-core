// ===========================================================================
// layout-core Python 绑定（pybind11），供 AT 脚本调用。
//
// 设计原则：
//   * 只暴露“拿路径 + 简单类型进、简单类型（dict/list）出”的函数，
//     Python 侧不需要理解 C++ 对象生命周期；
//   * 每个函数都是 demo/demoCase.cpp 里已验证过的调用序列的薄封装。
//
// 新增函数：module.h 加声明 -> 本文件写实现 -> layout_core.cpp 里加 m.def。
// ===========================================================================

#include <pybind11/pybind11.h>
#include <pybind11/stl.h>

#include <string>

#include "module.h"

#include "geoBox.h"
#include "geoCell.h"
#include "geoLayerProperties.h"
#include "geoLayout.h"
#include "geoLoadLayoutOptions.h"
#include "geoReader.h"
#include "geoSaveLayoutOptions.h"
#include "geoShapes.h"
#include "geoWriter.h"
#include "detail/utilsException.h"
#include "utilsStream.h"

namespace py = pybind11;

namespace layout_core_detail
{

// ---------------------------------------------------------------------------
// PyLayout：持有读入后的 geo::Layout
// ---------------------------------------------------------------------------
PyLayout::PyLayout (const std::string &path)
  : m_path (path)
{
  geo::InputStream stream (path);
  geo::Reader reader (stream);
  geo::LoadLayoutOptions options;
  reader.read (m_layout, options);
}

py::list PyLayout::cell_names () const
{
  py::list names;
  for (geo::cell_index_type c = 0; c < m_layout.cells (); ++c) {
    names.append (std::string (m_layout.cell_name (c)));
  }
  return names;
}

py::list PyLayout::layer_info () const
{
  py::list info;
  for (unsigned int l = 0; l < m_layout.layers (); ++l) {
    info.append (m_layout.get_properties (l).to_string ());
  }
  return info;
}

std::unique_ptr<PyLayout> read_layout (const std::string &path)
{
  return std::unique_ptr<PyLayout> (new PyLayout (path));
}

// ---------------------------------------------------------------------------
// 写出示例版图：1/0 两个方块，2/0 一个方块（同 demo/demoCase.cpp 第 1 步）
// ---------------------------------------------------------------------------
void write_sample (const std::string &path)
{
  geo::Layout layout;
  layout.dbu (0.001);

  geo::cell_index_type top = layout.add_cell ("TOP");

  const unsigned int layer1 = layout.insert_layer (geo::LayerProperties (1, 0));
  const unsigned int layer2 = layout.insert_layer (geo::LayerProperties (2, 0));

  layout.cell (top).shapes (layer1).insert (geo::Box (0, 0, 100, 100));
  layout.cell (top).shapes (layer1).insert (geo::Box (200, 0, 300, 100));
  layout.cell (top).shapes (layer2).insert (geo::Box (1000, 1000, 1100, 1100));

  geo::SaveLayoutOptions options;
  options.set_format_from_filename (path);

  geo::OutputStream stream (path, geo::OutputStream::OM_Plain);
  geo::Writer writer (options);
  writer.write (layout, stream);
}

// ---------------------------------------------------------------------------
// 读入版图并返回基本信息（同 demo/demoCase.cpp 第 3 步）
//
//   { "path": str, "cells": int, "layers": int, "dbu": float,
//     "top": str|None, "top_cell_index": int|None, "layer_info": [str] }
// ---------------------------------------------------------------------------
py::dict layout_info (const std::string &path)
{
  geo::InputStream stream (path);
  geo::Reader reader (stream);

  geo::Layout layout;
  geo::LoadLayoutOptions options;
  reader.read (layout, options);

  py::dict info;
  info ["path"] = path;
  info ["cells"] = layout.cells ();
  info ["layers"] = layout.layers ();
  info ["dbu"] = layout.dbu ();

  std::pair<bool, geo::cell_index_type> top = layout.cell_by_name ("TOP");
  if (top.first) {
    info ["top"] = "TOP";
    info ["top_cell_index"] = top.second;
  } else {
    info ["top"] = py::none ();
    info ["top_cell_index"] = py::none ();
  }

  py::list layer_info;
  for (unsigned int l = 0; l < layout.layers (); ++l) {
    layer_info.append (layout.get_properties (l).to_string ());
  }
  info ["layer_info"] = layer_info;

  return info;
}

// ---------------------------------------------------------------------------
// 格式转换：读入 src（GDS2 / OASIS 由内容自动识别），写出到 dst
// （目标格式由 dst 的扩展名决定，如 .gds / .oas）
//
// 典型用途：OAS -> GDS 导出，与 gdstk 等工具的结果做对比。
// ---------------------------------------------------------------------------
void convert (const std::string &src, const std::string &dst)
{
  geo::InputStream in (src);
  geo::Reader reader (in);

  geo::Layout layout;
  geo::LoadLayoutOptions load_options;
  reader.read (layout, load_options);

  geo::SaveLayoutOptions save_options;
  save_options.set_format_from_filename (dst);

  geo::OutputStream out (dst, geo::OutputStream::OM_Plain);
  geo::Writer writer (save_options);
  writer.write (layout, out);
}

// ---------------------------------------------------------------------------
// 统计某个单元的每层图形数（同 demo/demoCase.cpp 第 4 步的遍历方式）
//
//   { "<layer props>": count, ... }   cell_name 不存在时返回空 dict
// ---------------------------------------------------------------------------
py::dict shape_counts (const std::string &path, const std::string &cell_name)
{
  geo::InputStream stream (path);
  geo::Reader reader (stream);

  geo::Layout layout;
  geo::LoadLayoutOptions options;
  reader.read (layout, options);

  py::dict result;

  std::pair<bool, geo::cell_index_type> found = layout.cell_by_name (cell_name.c_str ());
  if (! found.first) {
    return result;
  }

  const geo::Cell &cell = layout.cell (found.second);
  for (unsigned int l = 0; l < layout.layers (); ++l) {
    const geo::Shapes &shapes = cell.shapes (l);
    if (shapes.size () == 0) {
      continue;
    }
    result [py::str (layout.get_properties (l).to_string ())] = shapes.size ();
  }

  return result;
}

}  // namespace layout_core_detail
