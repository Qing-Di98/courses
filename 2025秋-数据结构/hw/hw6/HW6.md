### 1. D D
### 2.(2) ![](1.jpg)
### 2.(3) ![](2.jpg)
### 2.(4) ![](3.jpg)
### 3.2
```c
#include<iostream>
#define maxn 100
using namespace std;
typedef struct node
{
    int data;
    struct node *next;
} Node;

void DFS(Node *V[], int d)
{
    Node *p;
    int visit[maxn];
    for (int i = 0; i < maxn; i++)
        visit[i] = 0;
    int Stack[maxn];
    int top = 0;
    cout << d;
    Stack[top++] = d;
    visit[d] = 1;
    while (top > 0)
    {
        p = V[Stack[top - 1]];
        int t = -1;
        while (p)
        {
            if (!visit[p->data])
            {
                t = p->data;
            }
            p = p->next;
        }
        if (t == -1)//该点没有未被访问的邻接点
            top--;
        else
        {
            cout << " "<<t;
            Stack[top++] = t;
            visit[t] = 1;
        }
    }
    cout << endl;
}

```
### 3.5
```c
#include<iostream>
#include<string>
#include<cstring>
using namespace std;
#define MaxSize 100
using namespace std;
typedef struct ArcNode
{
    int adjvex;                 
    struct ArcNode *nextarc;   
    int info;                 
}ArcNode;

typedef struct
{
    char data;                 
    ArcNode *firstarc;         
}VNode;
typedef struct
{
    VNode adjlist[MaxSize];
    int n, e;                   
}AGraph;                        
int visit[MaxSize];
int Locate(AGraph *AG, char c)
{
    for (int i = 0; i < AG->n; i++)
    {
        if (AG->adjlist[i].data == c)
            return i;
    }
}
int nodenum = 0;
bool DFS(AGraph *G, int v,int w,int k)
{
    ArcNode *p;
    visit[v] = ++nodenum;
    if (v == w && k == 0)//置标志位1代表已访问
        return true;
    else
        if (k > 0)
        {
            p = G->adjlist[v].firstarc;
            while (p)
            {
                if (visit[p->adjvex] == 0&&DFS(G,p->adjvex,w,k-1))
                {
                    return true;
                }
                visit[p->adjvex] = 0;
                nodenum--;
                p = p->nextarc;
            }
            
        }
    return false;
}
//创建无向图的邻接表
void createAGraph2(AGraph *&AG, int t, int p)
{
    int i, j, k;
    ArcNode *q;
    AG->n = t;
    AG->e = p;
    string b;
    cin >> b;
    for (i = 0; i < AG->n; i++)
    {
        AG->adjlist[i].data = b[i];
        AG->adjlist[i].firstarc = NULL;
    }
    string cc;
    for (k = 0; k < AG->e; ++k)
    {
        cin >> cc;
        //头插法
        i = Locate(AG, cc[0]);
        j = Locate(AG, cc[1]);
        q = new ArcNode;
        q->adjvex = j;
        q->nextarc = AG->adjlist[i].firstarc;
        AG->adjlist[i].firstarc = q;
            
        q = new ArcNode;
        q->adjvex = i;
        q->nextarc = AG->adjlist[j].firstarc;
        AG->adjlist[j].firstarc = q;

    }
}
AGraph *AG;
```