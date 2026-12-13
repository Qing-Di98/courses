`timescale 1ns / 1ps
module Segment(
    input clk,
    input rst,
    input [31:0] output_data,  
    input [7:0] output_valid,  
    output reg [3:0] d,        
    output reg [2:0] an        
);

reg [19:0] cnt;               
reg [2:0] current_an;         
reg [3:0] seg_data_temp;      

always @(posedge clk or posedge rst) begin
    if (rst)
        cnt <= 20'd0;
    else
        cnt <= cnt + 20'd1;
end

always @(posedge clk or posedge rst) begin
    if (rst)
        current_an <= 3'd0;
    else if (cnt == 20'd0)
        current_an <= current_an + 3'd1;
end

always @(*) begin
    if (current_an == 3'd0)
        an = 3'd0;  
    else begin
        if (output_valid[current_an])
            an = current_an;  
        else
            an = 3'd0;        
    end
end

always @(*) begin
    case (an)  
        3'd0: seg_data_temp = output_data[3:0];
        3'd1: seg_data_temp = output_data[7:4];
        3'd2: seg_data_temp = output_data[11:8];
        3'd3: seg_data_temp = output_data[15:12];
        3'd4: seg_data_temp = output_data[19:16];
        3'd5: seg_data_temp = output_data[23:20];
        3'd6: seg_data_temp = output_data[27:24];
        3'd7: seg_data_temp = output_data[31:28];
        default: seg_data_temp = 4'd0;
    endcase
end

always @(*) begin
    case (seg_data_temp)  
        4'd0: d = 4'b0000;  
        4'd1: d = 4'b0001;  
        4'd2: d = 4'b0010;  
        4'd3: d = 4'b0011;  
        4'd4: d = 4'b0100;  
        4'd5: d = 4'b0101;  
        4'd6: d = 4'b0110;  
        4'd7: d = 4'b0111;  
        4'd8: d = 4'b1000;  
        4'd9: d = 4'b1001;  
        default: d = 4'b1111;
    endcase
end

endmodule

module top2(
    input clk,          
    input btn,          
    input [7:0] sw,     
    output [3:0] d,     
    output [2:0] an     
);
wire [31:0] output_data = {4'd2, 4'd4, 4'd1, 4'd1, 4'd1, 4'd6, 4'd9, 4'd3};
wire [7:0] output_valid = {sw[7], sw[6], sw[5], sw[4], sw[3], sw[2], sw[1], 1'b1};
Segment u_segment(
    .clk(clk),
    .rst(btn),
    .output_data(output_data),
    .output_valid(output_valid),
    .d(d),        
    .an(an)       
);
endmodule