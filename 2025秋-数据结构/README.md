# 数据结构（2025 秋季学期）

## 1. 实验环境

| 项目 | 配置 |
| :--- | :--- |
| 开发语言 | C++17（lab2 另含 C 语言源文件） |
| 构建工具 | CMake：lab1 要求 ≥ 3.28，lab2 与 lab3 要求 ≥ 3.14 |
| 依赖 | 仅 C++ 标准库 |
| 编译器 | 任意支持 C++17 的编译器（GCC / Clang / MSVC） |

## 2. 目录结构

```
2025秋-数据结构/
├── README.md
├── labs/
│   ├── lab1/                      # 2048 小游戏
│   │   ├── CMakeLists.txt
│   │   ├── include/               # Game、GameBoard、GameRender、InputHandler
│   │   └── src/
│   ├── lab2/                      # 线性结构及其应用
│   │   ├── CMakeLists.txt
│   │   ├── include/               # list、queue、stack、unordered_set
│   │   └── src/
│   │       ├── structures/        # 队列、栈、无序集合的实现
│   │       ├── 1_Test/            # 结构功能测试
│   │       ├── 2_Expression/      # 表达式求值
│   │       └── 3_Robot/           # 机器人行走取值
│   └── lab3/
│       ├── CMakeLists.txt
│       ├── BinaryTree/            # 二叉树、表达式二叉树、哈夫曼树
│       └── graph/                 # 图的存储与遍历、Dijkstra 最短路
├── hw/
│   ├── hw6/                       # HW6.md、HW6.pdf 与配图
│   ├── hw8/
│   └── hw9/
└── resources/                     # 第三方资料，来源见 SOURCES.md
```

## 3. 实验内容

| 目录 | 主要模块 | 涉及内容 |
| :--- | :--- | :--- |
| lab1 | Game、GameBoard、GameRender、InputHandler | 控制台 2048 小游戏：棋盘合并与胜负判定、键盘输入处理、字符界面渲染 |
| lab2 | list、queue、stack、unordered_set | 线性表、队列、栈与无序集合的模板实现，以及三个应用子项目：结构功能测试、表达式求值（`calculator`）、机器人行走取值（`walk`） |
| lab3 | BinaryTree、ExpressionBinaryTree、HuffmanTree | 由中序与前序序列重建二叉树及遍历、表达式二叉树求值、哈夫曼树构造与编码 |
| lab3 | graph、dijkstra | 图的邻接存储与遍历、Dijkstra 单源最短路 |

## 4. 作业

| 目录 | 内容 |
| :--- | :--- |
| hw6 | 选择题、图的邻接表存储与深度优先遍历 |
| hw8 | 平衡二叉树（AVL）的结点定义与调整 |
| hw9 | 散列表构造与线性探测法 |

已归档作业为 hw6、hw8、hw9，其余作业未收录。

## 5. 复现方式

```shell
# lab1
cmake -S labs/lab1 -B build/lab1 && cmake --build build/lab1
# lab2（含 structures、1_Test、2_Expression、3_Robot 四个可执行目标）
cmake -S labs/lab2 -B build/lab2 && cmake --build build/lab2
# lab3（含 BinaryTreeDemo、GraphDemo 两个目标）
cmake -S labs/lab3 -B build/lab3 && cmake --build build/lab3
```

lab1 的 `main.cpp` 直接启动游戏；lab2、lab3 的各子项目编译后在对应构建目录生成可执行文件。

## 6. 说明

- 本目录只收录源材料，构建产物与 IDE 配置未纳入版本控制。
- 第三方资料及来源见 [resources/SOURCES.md](resources/SOURCES.md)。
- Markdown 与 PDF 中的个人标识已移除。
