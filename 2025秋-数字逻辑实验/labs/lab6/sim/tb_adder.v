`timescale 1ns / 1ps
module Adder_tb();
    reg [31:0] a, b;
    reg        ci;
    wire [31:0] s;
    wire        co;

    // 例化32位加法器
    Adder u_Adder(
        .a(a),
        .b(b),
        .ci(ci),
        .s(s),
        .co(co)
    );

    initial begin
        // 测试用例1：全1相加 + 进位1
        a = 32'hffffffff;
        b = 32'hffffffff;
        ci = 1'b1;
        #10;
        $display("Case1: a=%h, b=%h, ci=%b | s=%h, co=%b", a, b, ci, s, co);

        // 测试用例2：交替位相加 + 进位1
        a = 32'hf0f0f0f0;
        b = 32'h0f0f0f0f;
        ci = 1'b1;
        #10;
        $display("Case2: a=%h, b=%h, ci=%b | s=%h, co=%b", a, b, ci, s, co);

        // 测试用例3：普通加法 + 进位0
        a = 32'h12345678;
        b = 32'h87654321;
        ci = 1'b0;
        #10;
        $display("Case3: a=%h, b=%h, ci=%b | s=%h, co=%b", a, b, ci, s, co);

        // 测试用例4：小数值加法
        a = 32'hffff;
        b = 32'hffff;
        ci = 1'b1;
        #10;
        $display("Case4: a=%h, b=%h, ci=%b | s=%h, co=%b", a, b, ci, s, co);

        $finish;
    end
endmodule