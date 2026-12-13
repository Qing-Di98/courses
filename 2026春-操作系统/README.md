# 操作系统（2026 春季学期）

## 1. 实验环境

| 项目 | 配置 |
| :--- | :--- |
| 实验内核 | NexOS（RISC-V 教学内核，模块划分 `arch/core/drivers/fs/lib`） |
| 运行平台 | QEMU `virt` 机器 |
| 模拟器 | `qemu-system-riscv64` |
| 交叉工具链 | `riscv64-unknown-elf-*` 或 `riscv64-linux-gnu-*` |
| 脚本依赖 | `python3`（镜像打包）；AI 分支另需 `unzip` 与 Python 包 `tokenizers` |
| 宿主系统 | Linux（推荐 Ubuntu / Debian） |

## 2. 目录结构

```
2026春-操作系统/
├── README.md
├── framework/nexos-main/        # 课程提供的 NexOS 基础框架
├── labs/
│   ├── nexos-lab1/ … nexos-lab4/
│   └── nexos-AI/                # AI 分支
├── hw/                          # 作业 1–5（Markdown 源文件与 PDF）
└── resources/                   # 第三方资料，来源见 SOURCES.md
```

各实验目录保留课程自带的 `README.md`、`Makefile`、`AGENTS.md` 与 `.gitignore`，构建与运行方式以目录内说明为准（`make` / `make fsimg` / `make qemu`）。

## 3. 实验目录说明

| 目录 | 相对基础框架的主要新增内容 |
| :--- | :--- |
| nexos-lab1 | 基础内核，另有 GPU 驱动（`kernel/drivers/gpu.c`） |
| nexos-lab2 | AI 相关路径，含 `kernel/core/ai_service.c` 与模型资产打包流程 |
| nexos-lab3 | 新增 `ai_service.c`、`memstat.h`、`mman.h`，涉及内存统计与映射接口 |
| nexos-lab4 | 新增 `bptree.c`、`fat16fs.c`、`legacyfs.c`，涉及 B+ 树与 FAT16 文件系统 |
| nexos-AI | 用户态 LLM 推理程序 `llmrun_smol` / `llmrun_qwen` 及模型资产打包 |

> 以上依据源码结构归纳，实验的具体任务与验收要求以课程发布为准。

## 4. 作业

| 作业 | 主题 |
| :--- | :--- |
| HW1 | 用户程序的构建流程：在 `user/` 新建程序并在 `Makefile` 中注册 |
| HW2 | 基础性能剖析报告 |
| HW3 | 用户地址空间与 `sbrk()` |
| HW4 | 打开文件表、RAID5 / RAID6 等简答题 |
| HW5 | NexOS 作为云端 AIOS 的系统分析 |

## 5. 未纳入版本控制的内容

- 构建产物：`build/`、`kernel.elf`、`fs.img`、编译数据库等。
- 第三方资产：交叉工具链、模型权重、`tools/tokenizers/`。
- 课程本地文档与编辑器配置。

上述内容需按各实验目录内的说明自行准备。

## 6. 学术诚信

课程对 AI 辅助有明确要求（见各实验目录下的 `AGENTS.md`）：AI 只能作为辅助工具，不能替代完成实验代码与报告，提交者须为代码的主要作者并能独立解释其实现。本仓库内容为个人学习记录，仅供参考。

## 7. 说明

第三方资料及来源见 [resources/SOURCES.md](resources/SOURCES.md)。
