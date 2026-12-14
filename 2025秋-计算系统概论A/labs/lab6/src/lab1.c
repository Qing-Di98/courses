#include <stdio.h>
#include <stdint.h>

// 分支实现：cond ? val1 : val2
int16_t conditional_move_branch(int16_t R0, int16_t R1, int16_t R2)
{
    if (R0 == 1)
    {
        return R1; // cond=1返回val1
    }
    else
    {
        return R2; // cond=0返回val2
    }
}

// 位掩码实现：mask = -cond
int16_t conditional_move_mask(int16_t R0, int16_t R1, int16_t R2)
{
    int16_t mask = -R0;                // cond=0→mask=0, cond=1→mask=-1
    return (R1 & mask) | (R2 & ~mask); // 掩码选择
}

// 测试分支版本
void test_branch_version()
{
    printf("=== 分支实现测试 ===\n");
    printf("测试1: %d\n", conditional_move_branch(0, 5, 9));   // 期望9
    printf("测试2: %d\n", conditional_move_branch(1, 5, 9));   // 期望5
    printf("测试3: %d\n", conditional_move_branch(1, -3, 4));  // 期望-3
    printf("测试4: %d\n", conditional_move_branch(0, -7, -2)); // 期望-2
}

// 测试掩码版本
void test_mask_version()
{
    printf("\n=== 位掩码实现测试 ===\n");
    printf("测试1: %d\n", conditional_move_mask(0, 5, 9));   // 期望9
    printf("测试2: %d\n", conditional_move_mask(1, 5, 9));   // 期望5
    printf("测试3: %d\n", conditional_move_mask(1, -3, 4));  // 期望-3
    printf("测试4: %d\n", conditional_move_mask(0, -7, -2)); // 期望-2

    printf("\n--- 掩码验证 ---\n");
    printf("cond=0 → mask=%d (0x%04X)\n", -0, (uint16_t)(-0));
    printf("cond=1 → mask=%d (0x%04X)\n", -1, (uint16_t)(-1));
}

int main()
{
    test_branch_version();
    test_mask_version();
    return 0;
}