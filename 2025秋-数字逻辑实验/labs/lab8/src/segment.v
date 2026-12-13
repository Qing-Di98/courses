`timescale 1ns / 1ps
module Segment(
    input                       clk,
    input                       rst,
    input       [31:0]          output_data,

    output reg  [ 3:0]          seg_data,
    output reg  [ 2:0]          seg_an
);

reg [31:0] counter;
always @(posedge clk) begin
    // Update counter
    if (rst)
        counter <= 0;
    else begin
        if (counter >= 30'd2499999)
            counter <= 0;
        else
            counter <= counter + 8'b1;
    end
end

reg [2:0] seg_id;
always @(posedge clk) begin
    if (rst)
        seg_id <= 0;
    else if(counter == 30'd2499999) begin
        if(seg_id < 7)
            seg_id <= seg_id + 1;
        else
            seg_id <= 0;
    end
end

always @(*) begin
    seg_data <= 0;
    seg_an <= seg_id;    // <- Same for all cases

    // Update seg_data according to seg_id. Hint: Use "case".
    case (seg_id)
        3'b000: seg_data <= output_data[3:0];
        3'b001: seg_data <= output_data[7:4];
        3'b010: seg_data <= output_data[11:8];
        3'b011: seg_data <= output_data[15:12];
        3'b100: seg_data <= output_data[19:16];
        3'b101: seg_data <= output_data[23:20];
        3'b110: seg_data <= output_data[27:24];
        3'b111: seg_data <= output_data[31:28];
        default;
    endcase
end

endmodule
