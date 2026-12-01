"""pytest 配置：smoke_test/ 下的用例只依赖已安装的 layout_core。

运行前请把安装目录加进 PYTHONPATH（compile.sh --python / run_smoke_test.sh 会自动处理）：

    PYTHONPATH=layout-core_0_1_0/python python3 -m pytest -q smoke_test
"""

import os
import sys

# 没设 PYTHONPATH 时，退回到仓库根下的默认安装目录，避免“模块找不到”这种
# 与用例本身无关的失败。
_HERE = os.path.dirname(os.path.abspath(__file__))      # <repo>/smoke_test
_REPO_ROOT = os.path.dirname(_HERE)                      # <repo>
_DEFAULT_PYTHON_DIR = os.path.join(_REPO_ROOT, "layout-core_0_1_0", "python")

if "layout_core" not in sys.modules:
    try:
        import layout_core  # noqa: F401
    except ImportError:
        if os.path.isdir(_DEFAULT_PYTHON_DIR):
            sys.path.insert(0, _DEFAULT_PYTHON_DIR)
