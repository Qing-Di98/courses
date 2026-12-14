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
