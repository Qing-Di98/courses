`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/23 11:00:44
// Design Name: 
// Module Name: CountOnes
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module CountOnes (
    input      [31:0] a,
    input      [4:0]  b,
    input      [4:0]  c,
    output     [5:0]  out
);

wire [31:0] mask;
assign mask =((32'd1 << (c - b + 1)) - 1) << b;

wire [31:0] region;
assign region = a & mask;

assign out = region[0]  + region[1]  + region[2]  + region[3]  +region[4]  + region[5]  + region[6]  + region[7]  +region[8]  + region[9]  + region[10] + region[11] +region[12] + region[13] + region[14] + region[15] +region[16] + region[17] + region[18] + region[19] +region[20] + region[21] + region[22] + region[23] +region[24] + region[25] + region[26] + region[27] +region[28] + region[29] + region[30] + region[31];

endmodule