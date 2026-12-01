#!/usr/bin/env bash
# ===========================================================================
# 只跑 at_test/（需要外部基准库的对比测试，如 gdstk）
#
# 前置：先构建并安装绑定（./compile.sh --python）
#
# 用法（在仓库根目录执行）：
#   ./at_test/run_at_test.sh                 # 跑 at_test/ 全部用例
#   ./at_test/run_at_test.sh -v -k oas       # 其余参数原样传给 pytest
#   ./at_test/run_at_test.sh --basetemp /tmp/t  # 临时目录改到 /tmp/t（默认 out/pytest）
#
# 具体逻辑复用 smoke_test/run_smoke_test.sh（PYTHONPATH / basetemp / LAYOUTCORE_PREFIX 等都一致）。
# ===========================================================================
set -euo pipefail

# 脚本在 at_test/ 下，切到仓库根再调用 smoke_test/run_smoke_test.sh
cd "$(dirname "$0")/.."

case "${1:-}" in
    -h|--help)
        cat <<'EOF'
用法: ./at_test/run_at_test.sh [pytest 参数...]

只跑 at_test/（需要外部基准库的对比测试）。
  --basetemp <dir>   临时目录根（默认 out/pytest，相对仓库根解析；运行前先清空）
  -h, --help         显示本帮助

其余参数（-k / -v / 测试文件路径 ...）原样传给 pytest。
环境变量: LAYOUTCORE_PREFIX=<安装目录>  PYTHON=<解释器>
EOF
        exit 0
        ;;
esac

exec ./smoke_test/run_smoke_test.sh at_test "$@"
