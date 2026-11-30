// ===========================================================================
// layout-core demo —— 入口
//
// 只跑两个 demo case：写示例版图（WriteSampleLayout） + 读回（ReadWholeLayout）。
// 完整五步流程见 demoCase.cpp 的 demo::DemoCase::run ()。
// 编译：见 demo/CMakeLists.txt（或直接 ./compile.sh --demo）
// ===========================================================================

#include <toolkit/lkGLog.h>   // LOGI（toolkit::logkit 通道）

#include "demoCase.h"

int main (int argc, char **argv)
{
    (void) argc;
    (void) argv;

    const char *file = demo::sample_file ();

    LOGI << "layout-core demo 开始";
    demo::WriteSampleLayout ().run (file);
    demo::ReadWholeLayout ().run (file);
    LOGI << "layout-core demo 结束";

    return 0;
}
