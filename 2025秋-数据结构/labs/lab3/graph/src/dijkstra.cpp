#include "../include/dijkstra.h"
#include <iostream>
void dijkstra::ssp(int s)
{

    const int INF = 1000000000; 
    int n = g.vertex_num;       // 顶点数

    // 初始化所有顶点
    for (int i = 0; i < n; ++i)
    {
        vertex[i].sure = 0;   
        vertex[i].path = -1;  
        vertex[i].dist = INF; 
    }

    // 有效性
    if (s < 0 || s >= n)
        return;
    vertex[s].dist = 0; // 源点到自己的距离为 0
    // 邻接顶点
    for (auto e = g.vertex[s].head; e != NULL; e = e->next)
    {
        int v = e->adj;             
        vertex[v].dist = e->weight; 
        vertex[v].path = s;        
    }
    vertex[s].sure = 1; 
    for (int k = 1; k < n; ++k)
    {
        int u = -1;        
        int minDist = INF; 

        for (int i = 0; i < n; ++i)
        {
            if (!vertex[i].sure && vertex[i].dist < minDist)
            {
                minDist = vertex[i].dist;
                u = i;
            }
        }
        // 剩余顶点都不可达
        if (u == -1)
            break;

        vertex[u].sure = 1;

        // 更新邻接顶点的距离
        for (auto e = g.vertex[u].head; e != NULL; e = e->next)
        {
            int v = e->adj; // 邻接顶点编号
            if (!vertex[v].sure && vertex[u].dist + e->weight < vertex[v].dist)
            {
                vertex[v].dist = vertex[u].dist + e->weight; 
                vertex[v].path = u;                         
            }
        }
    }

    // 输出
    for (int i = 0; i < n; ++i)
    {
        if (vertex[i].dist >= INF)
        {
            std::cout << s << " -> " << i << ": unreachable" << std::endl;
        }
        else
        {
            std::cout << s << " -> " << i << ": dist = " << vertex[i].dist << ", path = ";
            print(i);
            std::cout << std::endl;
        }
    }
}
void dijkstra::print(int u)
{
    if (u < 0 || u >= g.vertex_num)
        return;
    if (vertex[u].path == -1)
    {
        // 起点或无前驱
        std::cout << u;
    }
    else
    {
        print(vertex[u].path);
        std::cout << "->" << u;
    }
}