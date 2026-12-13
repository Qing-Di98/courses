`timescale 1ns / 1ps
// 16-bit ripple-carry adder without using + operator
module adder16(
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [15:0] sum
);

    wire [16:0] c; // carries
    assign c[0] = 1'b0;

    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : gen_fa
            // sum bit = a ^ b ^ cin
            assign sum[i] = a[i] ^ b[i] ^ c[i];
            // carry out = (a&b) | (a&cin) | (b&cin)
            assign c[i+1] = (a[i] & b[i]) | (a[i] & c[i]) | (b[i] & c[i]);
        end
    endgenerate

endmodule
