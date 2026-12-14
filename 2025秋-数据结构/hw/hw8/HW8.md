![](da.jpg)
### 3(5)
```c
typedef struct Node
{
	int data;
	int bf;//平衡因子
	struct Node* lchild;
	struct Node* rchild;
}Node;
 
//创建节点
Node* Create(int data, int bf)
{
	Node* newnode = (Node*)malloc(sizeof(Node));
	newnode->data = data;
	newnode->bf = bf;
	newnode->lchild = newnode->rchild = NULL;
	return newnode;
}

int Height(Node* root)
{
	int level = 0;
	Node* T = root;
	while (T)
	{
		level++;
		if (T->bf < 0)
		{
			//<0就是右边>左边
			T = T->rchild;
		}
		else
		{
			T = T->lchild;
		}
	}
	return level;
}
```