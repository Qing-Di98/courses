module Segment (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,
    input                   [31 : 0]            output_data,
    output          reg     [ 3 : 0]            seg_data,
    output          reg     [ 2 : 0]            seg_an
);

parameter COUNT_NUM = 100_000_000 / 400;        // 100MHz to 400Hz
parameter SEG_NUM = 8;                          // Number of segments

reg [31:0] counter;
always @(posedge clk) begin
    if (rst)
        counter <= 0;
    else if (counter >= COUNT_NUM)
        counter <= 0;
    else
        counter <= counter + 1;
end

reg [2:0] seg_id;
always @(posedge clk) begin
    if (rst)
        seg_id <= 0;
    else if (counter == COUNT_NUM) begin
        if (seg_id >= SEG_NUM - 1)
            seg_id <= 0;
        else
            seg_id <= seg_id + 1;
    end
end

always @(*) begin
    seg_data = 0;
    case (seg_an)
        'd0     : seg_data = output_data[3:0]; 
        'd1     : seg_data = output_data[7:4];
        'd2     : seg_data = output_data[11:8];
        'd3     : seg_data = output_data[15:12];
        'd4     : seg_data = output_data[19:16];
        'd5     : seg_data = output_data[23:20];
        'd6     : seg_data = output_data[27:24];
        'd7     : seg_data = output_data[31:28];
        default : seg_data = 0;
    endcase
end

always @(*) begin
    seg_an = seg_id;
end
endmodule


module TOP (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,

    input                   [ 0 : 0]            enable,
    input                   [ 4 : 0]            in,
    input                   [ 1 : 0]            ctrl,

    output                  [ 3 : 0]            seg_data,
    output                  [ 2 : 0]            seg_an
);


// ALU 
reg [31:0] alu_src0;
reg [31:0] alu_src1;
reg [4:0]  alu_op;
wire [31:0] alu_res;

// 译码控制
reg src0_en;
reg src1_en;
reg op_en;

reg [31:0] display_reg;

wire [31:0] segment_output;


always @(*) begin
    src0_en = 1'b0;
    src1_en = 1'b0;
    op_en   = 1'b0;

    case (ctrl)
        2'b00: op_en   = enable;  
        2'b01: src0_en = enable;  
        2'b10: src1_en = enable;  
        2'b11: begin  
        end
        default: ;
    endcase
end

// 5位有符号数扩展为32位
always @(posedge clk) begin
    if (rst)
        alu_src0 <= 32'd0;
    else if (src0_en)
        alu_src0 <= $signed(in); 
end

always @(posedge clk) begin
    if (rst)
        alu_src1 <= 32'd0;
    else if (src1_en)
        alu_src1 <= $signed(in);
end

always @(posedge clk) begin
    if (rst)
        alu_op <= 5'd0;
    else if (op_en)
        alu_op <= in[4:0];
end

// 显示锁存 
always @(posedge clk) begin
    if (rst)
        display_reg <= 32'd0;
    else if (ctrl == 2'b11 && enable) 
        display_reg <= alu_res;
end

ALU u_ALU (
    .alu_src0(alu_src0),
    .alu_src1(alu_src1),
    .alu_op (alu_op),
    .alu_res(alu_res)
);

assign segment_output = display_reg;

Segment u_Segment (
    .clk(clk),
    .rst(rst),
    .output_data(segment_output),
    .seg_data(seg_data),
    .seg_an(seg_an)
);

endmodule