// ===========================================================================
// layout-core Python 模块入口（pybind11）
//
// 这里只负责“模块定义 + 函数注册 + 异常翻译”，具体实现见 module.cpp。
//
//   m.def(...)      -> 每个可调用接口
//   LayoutCoreError -> geo::Exception 的 Python 形式
// ===========================================================================

#include <pybind11/pybind11.h>

#include "module.h"
#include "detail/utilsException.h"

namespace py = pybind11;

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
        py::set_error (layout_core_error, ex.msg ().c_str ());
      }
  });

  m.def ("write_sample", &layout_core_detail::write_sample, py::arg ("path"),
         "写出示例版图（1/0 两个方块，2/0 一个方块）");

  m.def ("layout_info", &layout_core_detail::layout_info, py::arg ("path"),
         "读入版图，返回 cells / layers / dbu / top / layer_info");

  m.def ("shape_counts", &layout_core_detail::shape_counts, py::arg ("path"),
         py::arg ("cell_name"),
         "统计指定单元每层的图形数，返回 {层属性: 数量}");

  m.def ("convert", &layout_core_detail::convert, py::arg ("src"), py::arg ("dst"),
         "读入 src（GDS2/OASIS 自动识别）并写出到 dst（格式由扩展名决定）");
}
