`timescale 1ns / 1ps

module adder2bit(
    input  [1:0]       a,
    input  [1:0]       b,
    output reg [1:0]   out,
    output reg         Cout
);

reg mid, xor1;

always @(*) begin
    out[0] = a[0] ^ b[0];
    mid = a[0] & b[0];  
    xor1 = a[1] ^ b[1];       
    out[1] = xor1 ^ mid;  
    Cout = (a[1] & b[1]) | (xor1 & mid);  
end

endmodule