# at_test

`layout_core` Python 绑定的 **AT（对比类）测试**（pytest）：需要外部基准库做交叉验证的用例放这里。

## 运行

```bash
./compile.sh --python             # 构建 + 安装 + 跑 smoke_test/ 与 at_test/
./at_test/run_at_test.sh          # 只跑本目录（前提：已经 ./compile.sh --python）
./at_test/run_at_test.sh -v -k oas   # 其余参数原样传给 pytest
./smoke_test/run_smoke_test.sh at_test       # 等价写法
```

## 用例与依赖

| 文件 | 覆盖 | 额外依赖 |
| --- | --- | --- |
| `test_oas_to_gds.py` | OAS→GDS 转换结果与 gdstk 一致（逐层 XOR 残差为 0 + 元数据） | `pip install gdstk` |

## 约定

- 只依赖已安装的 `layout_core` 模块（`PYTHONPATH=<prefix>/python`），不 import 仓库里的 C++ 源码；
  没设 `PYTHONPATH` 时，本目录的 `conftest.py` 会退回默认安装目录 `layout-core_0_1_0/python`。
- 第三方基准库需显式安装，测试里直接 `import`；其余约定同 `smoke_test/`（`tmp_path`、`test_*.py`）。
- 临时目录默认 `out/pytest/`（由 `run_smoke_test.sh` 管理，每次运行前清空）。
