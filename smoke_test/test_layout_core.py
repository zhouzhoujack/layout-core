"""layout_core Python 绑定的冒烟测试（pytest）。

    ./compile.sh --python                                    # 构建 + 安装 + 跑本目录全部 test_*.py
    PYTHONPATH=layout-core_0_1_0/python python3 -m pytest -q smoke_test

覆盖：write_sample -> layout_info -> shape_counts 的基本往返。
每个用例自己准备临时文件（pytest 的 tmp_path），不在仓库里留产物。
"""

import pytest

import layout_core


@pytest.fixture()
def sample_gds(tmp_path):
    """写出一份示例版图，返回路径（1/0 两个方块，2/0 一个方块）。"""
    path = tmp_path / "sample.gds"
    layout_core.write_sample(str(path))
    return path


def test_write_sample_creates_file(sample_gds):
    assert sample_gds.exists()
    assert sample_gds.stat().st_size > 0


def test_layout_info(sample_gds):
    info = layout_core.layout_info(str(sample_gds))

    assert info["cells"] == 1
    assert info["layers"] == 2
    assert info["dbu"] == pytest.approx(0.001)
    assert info["top"] == "TOP"
    assert len(info["layer_info"]) == 2
    assert set(info["layer_info"]) == {"1/0", "2/0"}


def test_shape_counts(sample_gds):
    counts = layout_core.shape_counts(str(sample_gds), "TOP")

    assert counts == {"1/0": 2, "2/0": 1}
    assert sum(counts.values()) == 3


def test_read_layout(sample_gds):
    layout = layout_core.read_layout(str(sample_gds))

    assert layout.dbu == pytest.approx(0.001)
    assert layout.cells == 1
    assert layout.layers == 2
    assert layout.cell_names == ["TOP"]
    assert set(layout.layer_info) == {"1/0", "2/0"}


def test_shape_counts_missing_cell_returns_empty(sample_gds):
    assert layout_core.shape_counts(str(sample_gds), "NO_SUCH_CELL") == {}


def test_read_missing_file_raises():
    with pytest.raises(Exception):
        layout_core.layout_info("/nonexistent/definitely_not_here.gds")
