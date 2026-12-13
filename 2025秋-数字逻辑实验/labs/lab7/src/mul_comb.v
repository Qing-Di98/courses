`timescale 1ns / 1ps

module adder16(
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [15:0] sum
);

    wire [16:0] c; 
    assign c[0] = 1'b0;
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : gen_fa
            assign sum[i] = a[i] ^ b[i] ^ c[i];
            assign c[i+1] = (a[i] & b[i]) | (a[i] & c[i]) | (b[i] & c[i]);
        end
    endgenerate

endmodule

module mul_comb (
    input  [7:0]  a,      
    input  [7:0]  b,     
    output [15:0] res       
);

// 生成8个部分积
wire [15:0] pp0, pp1, pp2, pp3, pp4, pp5, pp6, pp7;
assign pp0 = (b[0]) ? (a << 0) : 16'd0;  
assign pp1 = (b[1]) ? (a << 1) : 16'd0; 
assign pp2 = (b[2]) ? (a << 2) : 16'd0;  
assign pp3 = (b[3]) ? (a << 3) : 16'd0; 
assign pp4 = (b[4]) ? (a << 4) : 16'd0;  
assign pp5 = (b[5]) ? (a << 5) : 16'd0;  
assign pp6 = (b[6]) ? (a << 6) : 16'd0;  
assign pp7 = (b[7]) ? (a << 7) : 16'd0;  

wire [15:0] sum1_0, sum1_1, sum1_2, sum1_3;  
wire [15:0] sum2_0, sum2_1;                 
adder16 u_add1_0 (
    .a(pp0),
    .b(pp1),
    .sum(sum1_0)
);
adder16 u_add1_1 (
    .a(pp2),
    .b(pp3),
    .sum(sum1_1)
);
adder16 u_add1_2 (
    .a(pp4),
    .b(pp5),
    .sum(sum1_2)
);
adder16 u_add1_3 (
    .a(pp6),
    .b(pp7),
    .sum(sum1_3)
);
adder16 u_add2_0 (
    .a(sum1_0),
    .b(sum1_1),
    .sum(sum2_0)
);
adder16 u_add2_1 (
    .a(sum1_2),
    .b(sum1_3),
    .sum(sum2_1)
);

wire [15:0] sum_final;
adder16 u_ad_sum2 (
    .a(sum2_0),
    .b(sum2_1),
    .sum(sum_final)
);
    
assign res = sum_final;
endmodule

module test_mul (
    input                   [ 0 : 0]        clk,
    input                   [7 : 0]        a,
    input                   [7 : 0]        b,
    output      reg         [15 : 0]        out
);

reg [7:0]      a_reg;
reg [7:0]      b_reg;
wire [15:0]     out_wire;

always @(posedge clk) begin
    a_reg <= a;
    b_reg <= b;
    out <= out_wire;
end

mul_comb mul(
    .a(a_reg),
    .b(b_reg),
    .res(out_wire)
);
endmodule