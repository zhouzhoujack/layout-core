#!/usr/bin/env bash
# ===========================================================================
# 运行 layout_core 的 Python 冒烟测试（smoke_test/ 下的 pytest 用例）
#
# 前置：先构建并安装绑定（./compile.sh --python，或手动 cmake --install）
#
# 用法：
#   ./run_smoke_test.sh                    # 跑 smoke_test/ 全部用例
#   ./run_smoke_test.sh -k layout_info     # 其余参数原样传给 pytest
#   ./run_smoke_test.sh -v smoke_test/test_demo.py
#
# 环境变量：
#   LAYOUTCORE_PREFIX   安装目录（默认 <repo>/layout-core_0_1_0）
#   PYTHON              解释器（默认 python3）
# ===========================================================================
set -euo pipefail

cd "$(dirname "$0")"

python_bin="${PYTHON:-python3}"
prefix="${LAYOUTCORE_PREFIX:-${PWD}/layout-core_0_1_0}"
python_dir="${prefix}/python"

if [[ ! -d "${python_dir}" ]]; then
    echo "run_smoke_test.sh: 未找到 ${python_dir}" >&2
    echo "                   请先执行 ./compile.sh --python（或用 LAYOUTCORE_PREFIX 指定安装目录）" >&2
    exit 1
fi

export PYTHONPATH="${python_dir}${PYTHONPATH:+:${PYTHONPATH}}"

echo "smoke test: PYTHONPATH=${python_dir}"
exec "${python_bin}" -m pytest -q -p no:cacheprovider smoke_test "$@"
