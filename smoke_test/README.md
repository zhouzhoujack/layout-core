# smoke_test

`layout_core` Python 绑定的冒烟测试（**pytest**），一个场景一个文件（`test_*.py`）。

> 需要外部基准库（如 `gdstk`）的对比类用例放在 `at_test/`。

## 运行

```bash
./compile.sh --python        # 构建 + 安装到 layout-core_0_1_0/{lib,include,python}，然后跑测试

./smoke_test/run_smoke_test.sh          # 只跑 smoke_test/（前提：已经 ./compile.sh --python）
./smoke_test/run_smoke_test.sh -k info -v          # 其余参数原样传给 pytest
./smoke_test/run_smoke_test.sh --basetemp /tmp/t   # 临时目录改到 /tmp/t（默认 out/pytest）
LAYOUTCORE_PREFIX=/path/to/prefix ./smoke_test/run_smoke_test.sh   # 指定别的安装目录
```

`run_smoke_test.sh` 会设置 `PYTHONPATH=<prefix>/python` 并执行 `pytest -q -p no:cacheprovider smoke_test`（只跑本目录）；
AT 对比测试用 `./at_test/run_at_test.sh`。
没设 `PYTHONPATH` 时，本目录的 `conftest.py` 也会退回默认安装目录 `layout-core_0_1_0/python`。

临时目录默认在仓库内 `out/pytest/`（已 gitignore），跑完可以直接看每个用例生成的 GDS/OAS；
每次运行前 `run_smoke_test.sh` 会先清空该目录（不用手动删）。

## 约定

- 只依赖已安装的 `layout_core` 模块（`PYTHONPATH=<prefix>/python`），不 import 仓库里的 C++ 源码。
- 用例用 `tmp_path` 放临时版图文件，不要在仓库里留产物。
- 文件命名 `test_*.py`、函数命名 `test_*`，失败用 `assert` / `pytest.raises`。
- 公共 fixture（如 `sample_gds`）放对应 `test_*.py` 顶部，跨文件共享的放 `conftest.py`。
- 第三方依赖（如 `gdstk`）需显式安装，测试里直接 `import`。

## 用例与依赖

| 文件 | 覆盖 | 额外依赖 |
| --- | --- | --- |
| `test_layout_core.py` | `write_sample` / `layout_info` / `shape_counts` 基本往返 | — |
| `test_demo.py` | 原 demo 的“用户旅程” | — |
