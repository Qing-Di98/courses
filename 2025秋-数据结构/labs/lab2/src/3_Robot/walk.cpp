#include "walk.h"

namespace DATA_STRUCTURE
{

void walk::print_para()
{
    std::cout << steps << std::endl;
    for (int i = 0; i < gold_num; i++)
    {
        std::cout << *(gold + 2 * i) << " " << *(gold + 2 * i + 1) << " " << *(gold_value + i) << std::endl;
    }
}

int walk::compute_distance(int i, int x, int y)
{
    // TODO
    return (abs(*(gold + 2 * i) - x) + 1) / 2 + (abs(*(gold + 2 * i + 1) - y) + 1) / 2;
}

int walk::get_value()
{
    int max_value = 0;
    // TODO
    q.clear();

    // 初始
    element start;
    start.x = 0;
    start.y = 0;
    start.steps = 0;
    start.value = 0;
    start.get_gold.clear();
    q.push(start);

    // BFS
    while (!q.empty())
    {
        //处理当前状态
        element curr = q.top();
        q.pop();

        if (curr.value > max_value)
        {
            max_value = curr.value;
        }
        if (curr.steps == steps)
        {
            continue;
        }
        for (int idx = 0; idx < gold_num; idx++)
        {
            // 避免重复收集
            if (curr.get_gold.find(idx))
            {
                continue;
            }
            // 步数限制
            int resteps = compute_distance(idx, curr.x, curr.y);
            int tosteps = curr.steps + resteps;
            if (tosteps <= steps)
            {
                element new_state;
                // 更新状态
                new_state.x = *(gold + 2 * idx);     
                new_state.y = *(gold + 2 * idx + 1); 
                new_state.steps = tosteps;
                new_state.value = curr.value + *(gold_value + idx);
                new_state.get_gold = curr.get_gold;
                new_state.get_gold.insert(idx);
                q.push(new_state);
            }
        }
    }
    return max_value;
}
}