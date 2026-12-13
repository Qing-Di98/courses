`timescale 1ns / 1ps
module adderpp_tb;

parameter WIDTH = 4;
reg  [WIDTH-1:0] a;
reg  [WIDTH-1:0] b;
reg              op;
reg              sel;
wire [WIDTH:0]   out;

// 例化修改后的模块adderpp
adderpp #(.WIDTH(WIDTH)) u_adderpp (
    .a(a),
    .b(b),
    .op(op),
    .sel(sel),
    .out(out)
);

// 仿真激励
initial begin
    // 测试1：有符号加法（0100 + 1111）
    a = 4'b0100; b = 4'b1111; op = 1'b0; sel = 1'b0;
    #10;
    $display("有符号加法 0100 + 1111 = %b", out);  // 预期：00011

    // 测试2：无符号加法（0100 + 1111）
    a = 4'b0100; b = 4'b1111; op = 1'b0; sel = 1'b1;
    #10;
    $display("无符号加法 0100 + 1111 = %b", out);  // 预期：10011

    // 测试3：有符号减法（1111 - 0100）
    a = 4'b1111; b = 4'b0100; op = 1'b1; sel = 1'b0;
    #10;
    $display("有符号减法 1111 - 0100 = %b", out);  // 预期：11011

    // 测试4：无符号减法（1111 - 0100）
    a = 4'b1111; b = 4'b0100; op = 1'b1; sel = 1'b1;
    #10;
    $display("无符号减法 1111 - 0100 = %b", out);  // 预期：01011

    $finish;
end

endmodule