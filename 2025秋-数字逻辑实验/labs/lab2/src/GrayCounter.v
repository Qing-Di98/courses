`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/23 11:10:46
// Design Name: 
// Module Name: GrayCounter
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

module GrayCounter(
    input clk,
    input rst,
    output reg out
);

reg [3:0] gray_count;
reg [3:0] next_gray;

always @(*) begin
    case (gray_count)
        4'b0000: next_gray = 4'b0001;  
        4'b0001: next_gray = 4'b0011;  
        4'b0011: next_gray = 4'b0010;  
        4'b0010: next_gray = 4'b0110;  
        4'b0110: next_gray = 4'b0111;  
        4'b0111: next_gray = 4'b0101;  
        4'b0101: next_gray = 4'b0100;  
        4'b0100: next_gray = 4'b1100;  
        4'b1100: next_gray = 4'b1101;  
        4'b1101: next_gray = 4'b1111;  
        4'b1111: next_gray = 4'b1110;  
        4'b1110: next_gray = 4'b1010;  
        4'b1010: next_gray = 4'b1011;  
        4'b1011: next_gray = 4'b1001;  
        4'b1001: next_gray = 4'b1000;  
        4'b1000: next_gray = 4'b0000;  
        default: next_gray = 4'b0000; 
    endcase
end

always @(posedge clk) begin
    if (rst) begin
        gray_count = 4'b0000;
        out = 1'b0;
    end 
    else begin
        gray_count = next_gray;
        if (gray_count == 4'b1000) begin
            out = 1'b1;
        end 
        else begin
            out = 1'b0;
        end
    end
end

endmodule