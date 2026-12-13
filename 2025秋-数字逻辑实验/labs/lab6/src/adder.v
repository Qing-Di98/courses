`timescale 1ns / 1ps
module Adder8 (
    input  [7:0]  a,      
    input  [7:0]  b,      
    input         ci,     
    output [7:0]  s,      
    output        co      
);
    wire [7:0] G;         
    wire [7:0] P;         
    wire [7:0] C;        

    // 中间变量
    assign G = a & b;
    assign P = a ^ b;

    // 各个进位
    assign C[0] = G[0] | (P[0] & ci);
    assign C[1] = G[1] | (P[1] & G[0]) | (P[1] & P[0] & ci);
    assign C[2] = G[2] | (P[2] & G[1]) | (P[2] & P[1] & G[0]) | (P[2] & P[1] & P[0] & ci);
    assign C[3] = G[3] | (P[3] & G[2]) | (P[3] & P[2] & G[1]) | (P[3] & P[2] & P[1] & G[0]) | (P[3] & P[2] & P[1] & P[0] & ci);
    assign C[4] = G[4] | (P[4] & G[3]) | (P[4] & P[3] & G[2]) | (P[4] & P[3] & P[2] & G[1]) | (P[4] & P[3] & P[2] & P[1] & G[0]) | (P[4] & P[3] & P[2] & P[1] & P[0] & ci);
    assign C[5] = G[5] | (P[5] & G[4]) | (P[5] & P[4] & G[3]) | (P[5] & P[4] & P[3] & G[2]) | (P[5] & P[4] & P[3] & P[2] & G[1]) | (P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) | (P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & ci);
    assign C[6] = G[6] | (P[6] & G[5]) | (P[6] & P[5] & G[4]) | (P[6] & P[5] & P[4] & G[3]) | (P[6] & P[5] & P[4] & P[3] & G[2]) | (P[6] & P[5] & P[4] & P[3] & P[2] & G[1]) | (P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) | (P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & ci);
    assign C[7] = G[7] | (P[7] & G[6]) | (P[7] & P[6] & G[5]) | (P[7] & P[6] & P[5] & G[4]) | (P[7] & P[6] & P[5] & P[4] & G[3]) | (P[7] & P[6] & P[5] & P[4] & P[3] & G[2]) | (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & G[1]) | (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) | (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & ci);

    assign s = P ^ {C[6], C[5], C[4], C[3], C[2], C[1], C[0], ci};
    assign co = C[7];
endmodule
module Adder (
    input  [31:0] a,     
    input  [31:0] b,      
    input         ci,     
    output [31:0] s,     
    output        co      
);
    wire [2:0] cmid; 

    Adder8 adder0 (
        .a(a[7:0]),
        .b(b[7:0]),
        .ci(ci),
        .s(s[7:0]),
        .co(cmid[0])
    );

    Adder8 adder1 (
        .a(a[15:8]),
        .b(b[15:8]),
        .ci(cmid[0]),
        .s(s[15:8]),
        .co(cmid[1])
    );

    Adder8 adder2 (
        .a(a[23:16]),
        .b(b[23:16]),
        .ci(cmid[1]),
        .s(s[23:16]),
        .co(cmid[2])
    );

    Adder8 adder3 (
        .a(a[31:24]),
        .b(b[31:24]),
        .ci(cmid[2]),
        .s(s[31:24]),
        .co(co)
    );
endmodule