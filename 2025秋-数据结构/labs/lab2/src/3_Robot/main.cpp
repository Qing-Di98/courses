#include "walk.h"

int main() {
    int steps = 10;
    int n = 7;
    int gold[1001] = {1, 2,
                      3, 3,
                      5, 0,
                      1, 3,
                      2, 4,
                      4, 5,
                      3, 1};
    int value[501] = {3, 2, 5, 8, 7, 1, 2};
    //std::cin >> steps >> n;
    //for (int i = 0; i < n; i++)
        //scanf("%d%d%d", gold + 2 * i, gold + 2 * i + 1, value + i);
    DATA_STRUCTURE::walk p(steps, n, gold, value);
    p.print_para();
    std::cout << p.get_value() << std::endl;
    return 0;
}
