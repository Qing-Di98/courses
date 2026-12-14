#include "../include/HuffmanTree.h"

// 构造函数
HuffmanTreeNode::HuffmanTreeNode(char ch, int freq) : character(ch), frequency(freq)
{
    left = right = nullptr;
}

// 重写 getValue 方法，返回字符
string HuffmanTreeNode::getValue()
{
    return string(1, character); // 返回字符
}

// 获取节点频率
int HuffmanTreeNode::getFrequency() const
{
    return frequency;
}

// 构建哈夫曼树
HuffmanTreeNode *HuffmanTreeNode::buildHuffmanTree(const unordered_map<char, int> &freqMap)
{
    // 创建最小堆
    priority_queue<HuffmanTreeNode *, vector<HuffmanTreeNode *>, freq_cmp> minHeap;

    // 将所有字符和频率加入堆中
    if (freqMap.empty())
        return nullptr;
    for (const auto &p : freqMap)
    {
        HuffmanTreeNode *node = new HuffmanTreeNode(p.first, p.second);
        minHeap.push(node);
    }

    // 合并最小的两个节点，直到堆中只剩下一个节点
    while (minHeap.size() > 1)
    {
        HuffmanTreeNode *left = minHeap.top();
        minHeap.pop();
        HuffmanTreeNode *right = minHeap.top();
        minHeap.pop();
        // 用 '\0' 表示内部节点
        HuffmanTreeNode *parent = new HuffmanTreeNode('\0', left->frequency + right->frequency);
        parent->left = left;
        parent->right = right;
        minHeap.push(parent);
    }

    // 返回哈夫曼树的根节点
    return minHeap.top();
}

// 打印哈夫曼树的编码（先序遍历）
void HuffmanTreeNode::printHuffmanCodes(HuffmanTreeNode *root, string code)
{
    if (!root)
        return;

    // 叶子节点：有字符且没有子节点
    if (!root->left && !root->right)
    {
        // 如果字符为 '\0' 打印占位符
        if (root->character == '\0')
        {
            std::cout << "<internal>: " << code << std::endl;
        }
        else
        {
            std::cout << root->character << ": " << code << std::endl;
        }
        return;
    }

    // 递归遍历左子树（0）和右子树（1）
    printHuffmanCodes(static_cast<HuffmanTreeNode *>(root->left), code + "0");
    printHuffmanCodes(static_cast<HuffmanTreeNode *>(root->right), code + "1");
}
