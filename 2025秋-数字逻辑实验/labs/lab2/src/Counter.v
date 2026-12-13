`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/22 17:04:15
// Design Name: 
// Module Name: s3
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
module Counter #(
    parameter MAX_VALUE = 8'd100,
    parameter MIN_VALUE = 8'd0
)(
    input clk,
    input rst,
    input enable,
    output reg out
);

reg [7:0] counter;

always @(posedge clk) begin
    if (rst) begin
        counter <= MIN_VALUE;
        out <= 1'b0;
    end 
    else if (!enable) begin
        counter <= 8'b0;
        out <= 1'b0;
    end 
    else begin
        if (counter == MAX_VALUE) begin
            out <= 1'b1;
        end 
        else begin
            out <= 1'b0;
        end     
        if (counter < MIN_VALUE) begin
            counter <= MIN_VALUE;
        end 
        else if (counter >= MAX_VALUE) begin
            counter <= MIN_VALUE;
        end 
        else begin
            counter <= counter + 8'b1;
        end
    end
end

endmodule