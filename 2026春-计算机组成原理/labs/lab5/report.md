# <center>Lab 5：无冒险流水线 CPU 实验报告</center>
## 一、实验目的

将上一次实验设计的 CPU 流水化，形成一个不考虑冒险的流水线 CPU。

## 二、实验内容及实验结果

### 任务 1：写优先的寄存器堆

1.
```c
module REGFILE (
    input                   [ 0 : 0]        clk,

    input                   [ 4 : 0]        rf_ra0,      // 读地址1
    input                   [ 4 : 0]        rf_ra1,      // 读地址2
    input                   [ 4 : 0]        rf_wa,       // 写地址
    input                   [ 0 : 0]        rf_we,       // 写使能信号
    input                   [31 : 0]        rf_wd,       // 写数据

    output                  [31 : 0]        rf_rd0,      // 读数据1
    output                  [31 : 0]        rf_rd1       // 读数据2
);

    reg [31 : 0] reg_file [0 : 31];

    // 初始化寄存器，全部清零
    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            reg_file[i] = 0;
    end

    // 时序逻辑：时钟上升沿写寄存器
    always @(posedge clk) begin
        if(rf_we && rf_wa != 5'd0) begin
            reg_file[rf_wa] <= rf_wd;
        end
    end
    // 组合逻辑：读寄存器，写优先判断
    // 读端口0
    assign rf_rd0 = (rf_we && (rf_ra0 == rf_wa) && (rf_wa != 5'd0)) ? rf_wd : reg_file[rf_ra0];
    
    // 读端口1
    assign rf_rd1 = (rf_we && (rf_ra1 == rf_wa) && (rf_wa != 5'd0)) ? rf_wd : reg_file[rf_ra1];

endmodule
```

2.思考题
若寄存器堆不使用写优先，则最后两条 `add` 指令在 ID 阶段读取到的寄存器值为旧值：

- `add x4, x1, x2` 读取时，`x1` 已更新为 10，但 `x2` 仍为初始值 2（因为 `addi x2, x0, 20` 的写回尚未发生），故 `x4 = 10 + 2 = 12`。
- `add x5, x2, x3` 读取时，`x2` 已更新为 20，但 `x3` 仍为初始值 3，故 `x5 = 20 + 3 = 23`。

### 任务 2：无冒险流水线

代码设计思路：
1. **五阶段划分**：将数据通路拆分为 IF（取指）、ID（译码）、EX（执行）、MEM（访存）、WB（写回）五个阶段，每阶段之间插入参数化的 `PipelineReg` 段间寄存器。该寄存器支持同步复位、全局使能、`stall`（暂停）和 `flush`（清空），用于传递控制信号与数据。

2. **写优先寄存器堆**：为解决写后读冒险，`REGFILE` 采用写优先模式。

3. **分支与跳转处理**：分支（`beq`/`bne` 等）和跳转（`jal`/`jalr`）指令在 EX 阶段完成条件判断和目标地址计算。分支模块 `BRANCH` 输出 `npc_sel`（2 位），同时产生 `flush` 信号，清空 IF/ID 和 ID/EX 段间寄存器（插入 NOP），并将正确目标地址反馈给 PC 选择器，消除控制冒险。

4. **完整指令集支持**：译码器 `DECODER` 新增 `jump_en` 输出，`br_type` 扩展为 4 位。所有 RV32I 指令（算术逻辑、立即数、分支跳转、访存 `lb/lh/lw/lbu/lhu/sb/sh/sw` 及伪指令 `nop`）均能正确译码并流水执行。

5. **访存与写回**：`SLU` 模块在 MEM 阶段处理非对齐访存的数据扩展与拼接；WB 阶段通过 `MUX2` 四选一选择器将 ALU 结果、访存数据、PC+4 或 0 写回寄存器堆。

6. **Commit 信号流水**：调试信号 `commit` 从 IF 阶段产生（始终为 1），经过各级段间寄存器最终在 WB 阶段输出，确保上板调试时指令完成信息的同步性。

具体代码见`CPU.v`文件，由于写此次报告时已完成lab6，故采用lab6代码。

**测试程序一**：<br>
*仿真结果：*<br>
![仿真结果](figures/3.png)
*上板结果：*<br>
![](figures/1.png)

**测试程序二**：<br>
*仿真结果：*<br>
![仿真结果](figures/4.png)
*上板结果：*<br>
![](figures/2.png)


## 三、实验总结

&emsp;&emsp;本次实验将单周期CPU扩展为五级流水线（IF、ID、EX、MEM、WB），通过参数化段间寄存器实现指令并行执行；采用写优先寄存器堆解决RAW冒险，分支与跳转指令在EX阶段产生flush信号清空前两级流水线以消除控制冒险，支持全部RV32I指令和nop，commit信号流水传递至WB段输出。测试表明流水线CPU能正确运行测试程序，为后续数据前递和完整冒险处理奠定了基础。

