`timescale 1ns / 1ps
module adderpp #(
    parameter WIDTH = 4 
)(
    input  [WIDTH-1:0] a,    
    input  [WIDTH-1:0] b,    
    input              op,   // 0=加法，1=减法
    input              sel,  // 0=有符号，1=无符号
    output [WIDTH:0]   out   
);

// 对a、b进行符号扩展
wire [WIDTH:0] a_ext;
wire [WIDTH:0] b_ext;
assign a_ext = sel ? {1'b0, a} : {{1{a[WIDTH-1]}}, a};  // 无符号补0，有符号补符号位
assign b_ext = sel ? {1'b0, b} : {{1{b[WIDTH-1]}}, b};

wire [WIDTH:0] b_sub;
assign b_sub = op ? (~b_ext + 1'b1) : b_ext;  

assign out = a_ext + b_sub;
endmodule