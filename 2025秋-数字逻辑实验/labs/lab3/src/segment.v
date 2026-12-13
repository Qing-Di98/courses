`timescale 1ns / 1ps
module se(
    input clk,
    input rst,
    input [31:0] output_data,
    output reg [3:0] seg_data,
    output reg [2:0] seg_an
);

parameter COUNTER_MAX = 18'd250000;  
reg [17:0] counter;  
reg [2:0] seg_id;
always @(posedge clk) begin
    if (rst) begin
        counter <= 18'd0;
    end else begin
        if (counter >= COUNTER_MAX - 1) begin
            counter <= 18'd0;
        end else begin
            counter <= counter + 18'd1;
        end
    end
end
always @(posedge clk) begin
    if (rst) begin
        seg_id <= 3'd0;
    end else if (counter >= COUNTER_MAX - 1) begin
        seg_id <= seg_id + 3'd1;  
    end
end
always @(*) begin
    seg_an = seg_id;
    case (seg_id)
        3'd0: seg_data = output_data[3:0]; 
        3'd1: seg_data = output_data[7:4];
        3'd2: seg_data = output_data[11:8];
        3'd3: seg_data = output_data[15:12];
        3'd4: seg_data = output_data[19:16];
        3'd5: seg_data = output_data[23:20];
        3'd6: seg_data = output_data[27:24];
        3'd7: seg_data = output_data[31:28]; 
        default: seg_data = 4'b0;
    endcase
end

endmodule

module Top1(
    input clk,
    input btn,
    output [2:0] seg_an,
    output [3:0] seg_data
);
se Se(
    .clk(clk),
    .rst(btn),
    .output_data(32'h24111693),    
    .seg_data(seg_data),
    .seg_an(seg_an)
);
endmodule