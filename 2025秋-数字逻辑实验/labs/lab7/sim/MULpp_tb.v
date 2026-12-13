`timescale 1ns / 1ps
module MULpp_tb #(
    parameter WIDTH = 32
) ();
reg  [WIDTH-1:0]    a, b;
reg                 rst, clk, start;
reg                 mul_signed;
wire [2*WIDTH-1:0]  res;
wire                finish;
wire                correct;
integer             seed;
// 结果验证逻辑
assign correct = mul_signed ? 
                 ($signed(res) == $signed(a) * $signed(b)) : 
                 (res == a * b);

// 时钟生成
initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
end

// 测试流程
initial begin
    // 复位初始化
    rst = 1'b1;
    start = 1'b0;
    mul_signed = 1'b0;
    seed = 2024;
    #20 rst = 1'b0;
    #10;

    // ========== 无符号乘法测试 ==========
    $display("\n===== 无符号乘法测试 =====");
    mul_signed = 1'b0;
    // 测试用例1：小正数乘法
    a = 32'd123; b = 32'd456;
    start = 1'b1; #10 start = 1'b0;
    wait(finish); #5;
    $display("a=%0d, b=%0d | 结果=%0d, 正确值=%0d | %s", 
             a, b, res, a*b, correct ? "PASS" : "FAIL");

    // 测试用例2：随机无符号数
    a = {$random(seed)} % 10000; b = {$random(seed)} % 10000;
    start = 1'b1; #10 start = 1'b0;
    wait(finish); #5;
    $display("a=%0d, b=%0d | 结果=%0d, 正确值=%0d | %s", 
             a, b, res, a*b, correct ? "PASS" : "FAIL");

    // ========== 有符号乘法测试 ==========
    $display("\n===== 有符号乘法测试 =====");
    mul_signed = 1'b1;
    // 测试用例3：正数×负数
    a = 32'd1234; b = -32'd567;
    start = 1'b1; #10 start = 1'b0;
    wait(finish); #5;
    $display("a=%0d, b=%0d | 结果=%0d, 正确值=%0d | %s", 
             $signed(a), $signed(b), $signed(res), $signed(a)*$signed(b), correct ? "PASS" : "FAIL");

    // 测试用例4：负数×负数
    a = -32'd987; b = -32'd654;
    start = 1'b1; #10 start = 1'b0;
    wait(finish); #5;
    $display("a=%0d, b=%0d | 结果=%0d, 正确值=%0d | %s", 
             $signed(a), $signed(b), $signed(res), $signed(a)*$signed(b), correct ? "PASS" : "FAIL");

    // 测试用例5：随机有符号数
    a = $random(seed); b = $random(seed);
    start = 1'b1; #10 start = 1'b0;
    wait(finish); #5;
    $display("a=%0d, b=%0d | 结果=%0d, 正确值=%0d | %s", 
             $signed(a), $signed(b), $signed(res), $signed(a)*$signed(b), correct ? "PASS" : "FAIL");

    #20;
    $display("\n===== 测试结束 =====");
    $finish;
end

// 实例化乘法器
MULpp #(.WIDTH(WIDTH)) u_mulpp(
    .clk        (clk),
    .rst        (rst),
    .start      (start),
    .a          (a),
    .b          (b),
    .mul_signed (mul_signed),
    .res        (res),
    .finish     (finish)
);

endmodule

