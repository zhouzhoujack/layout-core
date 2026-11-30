// ===========================================================================
// layout-core demo case 接口
// ===========================================================================
#pragma once

#include <string>

namespace demo
{

/**
 *  @brief demo 用的示例版图路径（写盘用例的输出，也是读回用例的输入）
 */
const char *sample_file ();

/**
 *  @brief 写示例版图（1/0 两个方框，2/0 一个）
 *
 *  从 DemoCase 里拆出来的单一用例：只负责把一份固定的示例版图写盘，
 *  便于单独复用。
 */
class WriteSampleLayout
{
public:
    /**
     *  @brief 把示例版图写到 file（格式由扩展名决定，.gds / .oas 均可）
     */
    void run (const std::string &file);
};

/**
 *  @brief 读回整个版图并打印基本信息
 *
 *  从 DemoCase 里拆出来的单一用例：全量读入 + 输出 cells / layers / dbu。
 */
class ReadWholeLayout
{
public:
    /**
     *  @brief 读入 file（GDS2 / OASIS 自动识别）
     */
    void run (const std::string &file);
};

/**
 *  @brief layout-core 演示用例
 *
 *  五个演示步骤（写盘 / 布尔运算 / 读回 / 部分读入 / 裁剪 dump）：
 *  其中写盘、读回分别由 WriteSampleLayout / ReadWholeLayout 完成，
 *  其余为私有实现，外部只需要调用 run ()。
 */
class DemoCase
{
public:
    /**
     *  @brief 依次运行 demo 的五个步骤
     */
    void run ();

private:
    void boolean_operations ();
    void partial_load ();
    void clip_and_dump (const std::string &src_file);
};

}  // namespace demo
