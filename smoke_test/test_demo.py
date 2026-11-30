"""原 python/demo.py 的冒烟测试版本：把 demo 的“用户旅程”断言化。

    ./compile.sh --python
    PYTHONPATH=layout-core_0_1_0/python python3 -m pytest -q smoke_test

旅程：write_sample -> layout_info -> shape_counts -> 不存在的单元。
"""

import pytest

import layout_core


def test_demo_journey(tmp_path):
    path = tmp_path / "layout_core_demo.gds"

    # 1) 写出示例版图
    layout_core.write_sample(str(path))
    assert path.exists()
    assert path.stat().st_size > 0

    # 2) 读回基本信息
    info = layout_core.layout_info(str(path))
    assert info["path"] == str(path)
    assert info["cells"] == 1
    assert info["layers"] == 2
    assert info["dbu"] == pytest.approx(0.001)
    assert info["top"] == "TOP"
    assert set(info["layer_info"]) == {"1/0", "2/0"}

    # 3) 按单元、按层统计图形数
    counts = layout_core.shape_counts(str(path), "TOP")
    assert counts == {"1/0": 2, "2/0": 1}
    assert sum(counts.values()) == 3

    # 4) 不存在的单元返回空 dict
    assert layout_core.shape_counts(str(path), "NO_SUCH_CELL") == {}
