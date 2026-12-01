#!/usr/bin/env bash
# ===========================================================================
# 跑安装目录里的单元测试可执行文件（<prefix>/bin/ut_*）
#
# 前置：先 ./compile.sh（会把 ut_utils / ut_data / ut_geo / ut_io 装到 <prefix>/bin）
#
# 用法：
#   ./run_ut.sh                          # 跑默认目录下全部 ut_*
#   ./run_ut.sh --bin-dir /opt/lc/bin    # 指定 bin 根目录
#   ./run_ut.sh ut_geo ut_io             # 只跑指定的（写 geo / io 也行）
#   ./run_ut.sh --list                   # 只列出会跑哪些
#   ./run_ut.sh -- --gtest_filter='*Point*'   # '--' 之后的参数原样给每个测试
#
# 环境变量：
#   LAYOUTCORE_BIN_DIR   bin 根目录（默认 <repo>/layout-core_0_1_0/bin）
#
# 任意一个测试失败则退出码非 0；单个测试的退出码约 0 表示通过。
# ===========================================================================
set -euo pipefail

cd "$(dirname "$0")"

usage() {
    cat <<'EOF'
用法: ./run_ut.sh [选项] [测试名...] [-- gtest 参数...]

  --bin-dir <dir>   ut_* 所在目录（默认 <repo>/layout-core_0_1_0/bin）
  --list            只列出将要运行的测试
  -h, --help        显示本帮助

测试名可写 ut_geo 或简写 geo；不写则跑目录下全部 ut_*。
'--' 之后的参数原样传给每个测试可执行文件（如 --gtest_filter）。
环境变量: LAYOUTCORE_BIN_DIR=<bin 目录>
EOF
}

bin_dir="${LAYOUTCORE_BIN_DIR:-${PWD}/layout-core_0_1_0/bin}"
list_only=0
names=()
gtest_args=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --bin-dir)
            if [[ $# -lt 2 ]]; then
                echo "run_ut.sh: --bin-dir 需要一个目录" >&2
                exit 1
            fi
            bin_dir="$2"
            shift 2
            ;;
        --bin-dir=*)
            bin_dir="${1#--bin-dir=}"
            shift
            ;;
        --list)
            list_only=1
            shift
            ;;
        --)
            shift
            gtest_args+=("$@")
            break
            ;;
        -*)
            echo "run_ut.sh: 未知选项 '$1'（-h 查看用法）" >&2
            exit 1
            ;;
        *)
            names+=("$1")
            shift
            ;;
    esac
done

if [[ "${bin_dir}" != /* ]]; then
    bin_dir="${PWD}/${bin_dir}"
fi
if [[ "${bin_dir}" != "/" ]]; then
    bin_dir="${bin_dir%/}"
fi

if [[ ! -d "${bin_dir}" ]]; then
    echo "run_ut.sh: 未找到 ${bin_dir}" >&2
    echo "           请先执行 ./compile.sh（或用 --bin-dir / LAYOUTCORE_BIN_DIR 指定目录）" >&2
    exit 1
fi

# 收集可执行文件：优先按固定顺序，其余按名字排
selected=()
if [[ ${#names[@]} -gt 0 ]]; then
    for n in "${names[@]}"; do
        [[ "${n}" == ut_* ]] || n="ut_${n}"
        if [[ -x "${bin_dir}/${n}" && ! -d "${bin_dir}/${n}" ]]; then
            selected+=("${bin_dir}/${n}")
        else
            echo "run_ut.sh: 在 ${bin_dir} 下找不到可执行的 ${n}" >&2
            exit 1
        fi
    done
else
    for n in ut_utils ut_data ut_geo ut_io; do
        [[ -x "${bin_dir}/${n}" && ! -d "${bin_dir}/${n}" ]] && selected+=("${bin_dir}/${n}")
    done
    while IFS= read -r f; do
        base="$(basename "${f}")"
        already=0
        for s in ${selected[@]+"${selected[@]}"}; do
            if [[ "$(basename "${s}")" == "${base}" ]]; then
                already=1
                break
            fi
        done
        [[ "${already}" == "1" ]] || selected+=("${f}")
    done < <(find "${bin_dir}" -maxdepth 1 -type f -name 'ut_*' -executable | sort)
fi

if [[ ${#selected[@]} -eq 0 ]]; then
    echo "run_ut.sh: ${bin_dir} 下没有 ut_* 可执行文件" >&2
    exit 1
fi

if [[ "${list_only}" == "1" ]]; then
    for b in "${selected[@]}"; do
        echo "$(basename "${b}")"
    done
    exit 0
fi

failed=0
passed=0
for b in "${selected[@]}"; do
    echo "=== $(basename "${b}") ==="
    if "${b}" ${gtest_args[@]+"${gtest_args[@]}"}; then
        passed=$((passed + 1))
    else
        echo "run_ut.sh: $(basename "${b}") 失败" >&2
        failed=$((failed + 1))
    fi
done

echo
echo "run_ut.sh: ${passed} passed, ${failed} failed（${bin_dir}）"
[[ "${failed}" -eq 0 ]]
