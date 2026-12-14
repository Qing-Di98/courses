#include <stdio.h>
#include <stdint.h>

#define INPUT_N_ADDR 0x3100
#define INPUT_M_ADDR 0x3101
#define RESULT_ADDR 0x3200

int16_t memory[0x4000]; // 模拟LC-3内存

// 递归计算路径总数
int16_t routes(int16_t i, int16_t j)
{
    if (i == 0 || j == 0)
    {
        return 1;
    }
    return routes(i - 1, j) + routes(i, j - 1);
}

// 计算推荐值
void compute_recommendation()
{
    int16_t N = memory[INPUT_N_ADDR];
    int16_t M = memory[INPUT_M_ADDR];

    int16_t steps = N + M;              // Steps(i,j) = i + j
    int16_t route_count = routes(N, M); // 计算路径总数
    int16_t recommendation = route_count * 5 - steps;

    memory[RESULT_ADDR] = recommendation;
}

// 测试用例
void run_test(int16_t N, int16_t M)
{
    memory[INPUT_N_ADDR] = N;
    memory[INPUT_M_ADDR] = M;
    compute_recommendation();
    printf("(%d,%d): Steps=%d, Routes=%d, Result=%d\n",
           N, M, N + M, routes(N, M), memory[RESULT_ADDR]);
}

int main()
{
    printf("=== Sakiko配送系统测试 ===\n");

    // 遍历所有可能的坐标组合(0-5)
    for (int N = 0; N <= 5; N++)
    {
        for (int M = 0; M <= 5; M++)
        {
            run_test(N, M);
        }
    }

    return 0;
}