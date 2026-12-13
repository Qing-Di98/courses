# 数字逻辑实验（2025 秋季学期）

## 1. 实验环境

| 项目 | 配置 |
| :--- | :--- |
| 开发工具 | Xilinx Vivado 2023.1（64-bit） |
| 目标器件 | `xc7a35tfgg484-1`（Artix-7 35T） |
| 板卡 | FPGAOL ZYNQ，公共约束见 [board/fpgaol_zynq.xdc](board/fpgaol_zynq.xdc)（v2.1，100 MHz 系统时钟，LVCMOS33） |
| 描述语言 | Verilog HDL |

## 2. 目录结构

```
2025秋-数字逻辑实验/
├── README.md
├── board/fpgaol_zynq.xdc        # 板卡引脚与时钟约束
├── labs/
│   └── labN/
│       ├── src/                 # 设计源码
│       ├── sim/                 # 测试平台
│       ├── constrs/             # 工程约束
│       └── report.md            # 实验报告（仅 lab8，附 PDF）
├── hw/hw1/                      # 作业 1
└── resources/                   # 第三方资料，来源见 SOURCES.md
```

## 3. 实验内容

| 目录 | 主要模块 | 涉及内容 |
| :--- | :--- | :--- |
| lab2 | Counter、CountOnes、GrayCounter、s1、s2 | 计数器、格雷码、组合逻辑 |
| lab3 | Counter、se、segment、Top | 数码管译码与显示 |
| lab4 | add3、adder2bit、encode | 加法器与编码器 |
| lab5 | CoinMechine、Regfile、TIMER | 状态机、寄存器堆、定时器 |
| lab6 | adder、adderpp、ALU、Shifter | ALU 与移位器 |
| lab7 | MUL、MULp、MULpp、mul_comb、adder16 | 乘法器的组合与时序实现 |
| lab8 | Send、Receive、Uart_test、Top 等 | UART 收发与顶层集成 |

> 模块名称取自源码文件名，实验的具体任务与验收要求以课程发布为准。

## 4. 复现方式

1. 在 Vivado 2023.1 中新建工程，器件选择 `xc7a35tfgg484-1`。
2. 将对应实验的 `src/` 加入 Design Sources，`sim/` 加入 Simulation Sources，`constrs/` 加入 Constraints。
3. 板卡公共约束可从 `board/fpgaol_zynq.xdc` 导入。
4. 仿真可直接运行 `sim/` 下的测试平台；上板需综合、实现后生成比特流下载。

## 5. 实验报告

模板见 [templates/数字逻辑实验报告模板.md](../templates/数字逻辑实验报告模板.md)，同目录提供 docx 版本。lab8 目录内附一份完整报告（Markdown 源文件与 PDF）。

## 6. 说明

- 本目录只收录源材料，Vivado 工程缓存、比特流与综合实现报告未纳入版本控制。
- 第三方资料及来源见 [resources/SOURCES.md](resources/SOURCES.md)。
