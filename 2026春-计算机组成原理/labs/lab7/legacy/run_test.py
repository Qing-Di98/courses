#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Lab7 Cache 多配置测试生成器
生成多个不同配置的测试文件，用于验证N路组相联Cache在各种参数下的正确性。

用法：
  python run_test.py           # 生成并列出所有测试配置
  python run_test.py --run     # 尝试使用iverilog运行仿真（需要安装iverilog）
"""

import os
import sys
import subprocess

# ===========================================================================
# 测试配置列表
# 每个配置: (描述, WAY_NUM, REPLACE_MODE, READ_NUM, WRITE_NUM, MODE)
# ===========================================================================
TEST_CONFIGS = [
    # 任务1: 二路组相联 + LRU
    ("Task1_2way_LRU",       2, 0, 2000, 1000, 1),
    # 任务2: 二路组相联 + FIFO
    ("Task2_2way_FIFO",      2, 1, 2000, 1000, 1),
    # 任务2: 二路组相联 + Random
    ("Task2_2way_Random",    2, 2, 2000, 1000, 1),
    # 任务3: 四路组相联 + LRU
    ("Task3_4way_LRU",       4, 0, 1500, 750, 1),
    # 任务3: 八路组相联 + LRU
    ("Task3_8way_LRU",       8, 0, 1000, 500, 1),
    # 任务3: 十六路组相联 + LRU (快速测试)
    ("Task3_16way_LRU",      16, 0, 500, 250, 1),
    # 额外: 直接映射兼容性测试
    ("Extra_DirectMap_LRU",  1, 0, 2000, 1000, 1),
    # 额外: 随机读写模式
    ("Extra_2way_LRU_Random", 2, 0, 1000, 500, 0),
]

REPLACE_NAMES = {0: "LRU", 1: "FIFO", 2: "Random"}

def modify_config_and_generate(way_num, replace_mode, read_num, write_num, mode, suffix):
    """修改generate_tb.py中的参数并重新生成测试文件"""
    # 读取原始脚本，修改参数
    import importlib.util

    # 直接用exec方式运行修改后的脚本
    script_path = os.path.join(os.path.dirname(__file__), 'generate_tb.py')
    with open(script_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # 修改参数
    lines = content.split('\n')
    new_lines = []
    for line in lines:
        if line.startswith('WAY_NUM = '):
            new_lines.append(f'WAY_NUM = {way_num}        # Cache路数')
        elif line.startswith('REPLACE_MODE = '):
            new_lines.append(f'REPLACE_MODE = {replace_mode}   # 替换策略')
        elif line.startswith('READ_NUM   = '):
            new_lines.append(f'READ_NUM   = {read_num} # 读取次数')
        elif line.startswith('WRITE_NUM  = '):
            new_lines.append(f'WRITE_NUM  = {write_num} # 写入次数')
        elif line.startswith('MODE = '):
            new_lines.append(f'MODE = {mode} # 读写模式')
        else:
            new_lines.append(line)

    modified = '\n'.join(new_lines)

    # 执行修改后的脚本
    exec_globals = {}
    exec(modified, exec_globals)


def main():
    print("=" * 70)
    print("  Lab7 Cache 多配置测试工具")
    print("=" * 70)
    print()

    run_sim = "--run" in sys.argv

    for config in TEST_CONFIGS:
        name, way_num, replace_mode, read_num, write_num, mode = config
        print(f"\n{'='*60}")
        print(f"  配置: {name}")
        print(f"  WAY_NUM={way_num}, REPLACE_MODE={replace_mode} ({REPLACE_NAMES[replace_mode]})")
        print(f"  操作数: {read_num}读 + {write_num}写 = {read_num+write_num} 总计")
        print(f"{'='*60}")

        # 修改generate_tb.py中的参数
        script_path = os.path.join(os.path.dirname(__file__), 'generate_tb.py')
        with open(script_path, 'r', encoding='utf-8') as f:
            content = f.read()

        lines = content.split('\n')
        new_lines = []
        for line in lines:
            if line.strip().startswith('WAY_NUM = ') and not line.strip().startswith('# WAY_NUM'):
                new_lines.append(f'WAY_NUM = {way_num}        # Cache路数')
            elif line.strip().startswith('REPLACE_MODE = ') and not line.strip().startswith('# REPLACE_MODE'):
                new_lines.append(f'REPLACE_MODE = {replace_mode}   # 替换策略')
            elif line.strip().startswith('READ_NUM   = '):
                new_lines.append(f'READ_NUM   = {read_num} # 读取次数')
            elif line.strip().startswith('WRITE_NUM  = '):
                new_lines.append(f'WRITE_NUM  = {write_num} # 写入次数')
            elif line.strip().startswith('MODE = ') and not 'MODE =' in line.split('#')[0] if False else False:
                pass
            elif line.startswith('MODE = ') and not line.startswith('# MODE'):
                new_lines.append(f'MODE = {mode} # 读写模式')
            else:
                new_lines.append(line)

        # 手动修改MODE
        for i, line in enumerate(new_lines):
            if line.strip().startswith('MODE =') and not line.strip().startswith('# MODE ='):
                if '#' in line:
                    new_lines[i] = f'MODE = {mode} # 读写模式'
                else:
                    new_lines[i] = f'MODE = {mode}'
                break

        modified = '\n'.join(new_lines)

        # 执行修改后的脚本生成文件
        try:
            exec(modified)
        except Exception as e:
            print(f"  生成失败: {e}")
            continue

        # 可选：运行仿真
        if run_sim:
            src_dir = os.path.join(os.path.dirname(__file__), 'src')
            tb_file = os.path.join(src_dir, 'cache_tb.v')

            # 检查是否有iverilog
            try:
                # 收集所有源文件
                src_files = [
                    os.path.join(src_dir, 'bram.v'),
                    os.path.join(src_dir, 'simple_cache.v'),
                    os.path.join(src_dir, 'mem.v'),
                    os.path.join(src_dir, 'mem_bram.v'),
                    os.path.join(src_dir, 'cache_tb.v'),
                ]

                cmd = ['iverilog', '-o', f'{name}_sim.vvp'] + src_files
                print(f"  编译: {' '.join(cmd)}")
                result = subprocess.run(cmd, capture_output=True, text=True)

                if result.returncode == 0:
                    print(f"  编译成功!")
                    # 运行仿真
                    run_cmd = ['vvp', f'{name}_sim.vvp']
                    print(f"  运行: {' '.join(run_cmd)}")
                    sim_result = subprocess.run(run_cmd, capture_output=True, text=True, timeout=60)

                    # 检查结果
                    if 'TEST PASSED' in sim_result.stdout:
                        print(f"  ✓ 测试通过!")
                    elif 'TEST FAILED' in sim_result.stdout:
                        print(f"  ✗ 测试失败!")
                        # 打印错误信息
                        for line in sim_result.stdout.split('\n'):
                            if 'error' in line.lower() or 'FAILED' in line:
                                print(f"    {line}")
                    else:
                        print(f"  仿真输出:")
                        for line in sim_result.stdout.split('\n')[-10:]:
                            if line.strip():
                                print(f"    {line}")
                else:
                    print(f"  编译失败:")
                    print(f"  {result.stderr[:500]}")

            except FileNotFoundError:
                print(f"  未找到iverilog，跳过仿真。请安装iverilog后使用--run选项。")
                break
            except subprocess.TimeoutExpired:
                print(f"  仿真超时!")
            except Exception as e:
                print(f"  仿真错误: {e}")

    print(f"\n{'='*70}")
    print(f"  所有配置生成完成！")
    print(f"  当前活跃配置: {TEST_CONFIGS[-1][0]}")
    print(f"{'='*70}")
    print()
    print("  提示:")
    print("    1. 使用 python generate_tb.py 单独生成当前配置")
    print("    2. 使用 python run_test.py --run 尝试仿真所有配置(需要iverilog)")
    print("    3. 修改generate_tb.py中的参数来定制测试")
    print()
    print("  测试配置说明:")
    for config in TEST_CONFIGS:
        name, way_num, replace_mode, read_num, write_num, mode = config
        mode_str = "顺序" if mode == 1 else "随机"
        print(f"    {name:30s} WAY={way_num:2d} 策略={REPLACE_NAMES[replace_mode]:6s}  "
              f"R={read_num:4d} W={write_num:4d} 模式={mode_str}")


if __name__ == '__main__':
    main()
