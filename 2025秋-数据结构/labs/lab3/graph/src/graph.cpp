#include "../include/graph.h"
#include <iostream>
#include <functional>

void graph::init(int u[], int v[], int w[])
{
    // 初始化所有顶点
    for (int i = 0; i < vertex_num; ++i)
    {
        vertex[i].head = NULL; 
        vertex[i].visited = 0; 
    }

    for (int i = 0; i < edge_num; ++i)
    {
        int from = u[i];   // 起点
        int to = v[i];     // 终点
        int weight = w[i]; // 权值

        // 边界检查
        if (from < 0 || from >= vertex_num)
            continue; 

        if (to < 0 || to >= vertex_num)
            continue; 

        // 构建邻接表节点 
        // 为当前边创建新的 Edge 节点
        struct Edge *e = new Edge();
        e->adj = to;                
        e->weight = weight;          
        e->next = vertex[from].head; 

        // 插入邻接表（头插法）
        vertex[from].head = e;
    }
}
void graph::dfs(int s)
{
    if (s < 0 || s >= vertex_num)
        return; 

    // 重置访问
    for (int i = 0; i < vertex_num; ++i)
        vertex[i].visited = 0; 

    std::function<void(int)> dfs_rec = [&](int u)
    {
        vertex[u].visited = 1; // 标志为已访问
        std::cout << u << " "; 
        // 遍历当前顶点的所有邻接顶点
        for (struct Edge *e = vertex[u].head; e != NULL; e = e->next)
        {
            int v = e->adj; // 获取邻接顶点编号
            // 条件判断
            if (e->adj >= 0 && e->adj < vertex_num && !vertex[e->adj].visited)
            {
                dfs_rec(e->adj); 
            }
        }
    };
    dfs_rec(s);
}