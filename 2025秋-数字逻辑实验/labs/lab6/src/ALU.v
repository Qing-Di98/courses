`timescale 1ns / 1ps
module Adder_lookAhead8 (
    input [7:0] a,
    input [7:0] b,
    input ci,
    output [7:0] s,
    output co
);

wire [7:0] p, g;
wire [8:0] c; 

assign p = a ^ b;
assign g = a & b;

assign c[0] = ci;
assign c[1] = g[0] | (p[0] & c[0]);
assign c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & c[0]);
assign c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & c[0]);
assign c[4] = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1]) | (p[3] & p[2] & p[1] & g[0]) | (p[3] & p[2] & p[1] & p[0] & c[0]);
assign c[5] = g[4] | (p[4] & g[3]) | (p[4] & p[3] & g[2]) | (p[4] & p[3] & p[2] & g[1]) | (p[4] & p[3] & p[2] & p[1] & g[0]) | (p[4] & p[3] & p[2] & p[1] & p[0] & c[0]);
assign c[6] = g[5] | (p[5] & g[4]) | (p[5] & p[4] & g[3]) | (p[5] & p[4] & p[3] & g[2]) | (p[5] & p[4] & p[3] & p[2] & g[1]) | (p[5] & p[4] & p[3] & p[2] & p[1] & g[0]) | (p[5] & p[4] & p[3] & p[2] & p[1] & p[0] & c[0]);
assign c[7] = g[6] | (p[6] & g[5]) | (p[6] & p[5] & g[4]) | (p[6] & p[5] & p[4] & g[3]) | (p[6] & p[5] & p[4] & p[3] & g[2]) | (p[6] & p[5] & p[4] & p[3] & p[2] & g[1]) | (p[6] & p[5] & p[4] & p[3] & p[2] & p[1] & g[0]) | (p[6] & p[5] & p[4] & p[3] & p[2] & p[1] & p[0] & c[0]);
assign c[8] = g[7] | (p[7] & g[6]) | (p[7] & p[6] & g[5]) | (p[7] & p[6] & p[5] & g[4]) | (p[7] & p[6] & p[5] & p[4] & g[3]) | (p[7] & p[6] & p[5] & p[4] & p[3] & g[2]) | (p[7] & p[6] & p[5] & p[4] & p[3] & p[2] & g[1]) | (p[7] & p[6] & p[5] & p[4] & p[3] & p[2] & p[1] & g[0]) | (p[7] & p[6] & p[5] & p[4] & p[3] & p[2] & p[1] & p[0] & c[0]);

assign s = p ^ c[7:0];

assign co = c[8];

endmodule

module Adder(
    input [31:0] a,
    input [31:0] b,
    input ci,
    output [31:0] s,
    output co
);

wire [2:0] c_mid;

Adder_lookAhead8 adder0(
    .a(a[7:0]),
    .b(b[7:0]),
    .ci(ci),
    .s(s[7:0]),
    .co(c_mid[0])
);

Adder_lookAhead8 adder1(
    .a(a[15:8]),
    .b(b[15:8]),
    .ci(c_mid[0]),
    .s(s[15:8]),
    .co(c_mid[1])
);

Adder_lookAhead8 adder2(
    .a(a[23:16]),
    .b(b[23:16]),
    .ci(c_mid[1]),
    .s(s[23:16]),
    .co(c_mid[2])
);

Adder_lookAhead8 adder3(
    .a(a[31:24]),
    .b(b[31:24]),
    .ci(c_mid[2]),
    .s(s[31:24]),
    .co(co)
);

endmodule

module AddSub(
    input [31:0] a,
    input [31:0] b,
    output [31:0] out,
    output co
);

// 减法
Adder adder_inst(
    .a(a),
    .b(~b),
    .ci(1'b1),
    .s(out),
    .co(co)
);

endmodule

module Comp(
    input [31:0] a,
    input [31:0] b,
    output sl,  // 有符号
    output ul   // 无符号
);

wire [31:0] sub_result;
wire co;

// a - b的结果和进位
AddSub sub_inst(
    .a(a),
    .b(b),
    .out(sub_result),
    .co(co)
);

wire a_sign = a[31];   // a的符号位（有符号数）
wire b_sign = b[31];   // b的符号位（有符号数）
wire sub_sign = sub_result[31]; // a - b的符号位

// 有符号
assign sl = (a_sign != b_sign) ? a_sign : sub_sign;

// 无符号
assign ul = ~co;

endmodule

module ALU(
    input      [31:0] src0, src1,
    input      [11:0] sel,  
    output reg [31:0] res
);

wire [31:0] adder_out; 
wire [31:0] sub_out;    
wire        slt_out;    
wire        sltu_out;  

Adder adder(
    .a(src0),
    .b(src1),
    .ci(1'b0),
    .s(adder_out),
    .co()
);

AddSub sub(
    .a(src0),
    .b(src1),
    .out(sub_out),
    .co()
);

Comp comp(
    .a(src0),
    .b(src1),
    .sl(slt_out),
    .ul(sltu_out)
);

//中间结果
wire [31:0] and_out  = src0 & src1;
wire [31:0] or_out   = src0 | src1;
wire [31:0] nor_out  = ~or_out;
wire [31:0] xor_out  = src0 ^ src1;
wire [4:0]  shift_cnt= src1[4:0]; // 移位数
wire [31:0] sll_out  = src0 << shift_cnt;   // 逻辑左移
wire [31:0] srl_out  = src0 >> shift_cnt;   // 逻辑右移
wire [31:0] sra_out  = $signed(src0) >>> shift_cnt; // 算术右移
wire [31:0] src1_out = src1;                // 直接输出src1
wire [31:0] slt_res  = {31'b0, slt_out};    // SLT结果扩展为32位
wire [31:0] sltu_res = {31'b0, sltu_out};   // SLTU结果扩展为32位
wire [31:0] ror_out  = {src0, src0} >> shift_cnt; // 循环右移（拼接后右移）

// 根据选择信号sel选择运算结果
always @(*) begin
    case(sel)
        12'h001: res = adder_out;  // ADD
        12'h002: res = sub_out;    // SUB
        12'h004: res = slt_res;    // SLT
        12'h008: res = sltu_res;   // SLTU
        12'h010: res = and_out;    // AND
        12'h020: res = or_out;     // OR
        12'h040: res = nor_out;    // NOR
        12'h080: res = xor_out;    // XOR
        12'h100: res = sll_out;    // SLL
        12'h200: res = srl_out;    // SRL
        12'h400: res = sra_out;    // SRA
        12'h800: res = src1_out;   // SRC1
        12'h011: res = ror_out;   // ROR
        default: res = 32'h0;      // 信号
    endcase
end

endmodule



