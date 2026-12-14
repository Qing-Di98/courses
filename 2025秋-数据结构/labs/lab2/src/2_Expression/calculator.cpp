#include "calculator.h"

namespace DATA_STRUCTURE
{

std::string calculator::get_expr()
{
    return expr;
}

bool calculator::legal()
{
    int num = 0;
    // TODO
    bool before = true; // 操作符/左括号/空
    bool have_num = false;
    int n = expr.size();

    for (int i = 0; i < n; ++i){
        char c = expr[i];
        if (isspace(c))
            continue;
        if (c == '('){
            if (!before)
                return false; 
            num++;
            before = true;
        }
        else if (c == ')'){
            if (num == 0 || before)
                return false;
            num--;
            before = false;
        }
        else if (c == '/' && expr[i + 1] == '0')
        {
            return false;
        }
        else if (c == '0' && expr[i + 1] == '^' && expr[i + 2] == '(' && expr[i + 3] == '-')
        {
            return false;
        }
        else if (c == '+' || c == '-' || c == '*' || c == '/' || c == '^'){
            if (before){
                // 负数括号
                if (!(c == '-' && i > 0 && expr[i - 1] == '(')){
                    return false; 
                }
                
                before = true;
            }
            else
            {
                before = true;
            }
        }
        else if (isdigit(c) || c == '.'){
            if (c == '.'){
                bool before_dot = (i > 0 && isdigit(expr[i - 1]));
                bool after_dot = (i < n - 1 && isdigit(expr[i + 1]));
                if (!before_dot || !after_dot)
                    return false; 
                int j = i - 1;
                while (j >= 0 && isdigit(expr[j]))
                    j--;
                if (j >= 0 && expr[j] == '.')
                    return false;
            }
            before = false;
            have_num = true;
        }
        else{
            return false; 
        }
    }
    return num == 0 && have_num; // 括号匹配且有数字
}

int calculator::priority_regular(char c)
{
    // TODO
    switch (c){
    case '+':
        return 1;
    case '-':
        return 1;
    case '*':
        return 2;
    case '/':
        return 2;
    case '^':
        return 3;
    case '(':
        return 0;
    default:
        return -1;
    }
}

int calculator::priority(char c1, char c2)
{
    // TODO
    if (c2 == '(')
        return (c1 == ')') ? 1 : -1; // 栈顶是左括号，新操作符入栈
    if (c1 == '(')
        return -1; // 左括号入栈
    if (c1 == ')')
        return 1; // 右括号

    // 乘方是右结合
    if (c1 == '^')
        return -1;
    return priority_regular(c2) >= priority_regular(c1) ? 1 : -1;
}

struct calculator::element calculator::read_num()
{
    // TODO
    element e;
    e.flag = 0; 
    e.num_int = 0;
    e.num_double = 0.0;
    bool has_dot = false;
    double frac = 0.1;
    int sign = 1;

    // 处理负号（仅在左括号后出现）
    if (expr_index < expr.size() && expr[expr_index] == '-'){
        sign = -1;
        expr_index++;
    }

    // 整数部分
    while (expr_index < expr.size() && isdigit(expr[expr_index])){
        e.num_int = e.num_int * 10 + (expr[expr_index] - '0');
        expr_index++;
    }

    // 小数部分
    if (expr_index < expr.size() && expr[expr_index] == '.'){
        has_dot = true;
        e.flag = 1;
        e.num_double = e.num_int; 
        expr_index++;

        while (expr_index < expr.size() && isdigit(expr[expr_index])){
            e.num_double += (expr[expr_index] - '0') * frac;
            frac *= 0.1;
            expr_index++;
        }
    }

    // 应用符号
    if (!has_dot){
        e.num_int *= sign;
        e.num_double = e.num_int;
    }
    else{
        e.num_double *= sign;
    }
    return e;
}

struct calculator::element calculator::operate(struct calculator::element element1, char c, struct calculator::element element2)
{
    // TODO
    element res;
    res.flag = (element1.flag || element2.flag) ? 1 : 0; // 有一个double则结果为double
    double a = element1.num_double;
    double b = element2.num_double;
    double result = 0.0;

    switch (c){
    case '+':
        result = a + b;
        break;
    case '-':
        result = a - b;
        break;
    case '*':
        result = a * b;
        break;
    case '/':
        if (fabs(b) == 0){
            res.flag = -1;
            return res;
        }
        result = a / b;
        break;
    case '^':
        if (a == 0 && b < 0){
            res.flag = -1;
            return res;
        }
        result = pow(a, b); 
        break;
    default:
        res.flag = -1;
        return res;
    }

    // 存储结果
    if (res.flag == 0){
        res.num_int = static_cast<int>(round(result));
        res.num_double = result;
    }
    else{
        res.num_double = result;
        res.num_int = static_cast<int>(result);
    }

    return res;
}

struct calculator::element calculator::get_ans()
{
    // TODO
    element wrong;
    wrong.flag = 0;
    expr_index = 0;
    // 清空
    while (!num.empty())
        num.pop();
    while (!op.empty())
        op.pop();

    while (expr_index < expr.size()){
        char c = expr[expr_index];
        if (isspace(c)){
            expr_index++;
            continue;
        }

        // 读取数字
        if (isdigit(c) || (c == '-' && expr_index > 0 && expr[expr_index - 1] == '(')){
            element n = read_num();
            num.push(n);
        }
        else{
            // 处理运算符和括号
            if (op.empty()){
                op.push(c);
                expr_index++;
            }
            else{
                int p = priority(c, op.top());
                if (p < 0){ 
                    op.push(c);
                    expr_index++;
                }
                else if (p > 0){ 
                    if (op.top() == '(' && c == ')'){ // 括号匹配，弹出左括号
                        op.pop();
                        expr_index++;
                    }
                    else{ 
                        if (num.empty()){
                            wrong.flag = -1;
                            return wrong;
                        }
                        element temp = num.top();
                        num.pop();
                        if (num.empty()){
                            num.push(temp); 
                            wrong.flag = -1;
                            return wrong;
                        }
                        num.push(temp);

                        // 执行计算
                        element b = num.top();
                        num.pop();
                        element a = num.top();
                        num.pop();
                        char op_char = op.top();
                        op.pop();
                        element res = operate(a, op_char, b);
                        if (res.flag == -1)
                            return res;
                        num.push(res);
                    }
                }
                else{ // 优先级相等，计算后入栈新操作符
                    if (num.empty()){
                        wrong.flag = -1;
                        return wrong;
                    }
                    element temp = num.top();
                    num.pop();
                    if (num.empty()){
                        num.push(temp); 
                        wrong.flag = -1;
                        return wrong;
                    }
                    num.push(temp); 

                    // 计算
                    element b = num.top();
                    num.pop();
                    element a = num.top();
                    num.pop();
                    char op_char = op.top();
                    op.pop();
                    element res = operate(a, op_char, b);
                    if (res.flag == -1)
                        return res;
                    num.push(res);
                    op.push(c);
                    expr_index++;
                }
            }
        }
    }

    // 处理剩余操作符
    while (!op.empty()){
        char op_char = op.top();
        op.pop();
        if (op_char == '(' || op_char == ')'){
            wrong.flag = -1;
            return wrong;
        }

        // 数字至少有2个
        if (num.empty()){
            wrong.flag = -1;
            return wrong;
        }
        element temp = num.top();
        num.pop();
        if (num.empty()){
            num.push(temp); 
            wrong.flag = -1;
            return wrong;
        }
        num.push(temp); 

        // 计算
        element b = num.top();
        num.pop();
        element a = num.top();
        num.pop();
        element res = operate(a, op_char, b);
        if (res.flag == -1)
            return res;
        num.push(res);
    }

    // 数字栈必须只剩1个元素
    if (num.empty()){
        wrong.flag = -1;
        return wrong;
    }

    element final = num.top();
    num.pop();
    if (!num.empty()){
        num.push(final); 
        wrong.flag = -1;
        return wrong;
    }
    num.push(final); 

    return num.top();
}

}