# 计算机组成原理（2026 春季学期）

## 1. 实验环境

| 项目 | 配置 |
| :--- | :--- |
| 指令集 | RISC-V（RV32I） |
| 仿真框架 | COD25 Simulation Framework：CMake ≥ 3.20、C++23、Verilator（缺 `fmt` 时安装 `libfmt-dev`） |
| 开发工具 | Xilinx Vivado 2023.1（64-bit） |
| 目标器件 | `xc7a35tfgg484-1`（Artix-7 35T），板卡 FPGAOL ZYNQ，公共约束见 [board/constraints.xdc](board/constraints.xdc) |
| 描述语言 | Verilog HDL |
| 汇编工具 | RARS（RISC-V 汇编器与模拟器） |
| 仿真器（lab7） | Icarus Verilog（`iverilog` / `vvp`） |

## 2. 目录结构

```
2026春-计算机组成原理/
├── README.md
├── board/constraints.xdc          # 板卡公共约束
├── framework/
│   ├── cod25-sim/                 # 课程仿真框架：app、include、vsrc/top.v 与内存模型
│   └── vsrc/                      # 上板支持代码：TOP、MEM、PDU（含 UART 与调试输出）
├── labs/
│   └── labN/
│       ├── src/                   # 设计源码
│       ├── sim/                   # 测试平台（lab2）
│       ├── constrs/               # 工程约束（lab2）
│       ├── test/                  # 测试用汇编与 .coe 初始化文件
│       ├── figures/               # 报告配图
│       ├── starter/               # 课程起始代码（lab7）
│       ├── scripts/               # 测试平台生成与批量测试脚本（lab7）
│       ├── legacy/                # 早期迭代版本（lab7，仅作过程记录）
│       └── report.md / report.pdf # 实验报告
├── hw/HW2…HW5.{md,pdf}            # 书面作业
└── resources/                     # 第三方资料，来源见 SOURCES.md
```

## 3. 实验内容

| 目录 | 主要模块 | 涉及内容 |
| :--- | :--- | :--- |
| lab1 | lab1.1.asm、lab1.2.asm、lab11.coe、lab12.coe | RISC-V 汇编与机器码：斐波那契数列的 32 位实现与 64 位（高低双寄存器）实现，及对应 `.coe` 初始化文件 |
| lab2 | ALU、RegFile、Top | 32 位 ALU、32×32 寄存器堆（双读单写、`x0` 恒为 0）与顶层模块，附测试平台 |
| lab3 | CPU、Decoder、MUX1、PC、REGFILE、ALU | 简单单周期 CPU，支持 RV32I 基础指令；ALU 模块复用 lab2 的实现 |
| lab4 | CPU | 完整单周期 CPU，单文件实现完整 RV32I 数据通路 |
| lab5 | ALU、BRANCH、DECODER、MUX、MUX2、NPCMUX、PC、PipelineReg、RF、SLU | 无冒险流水线 CPU，模块化实现，停顿信号恒为 0 |
| lab6 | CPU | 完整流水线 CPU，含前递（Forwarding）与段间控制（SegCtrl） |
| lab7 | simple_cache、mem、mem_bram、bram、cache_tb | N 路组相连 Cache：支持 1/2/4/8/16 路、LRU / FIFO / 伪随机替换、写回写分配，Tag 与 Data 均用 BRAM 并行访问 |

## 4. 复现方式

1. **框架仿真。** 将 `labs/labN/src/*.v` 复制到 `framework/cod25-sim/vsrc/your_vsrc/`（头文件放 `vsrc/your_include/`），新建 `mem/` 目录并放入 `labs/labN/test/` 下的 `.coe` 文件（每行一个 8 位十六进制值，文件尾需空行），按 [framework/cod25-sim/README.md](framework/cod25-sim/README.md) 修改 `include/configs.hpp` 与 `vsrc/configs/configs.vh`，然后执行：

   ```shell
   cmake -B build && cmake --build build && ./build/sim
   ```

2. **lab2 单元仿真。** 用 Vivado 或任意 Verilog 仿真器运行 `labs/lab2/sim/` 下的测试平台。

3. **lab7。** 脚本会自动切换到 `labs/lab7` 目录，可用环境变量 `IVERILOG`、`VVP` 指定仿真器可执行文件路径：

   ```shell
   python scripts/gen_and_test.py 4 0        # 按路数与替换策略改写参数并生成 mem_bram.v、cache_tb.v
   python scripts/run_perf_tests.py          # 批量编译仿真并输出 perf_results.csv
   ```

   `perf_results.txt` 为一次 MODE=1（伪顺序读写）批量测试的记录。

4. **上板。** 在 Vivado 2023.1 中新建工程，器件选择 `xc7a35tfgg484-1`，将 `labs/labN/src/`、`framework/vsrc/`（`TOP.v` 及其 `MEM`、`PDU` 子模块）加入设计源，`board/constraints.xdc` 加入约束，综合实现后生成比特流下载。

## 5. 说明

- 本目录只收录源材料：Vivado 工程文件（`.xpr`）、IP 工程、比特流、波形与缓存均未纳入版本控制，可由源码与约束重建。
- lab3 报告仅有 PDF；作业 1 未归档。
- 课程提供的仿真框架与上板支持代码版权归课程组所有，来源见 [resources/SOURCES.md](resources/SOURCES.md)。
- Markdown 与 PDF 中的个人标识已移除。
