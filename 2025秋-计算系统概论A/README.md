# 计算系统概论A（2025 秋季学期）

## 1. 实验环境

| 项目 | 配置 |
| :--- | :--- |
| 指令集 | LC-3 |
| 汇编与调试 | 课程指定的 LC-3 汇编器与模拟器（版本以课程发布为准） |
| 描述语言 | LC-3 汇编；lab6 为 C 语言 |
| C 编译器 | 任意支持 C11 的编译器（GCC / Clang / MSVC） |

## 2. 目录结构

```
2025秋-计算系统概论A/
├── README.md
├── labs/
│   ├── lab3/
│   │   ├── src/lab3.asm           # 模 7 计算器
│   │   └── report.pdf
│   ├── lab4/
│   │   ├── src/lab4.asm           # 递归路径计数
│   │   ├── report.md / report.pdf
│   │   └── figures/
│   ├── lab5/
│   │   ├── src/lab5.asm           # TRAP x30 缓冲区溢出
│   │   ├── report.md / report.pdf
│   │   └── figures/
│   └── lab6/
│       └── src/lab1.c … lab4.c    # 用 C 模拟 LC-3 的四个小题
└── resources/                     # 第三方资料，来源见 SOURCES.md
```

## 3. 实验内容

| 目录 | 涉及内容 |
| :--- | :--- |
| lab3 | 模 7 计算器：以有限状态机实现二进制数对 7 取余，通过 `TRAP x23` 读入字符并判断结束符 |
| lab4 | 递归路径计数：用栈实现递归子程序，计算 N×M 网格中从起点到终点的路径总数 |
| lab5 | `TRAP x30` 缓冲区溢出：构造 20 字节载荷覆盖 `PUTSP` 中断服务例程，将控制流劫持至 `x4000` |
| lab6 | 用 C 语言模拟 LC-3 内存与指令语义，四个小题：条件传送的分支实现、Hofstadter Q 序列、二进制输入求和、递归路径计数 |

## 4. 复现方式

1. lab3–lab5：使用课程工具汇编并加载 `src/*.asm`；lab4 与 lab5 需按报告说明在指定内存地址预置输入（lab4 的输入位于 `x3100`、`x3101`，lab5 需预置被劫持例程所在地址）。
2. lab6：

   ```shell
   gcc -std=c11 labs/lab6/src/lab1.c -o lab1 && ./lab1
   ```

   `lab2.c` 与 `lab4.c` 以 `memory[]` 数组模拟 LC-3 存储，输入输出地址见各文件头部的宏定义。

## 5. 说明

- lab1、lab2 的汇编与报告未归档。
- lab3 仅有 PDF 报告，无 Markdown 源文件。
- lab5 属于课程设计的漏洞演示实验，用于理解 LC-3 的陷阱机制与缓冲区溢出原理，不作其他用途。
- 本目录只收录源材料；Markdown 与 PDF 中的个人标识已移除。
- 第三方资料及来源见 [resources/SOURCES.md](resources/SOURCES.md)。
