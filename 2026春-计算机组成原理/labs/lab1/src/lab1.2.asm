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
