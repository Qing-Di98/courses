#include <stdio.h>
#include <stdint.h>

#define INPUT_ADDR 0x3100
#define OUTPUT_ADDR 0x3101
#define Q_BASE 0x3000

int16_t memory[0x4000]; // 模拟LC-3内存

// 计算Hofstadter Q序列
void compute_hofstadter_q()
{
    int16_t n = memory[INPUT_ADDR];

    if (n <= 2)
    { // 基础情况
        memory[OUTPUT_ADDR] = 1;
        return;
    }

    // 初始化
    memory[Q_BASE] = 1;     // Q[1]
    memory[Q_BASE + 1] = 1; // Q[2]

    // 迭代计算Q[3]到Q[n]
    for (int i = 3; i <= n; i++)
    {
        int16_t q1 = memory[Q_BASE + i - 2];
        int16_t v1 = memory[Q_BASE + (i - q1) - 1];

        int16_t q2 = memory[Q_BASE + i - 3];
        int16_t v2 = memory[Q_BASE + (i - q2) - 1];

        memory[Q_BASE + i - 1] = v1 + v2;
    }

    memory[OUTPUT_ADDR] = memory[Q_BASE + n - 1];
}

// 测试用例
void test()
{
    int cases[] = {1, 2, 5, 10, 100};
    for (int i = 0; i < 5; i++)
    {
        memory[INPUT_ADDR] = cases[i];
        compute_hofstadter_q();
        printf("Q(%d) = %d\n", cases[i], memory[OUTPUT_ADDR]);
    }
}

int main()
{
    test();
    return 0;
}