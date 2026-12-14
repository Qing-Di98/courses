## <center>Lab 1 报告</center>


### 实验目的与内容

>  通过一些简单的编程设计熟悉 RISC 指令集的部分指令及编码格式，以便后续在硬件层面上实现这些指令。

### 任务一
#### 代码
```
    addi x3, x0, 1      # 默认结果为1 (N=1或2)
    addi x4, x0, 2      # 常量2用于比较
    beq  x2, x4, done   # 若N==2，返回1
    blt  x2, x4, done   # 若N==1，返回1

    # 初始化前两项
    addi x5, x0, 1      
    addi x6, x0, 1      
    addi x7, x2, -2     # 循环次数 = N-2

loop:
    add  x8, x5, x6     # c = a + b
    add  x5, x6, x0     # a = b
    add  x6, x8, x0     # b = c
    addi x7, x7, -1     # 循环计数减1
    bne  x7, x0, loop   # 若计数不为0，继续循环
    add  x3, x6, x0     # 结果存入R3

done:
    # 程序结束，结果在R3中
```
初始化前两项为1，从第3项开始循环N-2次，每次将当前两项相加得到下一项，并更新前两项。循环结束后当前项即为第N项。对于N=1或2，直接返回1。
#### coe文件
```coe
memory_initialization_radix  = 16;
memory_initialization_vector =
00100193
00200213
02410663
02414463
00100293
00100313
ffe10393
00628433
000302b3
00040333
fff38393
fe0398e3
000301b3
```
### 任务二
#### 代码
```
# 输出：R3 高32位，R4 低32位

    addi x3, x0, 0      
    addi x4, x0, 1      
    addi x5, x0, 2      
    beq  x2, x5, done   
    blt  x2, x5, done   

    # 初始化前两项 
    addi x6, x0, 0      # a_high 
    addi x7, x0, 1      # a_low  
    addi x8, x0, 0      # b_high 
    addi x9, x0, 1      # b_low  
    addi x10, x2, -2    # N-2

loop: 
    add  x11, x7, x9    # c_low  = a_low + b_low
    sltu x12, x11, x7   # (c_low < a_low) ? 1 : 0
    add  x13, x6, x8    # c_high = a_high + b_high
    add  x13, x13, x12  # c_high += 进位

    #  a = b
    add  x6, x8, x0     
    add  x7, x9, x0    
    #  b = c
    add  x8, x13, x0
    add  x9, x11, x0

    addi x10, x10, -1   
    bne  x10, x0, loop  

    # 结果存入R3,R4
    add  x3, x8, x0
    add  x4, x9, x0

done:
    # 程序结束
```
加法时先计算低32位和 `c_low = a_low + b_low`，然后通过比较 `c_low < a_low` 检查是否产生进位（若无符号加法溢出则进位为1）。再计算高32位和 `c_high = a_high + b_high`，最后加上进位。更新前两项并重复循环，最终将结果的高32位存入R3、低32位存入R4。
#### coe文件
```coe
memory_initialization_radix  = 16;
memory_initialization_vector =
00000193
00100213
00200293
04510663
04514463
00000313
00100393
00000413
00100493
ffe10513
009385b3
0075b633
008306b3
00c686b3
00040333
000483b3
00068433
000584b3
fff50513
fc051ee3
000401b3
00048233
```

### 总结

> 本次实验任务通过使用RARS / RISC-V 汇编代码进行斐波拉契数列的求值编程，在这次实验中我熟悉了对应汇编代码的使用。
