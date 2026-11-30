"""OAS -> GDS 转换的冒烟测试：结果要和 gdstk 一致。

流程：
    1. 用 gdstk 生成一个 OASIS（矩形 + 多边形 + 带旋转的单元引用）；
    2. layout_core 读入该 OAS 并导出 GDS；
    3. 再用 gdstk 自己走一遍 OAS -> GDS 作为基准；
    4. 逐层对两份 GDS 做 XOR：残差面积必须为 0（几何完全重合）。

    ./compile.sh --python
    PYTHONPATH=layout-core_0_1_0/python python3 -m pytest -q smoke_test

注意：layout-core 的 OASIS reader 还不支持 CTRAPEZOID 压缩记录，
所以参考文件用 `detect_trapezoids=False` 写成普通 POLYGON。
依赖 gdstk（`pip install gdstk`）。
"""

import math

import gdstk
import pytest

import layout_core


def _write_reference_oas(path):
    """写一份参考 OASIS：两层矩形 + 一个三角形 + 一个旋转 90° 的单元引用。"""
    lib = gdstk.Library(unit=1e-6, precision=1e-9)

    top = lib.new_cell("TOP")
    sub = lib.new_cell("SUB")

    top.add(gdstk.rectangle((0, 0), (10, 10), layer=1, datatype=0))
    top.add(gdstk.rectangle((2, 2), (4, 4), layer=1, datatype=0))
    top.add(gdstk.Polygon([(0, 0), (5, 0), (0, 5)], layer=2, datatype=0))

    sub.add(gdstk.rectangle((0, 0), (2, 2), layer=3, datatype=0))
    top.add(gdstk.Reference(sub, origin=(20, 0), rotation=math.pi / 2))

    lib.write_oas(str(path), detect_trapezoids=False)


def _convert_both(tmp_path):
    """生成参考 OAS，返回 (layout_core 导出的 GDS, gdstk 导出的 GDS)。"""
    src = tmp_path / "ref.oas"
    ours = tmp_path / "ours.gds"
    ref = tmp_path / "ref.gds"

    _write_reference_oas(src)

    layout_core.convert(str(src), str(ours))
    gdstk.read_oas(str(src)).write_gds(str(ref))

    return ours, ref


def _flat_polygons_by_layer(gds_path):
    """按 (layer, datatype) 收集扁平化后的多边形对象。"""
    lib = gdstk.read_gds(str(gds_path))

    result = {}
    for cell in lib.top_level():
        for poly in cell.get_polygons(depth=None):
            result.setdefault((poly.layer, poly.datatype), []).append(poly)

    return result


def test_oas_to_gds_xor_is_empty(tmp_path):
    """逐层 XOR 校验：两份 GDS 的图形必须完全重合（XOR 残差面积为 0）。"""
    ours, ref = _convert_both(tmp_path)

    ours_layers = _flat_polygons_by_layer(ours)
    ref_layers = _flat_polygons_by_layer(ref)

    assert sorted(ours_layers) == sorted(ref_layers), "层集合不一致"

    for key in sorted(ref_layers):
        # gdstk.boolean 的 precision 用 dbu（1 nm = 0.001 um）
        xor = gdstk.boolean(ours_layers[key], ref_layers[key], "xor", precision=0.001)
        residual = sum(abs(poly.area()) for poly in xor)

        assert residual == pytest.approx(0.0, abs=1e-9), \
            "{}: XOR 残差面积 {}，残留多边形 {} 个".format(key, residual, len(xor))


def test_oas_to_gds_metadata_matches_gdstk(tmp_path):
    ours, ref = _convert_both(tmp_path)

    ours_lib = gdstk.read_gds(str(ours))
    ref_lib = gdstk.read_gds(str(ref))

    assert ours_lib.unit == ref_lib.unit
    assert ours_lib.precision == ref_lib.precision

    info = layout_core.layout_info(str(ours))
    assert info["top"] == "TOP"
    assert info["cells"] == 2
    assert info["dbu"] == pytest.approx(0.001)
