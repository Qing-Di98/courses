; 模7计算器
.ORIG x3000

AND R2, R2, #0          ; 初始化余数状态为0
BRnzp READ

READ
    TRAP x23            ; 读取字符到R0
    BRnzp CHECK

CHECK
    ; 检查是否为结束符'y'
    LD R1, Y_CHAR
    NOT R1, R1
    ADD R1, R1, #1
    ADD R3, R0, R1
    BRz OUTPUT

    ; 检查是否为'0'
    LD R1, ZERO_CHAR
    NOT R1, R1
    ADD R1, R1, #1
    ADD R3, R0, R1
    BRz BIT_0

    ; 检查是否为'1'
    LD R1, ONE_CHAR
    NOT R1, R1
    ADD R1, R1, #1
    ADD R3, R0, R1
    BRz BIT_1

    BRnzp READ           ; 忽略无效字符

BIT_0
    AND R1, R1, #0      ; 输入位设为0
    BRnzp CALC

BIT_1
    AND R1, R1, #0
    ADD R1, R1, #1      ; 输入位设为1

CALC
    ADD R3, R2, R2      ; 状态×2
    ADD R3, R3, R1      ; 加输入位
    LD R4, MOD_7
    NOT R4, R4
    ADD R4, R4, #1      ; -7
    ADD R5, R3, R4      ; 测试是否≥7
    BRn STORE
    ADD R3, R5, #0      ; 减去7

STORE
    ADD R2, R3, #0      ; 更新状态
    BRnzp READ

OUTPUT
    LD R1, ZERO_CHAR    ; '0'的ASCII码
    ADD R0, R2, R1      ; 转换为ASCII
    TRAP x21            ; 输出结果
    HALT                ; 结束程序

; 常量
ZERO_CHAR .FILL x30
ONE_CHAR  .FILL x31
Y_CHAR    .FILL x79
MOD_7     .FILL #7

.END      