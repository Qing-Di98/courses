#include "../include/dijkstra.h"
#include <iostream>
int main()
{

    int n = 15;
    int m = 20;
    int s = 1;
    int u[M] = {11, 10, 7, 5, 1, 2, 6, 3, 6, 5, 11, 7, 10, 6, 3, 1, 2, 4, 4, 12};
    int v[M] = {2, 14, 14, 1, 11, 12, 9, 7, 11, 2, 3, 2, 9, 2, 14, 8, 14, 8, 13, 3};
    int w[M] = {50, 50, 60, 80, 60, 70, 30, 30, 90, 70, 100, 100, 40, 40, 20, 90, 30, 20, 70, 70};
    //std::cin>>n>>m>>s;
    //for(int i=0;i<m;i++)
        //std::cin>>u[i]>>v[i]>>w[i];

    std::cout << "--------------------------" << std::endl;
    std::cout << "travelsal" << std::endl;
    std::cout << "--------------------------" << std::endl;
    graph g(n, m);
    g.init(u, v, w);
    g.dfs(s);
    std::cout << std::endl << std::endl;

    dijkstra dij(g);
    std::cout <<"--------------------------" << std::endl;
    std::cout << "dijkstra" << std::endl;
    std::cout << "--------------------------" << std::endl;
    dij.ssp(s);
}