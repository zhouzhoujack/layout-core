#!/usr/bin/env bash
# ===========================================================================
# 编译 layout-core（独立的 GDS2 / OASIS 读入 + polygon 布尔库）
#
# 源码布局：src/（工程根，含 src/CMakeLists.txt）、
#           src/util/（→ libutils.so）、src/util/test/（ut_utils）、
#           src/geo/（→ libdb-io.so）、src/geo/test/（ut_geo）、
#           demo/（独立工程，纯可执行 demo，演示如何用 lib/ 与 include/）
#           python/（独立工程，pybind11 绑定 layout_core，供 AT 调用）
#           smoke_test/（pybind11 绑定的冒烟测试，pytest 用例；run_smoke_test.sh 也在这里）
#           at_test/（需要外部基准库的对比测试，pytest 用例；run_at_test.sh 也在这里）
#           run_ut.sh（跑安装目录里的 ut_* 单元测试可执行文件）
#
# 用法：
#   ./compile.sh                                    # 默认 Release，产物在 ./layout-core_0_1_0
#   ./compile.sh --release                          # Release 构建
#   ./compile.sh --debug                            # Debug 构建
#   ./compile.sh --test                             # 构建后跑 ctest 单元测试
#   ./compile.sh --demo                             # 构建并运行 demo/ 示例程序
#   ./compile.sh --python                           # 构建并测试 python/ 绑定（需已安装 pybind11）
#   ./compile.sh --tar                              # 构建并打包成 ./layout-core_<ver>.tar.gz
#   ./compile.sh --tar-out /tmp/lc.tar.gz           # 打包到指定路径
#   ./compile.sh --jobs 6                           # 并行编译度（默认 4）
#
# 产物目录（<dir>/lib/*.so + <dir>/include/*.h + <dir>/lib/cmake/layout-core）：
#   ./compile.sh --path /tmp/out                    # 精确输出到 /tmp/out
#   ./compile.sh --ver 1.2.3                        # 输出到 ./layout-core_1_2_3
#   ./compile.sh --ver 1.2.3 /opt/third_party       # 输出到 /opt/third_party/layout-core_1_2_3
#   优先级：--path > third_party_dir > 仓库根；--ver 默认 0.1.0，仅影响目录名
#
# 注意：layout-core 依赖 Qt5（Core/Gui/Xml），产物需要 Qt5 运行库。
# 工具链与第三方库路径在 src/CMakeLists.txt 里通过
# include("/home/hz/toolchain/cmake/toolchain.cmake") 引入，无需额外参数。
# ===========================================================================
set -euo pipefail

cd "$(dirname "$0")"

usage() {
    cat <<'EOF'
用法: ./compile.sh [选项] [third_party_dir]

  --release | --debug    构建类型（默认 Release）
  --test                 构建后运行 ctest
  --demo                 构建并运行 demo/
  --python               构建并测试 python/ 绑定（pytest smoke_test/ at_test/）
  --tar                  构建后把安装目录打成 <repo>/layout-core_<ver>.tar.gz
  --tar-out <file>       打包输出路径（隐含 --tar）
  --ver <x.y.z>          版本号（默认 0.1.0），决定 layout-core_<ver> 目录名
  --path <dir>           精确指定产物目录（优先级最高）
  --jobs <n> | -j <n>    并行编译度（默认 4，也可用 LAYOUTCORE_JOBS 指定）
  -h, --help             显示本帮助

产物目录（lib/ 与 include/ 直接放在其下）：
  无参数                 <repo>/layout-core_0_1_0
  --ver 1.2.3            <repo>/layout-core_1_2_3
  --ver 1.2.3 <dir>      <dir>/layout-core_1_2_3
  --path <dir>           <dir>

兜底：'--' 之后的参数原样传给 cmake --build。
EOF
}

build_type="Release"
run_tests=0
run_demo=0
run_python=0
run_tar=0
tar_out=""
version="0.1.0"
out_path=""
third_party_dir=""
build_args=()
# 并行度：命令行 --jobs > 环境变量 LAYOUTCORE_JOBS > 默认 4
jobs="${LAYOUTCORE_JOBS:-}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --release) build_type="Release"; shift ;;
        --debug)   build_type="Debug";   shift ;;
        --test)    run_tests=1; shift ;;
        --demo)    run_demo=1; shift ;;
        --python)  run_python=1; shift ;;
        --tar)     run_tar=1; shift ;;
        --tar-out)
            if [[ $# -lt 2 ]]; then
                echo "compile.sh: --tar-out 需要一个文件路径，如 --tar-out /tmp/lc.tar.gz" >&2
                exit 1
            fi
            run_tar=1; tar_out="$2"; shift 2 ;;
        --tar-out=*) run_tar=1; tar_out="${1#--tar-out=}"; shift ;;
        --ver)
            if [[ $# -lt 2 ]]; then
                echo "compile.sh: --ver 需要一个版本号，如 --ver 1.2.3" >&2
                exit 1
            fi
            version="$2"; shift 2 ;;
        --ver=*)   version="${1#--ver=}"; shift ;;
        --path)
            if [[ $# -lt 2 ]]; then
                echo "compile.sh: --path 需要一个目录，如 --path /tmp/out" >&2
                exit 1
            fi
            out_path="$2"; shift 2 ;;
        --path=*)  out_path="${1#--path=}"; shift ;;
        --jobs|-j)
            if [[ $# -lt 2 ]]; then
                echo "compile.sh: --jobs 需要一个数字，如 --jobs 6" >&2
                exit 1
            fi
            jobs="$2"; shift 2 ;;
        --jobs=*)  jobs="${1#--jobs=}"; shift ;;
        -h|--help) usage; exit 0 ;;
        --) shift; build_args+=("$@"); break ;;
        -*)
            echo "compile.sh: 未知选项 '$1'（-h 查看用法）" >&2
            exit 1 ;;
        *)
            if [[ -n "${third_party_dir}" ]]; then
                echo "compile.sh: 多余的参数 '$1'（只接受一个 third_party_dir）" >&2
                exit 1
            fi
            third_party_dir="$1"; shift ;;
    esac
done

if [[ -z "${version}" ]]; then
    echo "compile.sh: --ver 不能为空" >&2
    exit 1
fi

if [[ -z "${jobs}" ]]; then
    jobs=4
fi
if ! [[ "${jobs}" =~ ^[1-9][0-9]*$ ]]; then
    echo "compile.sh: --jobs 需要正整数，收到 '${jobs}'" >&2
    exit 1
fi

pkg_dir="layout-core_${version//./_}"

# 产物根目录优先级：--path > third_party_dir > 仓库根（<repo>/layout-core_<ver>）
if [[ -n "${out_path}" ]]; then
    stage_root="${out_path}"
elif [[ -n "${third_party_dir}" ]]; then
    stage_root="${third_party_dir}/${pkg_dir}"
else
    stage_root="${pkg_dir}"
fi

# cmake 的 mkdir/copy 按构建目录解析相对路径，这里统一换成绝对路径
if [[ "${stage_root}" != /* ]]; then
    stage_root="$(pwd)/${stage_root}"
fi
if [[ "${stage_root}" != "/" ]]; then
    stage_root="${stage_root%/}"      # 去掉用户传入的尾部 /
    stage_root="${stage_root%/.}"     # 仓库根这个默认值会得到 ".../."
fi

rm -rf build/
cmake -S src -B build -DCMAKE_BUILD_TYPE="${build_type}" \
    -DLAYOUTCORE_VERSION="${version}" ${CMAKE_ARGS:-}

if [[ ${#build_args[@]} -gt 0 ]]; then
    cmake --build build -j "${jobs}" "${build_args[@]}"
else
    cmake --build build -j "${jobs}"
fi

# 安装前清掉上一次的产物子目录（只删 lib/include/bin/python，避开用户其它内容），
# 否则 Debug/Release 的 cmake 配置副本、已删除的头文件等会残留在前缀里。
# 仓库根作为前缀时尤其危险（python/ 是源码目录），直接跳过。
if [[ -d "${stage_root}" && "${stage_root}" != "$(pwd)" ]]; then
    for sub in lib include bin python; do
        rm -rf "${stage_root:?}/${sub}"
    done
fi

# cmake --install 的相对 --prefix 会按构建目录解析，前面已统一成绝对路径
cmake --install build --prefix "${stage_root}" > /dev/null

echo
echo "layout-core ${version} installed (${build_type}, -j${jobs}):"
echo "  root:    ${stage_root}"
ls -1 "${stage_root}/lib/"*.so 2>/dev/null | sed 's/^/  /'
echo "  include: $(ls "${stage_root}/include/"*.h 2>/dev/null | wc -l) headers"
echo "  bin:     $(ls "${stage_root}/bin/" 2>/dev/null | tr '\n' ' ')"
echo "  cmake:   ${stage_root}/lib/cmake/layout-core"

if [[ "${run_tests}" == "1" ]]; then
    echo
    ctest --test-dir build --output-on-failure
fi

# 示例程序：demo/ 是独立工程，只用 lib/ 与 include/（不使用 gtest）
if [[ "${run_demo}" == "1" ]]; then
    echo
    echo "构建并运行 demo ..."
    rm -rf build-demo
    # toolchain 里也可能装了一份 layout-core（LayoutCore_ROOT 排在 CMAKE_PREFIX_PATH
    # 前面），这里用 layout-core_DIR 强制指向本次刚装好的包，保证 demo 验证的是本地构建。
    cmake -S demo -B build-demo \
        -DCMAKE_PREFIX_PATH="${stage_root}" \
        -Dlayout-core_DIR="${stage_root}/lib/cmake/layout-core" > /dev/null
    cmake --build build-demo -j "${jobs}"
    echo
    ./build-demo/layout-core-demo
fi

# Python 绑定：python/ 同样只消费安装好的 layout-core 包（pybind11）
if [[ "${run_python}" == "1" ]]; then
    echo
    echo "构建并测试 python 绑定 ..."
    pybind11_dir="$(python3 -m pybind11 --cmakedir)"
    rm -rf build-python
    cmake -S python -B build-python \
        -DCMAKE_BUILD_TYPE="${build_type}" \
        -DCMAKE_PREFIX_PATH="${stage_root}" \
        -Dlayout-core_DIR="${stage_root}/lib/cmake/layout-core" \
        -Dpybind11_DIR="${pybind11_dir}" > /dev/null
    cmake --build build-python -j "${jobs}"
    cmake --install build-python --prefix "${stage_root}" > /dev/null
    echo
    echo "  python:  ${stage_root}/python/layout_core*.so"
    # 测试：冒烟（smoke_test/）+ AT 对比（at_test/），prefix 指向本次安装目录
    LAYOUTCORE_PREFIX="${stage_root}" ./smoke_test/run_smoke_test.sh
    LAYOUTCORE_PREFIX="${stage_root}" ./at_test/run_at_test.sh
fi

# 打包：把安装目录整体压成 tar.gz（顶层目录名 = 安装目录名）。
# 放在最后，保证 --python 装进去的模块也包含在包里。
if [[ "${run_tar}" == "1" ]]; then
    if [[ -z "${tar_out}" ]]; then
        tar_out="${PWD}/${pkg_dir}.tar.gz"
    elif [[ "${tar_out}" != /* ]]; then
        tar_out="${PWD}/${tar_out}"
    fi
    mkdir -p "$(dirname "${tar_out}")"
    rm -f "${tar_out}"
    tar -czf "${tar_out}" -C "$(dirname "${stage_root}")" "$(basename "${stage_root}")"
    echo
    echo "packaged: ${tar_out} ($(du -h "${tar_out}" | cut -f1))"
fi
