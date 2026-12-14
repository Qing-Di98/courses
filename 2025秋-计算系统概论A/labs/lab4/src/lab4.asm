.ORIG x3000
; 加载输入N(x3100)、M(x3101)，保存原始值防递归覆盖
LDI R0, INPUT_N   ; R0 = N
LDI R1, INPUT_M   ; R1 = M
ST R0, TEMP_N     ; 存原始N
ST R1, TEMP_M     ; 存原始M

; 初始化栈指针（R6=栈起始地址x6000）
LD R6, STACK

; 调用递归函数算Routes(N,M)，结果存R2
JSR ROUTES

; 计算推荐值：Recommendation = Routes×5 - (N+M)
; 1. 算Steps = 原始N + 原始M
LD R3, TEMP_N     ; R3 = 原始N
LD R4, TEMP_M     ; R4 = 原始M
AND R5, R5, #0    ; 清空R5
ADD R5, R3, R4    ; R5 = Steps

; 2. 算Routes×5（5次加法模拟）
AND R3, R3, #0    ; 清空R3
ADD R3, R3, R2    ; ×1
ADD R3, R3, R2    ; ×2
ADD R3, R3, R2    ; ×3
ADD R3, R3, R2    ; ×4
ADD R3, R3, R2    ; ×5

; 3. 补码减法求最终值
NOT R5, R5        ; 取-Steps补码
ADD R5, R5, #1
ADD R3, R3, R5    ; R3 = 推荐值

; 结果存x3200
STI R3, RESULT

; 程序终止
TRAP x25


; 递归函数：ROUTES(a,b)，输入R0=a/R1=b，输出R2=路径数
ROUTES
; 基准情况：a=0或b=0 → 返回1
ADD R0, R0, #0
BRz BASE_CASE
ADD R1, R1, #0
BRz BASE_CASE

; 压栈：R7(返回地址)→R0(a)→R1(b)
ADD R6, R6, #-1
STR R7, R6, #0
ADD R6, R6, #-1
STR R0, R6, #0
ADD R6, R6, #-1
STR R1, R6, #0

; 递归算Routes(a-1,b)，结果存栈
LDR R0, R6, #1
ADD R0, R0, #-1
LDR R1, R6, #0
JSR ROUTES
ADD R6, R6, #-1
STR R2, R6, #0

; 递归算Routes(a,b-1)，合并结果
LDR R0, R6, #2
LDR R1, R6, #1
ADD R1, R1, #-1
JSR ROUTES
LDR R4, R6, #0
ADD R6, R6, #1
ADD R2, R4, R2

; 弹栈恢复：R1→R0→R7
LDR R1, R6, #0
ADD R6, R6, #1
LDR R0, R6, #0
ADD R6, R6, #1
LDR R7, R6, #0
ADD R6, R6, #1
RET


; 基准情况处理：返回1
BASE_CASE
AND R2, R2, #0
ADD R2, R2, #1
RET


; 数据区
STACK   .FILL x6000   ; 栈起始地址
INPUT_N .FILL x3100   ; N输入地址
INPUT_M .FILL x3101   ; M输入地址
TEMP_N  .BLKW 1       ; 存原始N
TEMP_M  .BLKW 1       ; 存原始M
RESULT  .FILL x3200   ; 结果地址
.END