#include <stdio.h>

int main()
{
    int sum = 0, cnt = 0, val = 0;
    char c;

    // 读取二进制输入直到'y'
    while ((c = getchar()) != 'y' && c != 'Y')
    {
        if (c == '0' || c == '1')
        {
            val = val * 2 + (c - '0'); // 每3位一组转换为八进制值
            if (++cnt == 3)
            {
                sum += val; // 累加八进制数字
                cnt = val = 0;
            }
        }
    }

    // 处理剩余不足3位的部分
    if (cnt > 0)
    {
        while (cnt++ < 3)
            val *= 2; // 左侧补0
        sum += val;
    }

    printf("%d\n", sum % 7); // 输出结果
    return 0;
}