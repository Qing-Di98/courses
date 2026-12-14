# <center>Lab 6：完整流水线 CPU 实验报告</center>
## 一、实验目的

在lab5的基础上，结合前递模块与段间寄存器控制模块，得到一个能正常运行的完整流水线 CPU。

## 二、实验内容及实验结果

### 实验内容

##### 代码思路：
&emsp;&emsp;本次实验的的 CPU 以解决数据冒险和控制冒险为核心，通过 `Forwarding` 模块动态将 EX 段指令所需的 MEM 或 WB 段结果前递至 ALU 输入端，避免因数据依赖而停顿；同时 `SegCtrl` 模块在检测到 Load-Use 冒险（EX 段为 load 且其目标寄存器与 ID 段的源寄存器冲突）时，立即插入一个周期的流水线气泡（ stall_pc / stall_if_id 并 flush_id_ex），并在分支或跳转指令成功执行时冲刷 IF/ID 与 ID/EX 寄存器，确保控制流正确。两者协同实现了对 RAW 冒险和分支冒险的高效处理，使 CPU 在保持高吞吐量的同时保证指令执行结果的正确性。
<br>实验代码见`CPU.v`文件

### 实验结果


**任务二测试程序**：<br>
*仿真结果：*<br>
![仿真结果](figures/1.png)
*上板结果：*<br>
![](figures/3.png)

**任务四测试程序**：<br>
*仿真结果：*<br>
![仿真结果](figures/2.png)
*上板结果：*<br>
![](figures/4.png)


## 三、实验总结

&emsp;&emsp;本次实验在lab5的基础上，通过 Forwarding 模块 将 MEM 与 WB 阶段的计算结果前递至 EX 级 ALU 输入，直接旁路解决 RAW 数据冒险；同时借助 SegCtrl 模块 检测 Load‑Use 冒险（暂停 PC 与 IF/ID，清空 ID/EX）与控制冒险（分支/跳转时清空 IF/ID 和 ID/EX），从而在除少数必须插入气泡的情况外，实现每个时钟周期执行一条指令的目标，并且通过了仿真与上板测试。

