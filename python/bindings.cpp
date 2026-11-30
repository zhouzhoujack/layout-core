// ===========================================================================
// layout-core Python 绑定（pybind11），供 AT 脚本调用。
//
// 设计原则：
//   * 只暴露“拿路径 + 简单类型进、简单类型（dict/list）出”的函数，
//     Python 侧不需要理解 C++ 对象生命周期；
//   * 每个函数都是 demo/demoCase.cpp 里已验证过的调用序列的薄封装。
//
// 新增函数：在 bindings.cpp 里写一个普通函数，然后在 PYBIND11_MODULE 里
// 加一行 m.def(...) 即可。
// ===========================================================================

#include <pybind11/pybind11.h>
#include <pybind11/stl.h>

#include <string>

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

namespace
{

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

}  // namespace

PYBIND11_MODULE(layout_core, m)
{
  m.doc () = "layout-core 的 Python 绑定（供 AT 自动化测试使用）";

  // geo::Exception 不继承 std::exception，pybind 默认会报 "Caught an unknown exception"；
  // 这里翻译成带 message 的 LayoutCoreError，AT 里能看到具体原因。
  static py::exception<geo::Exception> layout_core_error (m, "LayoutCoreError");
  py::register_exception_translator ([] (std::exception_ptr p) {
      try {
        if (p) {
          std::rethrow_exception (p);
        }
      } catch (const geo::Exception &ex) {
        layout_core_error (ex.msg ().c_str ());
      }
  });

  m.def ("write_sample", &write_sample, py::arg ("path"),
         "写出示例版图（1/0 两个方块，2/0 一个方块）");

  m.def ("layout_info", &layout_info, py::arg ("path"),
         "读入版图，返回 cells / layers / dbu / top / layer_info");

  m.def ("shape_counts", &shape_counts, py::arg ("path"), py::arg ("cell_name"),
         "统计指定单元每层的图形数，返回 {层属性: 数量}");

  m.def ("convert", &convert, py::arg ("src"), py::arg ("dst"),
         "读入 src（GDS2/OASIS 自动识别）并写出到 dst（格式由扩展名决定）");
}
