#!/usr/bin/env bash
# ===========================================================================
# 运行 layout_core 的 Python 冒烟测试（smoke_test/ 下的 pytest 用例）
#
# 前置：先构建并安装绑定（./compile.sh --python，或手动 cmake --install）
#
# 用法：
#   ./run_smoke_test.sh                       # 跑 smoke_test/ 全部用例
#   ./run_smoke_test.sh -k layout_info        # 其余参数原样传给 pytest
#   ./run_smoke_test.sh -v smoke_test/test_demo.py
#   ./run_smoke_test.sh --basetemp /tmp/t     # 临时目录改到 /tmp/t（默认 out/smoke_test）
#
# 环境变量：
#   LAYOUTCORE_PREFIX   安装目录（默认 <repo>/layout-core_0_1_0）
#   PYTHON              解释器（默认 python3）
# ===========================================================================
set -euo pipefail

usage() {
    cat <<'EOF'
用法: ./run_smoke_test.sh [pytest 参数...]

  --basetemp <dir>   指定 pytest 的临时目录根（默认 out/smoke_test，相对路径按仓库根解析）；
                     每次运行前会先清空该目录
  -h, --help         显示本帮助

其余参数（-k / -v / 测试文件路径 ...）原样传给 pytest。
环境变量: LAYOUTCORE_PREFIX=<安装目录>  PYTHON=<解释器>
EOF
}

cd "$(dirname "$0")"

python_bin="${PYTHON:-python3}"
prefix="${LAYOUTCORE_PREFIX:-${PWD}/layout-core_0_1_0}"
python_dir="${prefix}/python"

pytest_args=()
basetemp=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --basetemp)
            if [[ $# -lt 2 ]]; then
                echo "run_smoke_test.sh: --basetemp 需要一个目录，如 --basetemp out/tmp" >&2
                exit 1
            fi
            basetemp="$2"
            shift 2
            ;;
        --basetemp=*)
            basetemp="${1#--basetemp=}"
            shift
            ;;
        *)
            pytest_args+=("$1")
            shift
            ;;
    esac
done

if [[ ! -d "${python_dir}" ]]; then
    echo "run_smoke_test.sh: 未找到 ${python_dir}" >&2
    echo "                   请先执行 ./compile.sh --python（或用 LAYOUTCORE_PREFIX 指定安装目录）" >&2
    exit 1
fi

export PYTHONPATH="${python_dir}${PYTHONPATH:+:${PYTHONPATH}}"
echo "smoke test: PYTHONPATH=${python_dir}"

# 默认把临时目录放在仓库内（out/ 已 gitignore），方便跑完直接看生成的 GDS/OAS
if [[ -z "${basetemp}" ]]; then
    basetemp="out/smoke_test"
fi

if [[ "${basetemp}" != /* ]]; then
    basetemp="${PWD}/${basetemp}"
fi

# 规范化为绝对路径（消掉 . / .. / 结尾斜杠），目录不存在也能解析
if command -v realpath >/dev/null 2>&1; then
    basetemp="$(realpath -m -- "${basetemp}")"
fi

# 保护：不要误删仓库根或它的上级目录
if [[ "${basetemp}" == "/" || "${PWD}/" == "${basetemp}/"* ]]; then
    echo "run_smoke_test.sh: --basetemp 不能是 / 或包含仓库根目录：${basetemp}" >&2
    exit 1
fi

# 每次运行前清空输出目录，避免上一次的产物混进来
if [[ -d "${basetemp}" ]]; then
    rm -rf "${basetemp}"
fi
mkdir -p "${basetemp}"
echo "smoke test: basetemp=${basetemp}（每次运行前清空该目录）"
pytest_args+=("--basetemp=${basetemp}")

exec "${python_bin}" -m pytest -q -p no:cacheprovider smoke_test \
    ${pytest_args[@]+"${pytest_args[@]}"}
