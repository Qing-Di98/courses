`timescale 1ns / 1ps
module Receive(
    input                   [ 0 : 0]        clk,
    input                   [ 0 : 0]        rst,

    input                   [ 0 : 0]        din,

    output      reg         [ 0 : 0]        din_vld,
    output      reg         [ 7 : 0]        din_data
);

// Counter and parameters
localparam FullT        = 10416;  
localparam HalfT        = 5208;    
localparam TOTAL_BITS   = 8;       
reg [ 15 : 0]   div_cnt;           // 分频计数器，范围 0 ~ 10416
reg [ 3 : 0]    din_cnt;           // 位计数器，范围 0 ~ 8

// Main FSM
localparam WAIT     = 0;           // 等待起始位状态
localparam RECEIVE  = 1;           // 接收数据状态
reg current_state, next_state;
always @(posedge clk) begin
    if (rst)
        current_state <= WAIT;
    else
        current_state <= next_state;
end

always @(*) begin
    next_state = current_state;
    case (current_state)
    //TODO
        WAIT: begin
            // 检测到起始位且计数到起始位中间时刻，跳转到接收状态
            if (din == 1'b0 && div_cnt >= HalfT) begin
                next_state = RECEIVE;
            end
        end
        RECEIVE: begin
            // 8位数据接收完成 + 停止位中间时刻，跳回等待状态
            if (din_cnt == TOTAL_BITS && div_cnt >= FullT) begin
                next_state = WAIT;
            end
        end
        default: next_state = WAIT;
    endcase 
end

// Counter
always @(posedge clk) begin
    if (rst)
        div_cnt <= 0;
    else if (current_state == WAIT) begin 
        //TODO
        if (din == 1'b1) begin
            div_cnt <= 16'd0; // 无起始位，计数器清零
        end else begin
            div_cnt <= div_cnt + 16'd1; // 检测到起始位，持续计数
        end
    end
    else begin  // STATE RECEIVE
        //TODO
        // 循环计数
        if (div_cnt >= FullT) begin
            div_cnt <= 16'd0; // 计数满，重置为0
        end else begin
            div_cnt <= div_cnt + 16'd1; // 持续计数
        end
    end
end

always @(posedge clk) begin
    if (rst)
        din_cnt <= 0;
    else begin
        //TODO
        // 接收状态，每采样1位数据位计数器自增（采样后计数，确保同步）
        if (current_state == RECEIVE && div_cnt == HalfT) begin // 采样完成后计数+1
            din_cnt <= din_cnt + 4'd1;
        end else if (current_state == WAIT) begin
            // 等待状态
            din_cnt <= 4'd0;
        end
    end
end

// Output signals
reg [ 0 : 0] accept_din;    // 位采样信号
always @(*) begin
    accept_din = 1'B0;
    //TODO
    // 接收状态，HalfT时刻采样
    if (current_state == RECEIVE && div_cnt == HalfT && din_cnt < TOTAL_BITS) begin
        accept_din = 1'B1;
    end
end

always @(*) begin
    din_vld = 1'B0;
    //TODO
    // 8位数据接收完成（din_cnt=8）+ FullT时刻，输出有效信号
    if (current_state == RECEIVE && din_cnt == TOTAL_BITS && div_cnt >= FullT) begin
        din_vld = 1'B1;
    end
end

always @(posedge clk) begin
    if (rst)
        din_data <= 8'B0;
    else if (current_state == WAIT)
        din_data <= 8'B0;
    else if (accept_din)
        // 按位采样，低位先发
        din_data <= din_data | (din << din_cnt);
end

endmodule

module Top2(
    input                   [ 0 : 0]        clk,
    input                   [ 0 : 0]        rst,

    output                  [ 3 : 0]        seg_data,
    output                  [ 2 : 0]        seg_an,

    input                   [ 0 : 0]        uart_din
);

wire [ 7 : 0]   din_data;
wire [ 0 : 0]   din_vld;
reg  [31 : 0]   output_data;

Receive receive (
    .clk        (clk),
    .rst        (rst),
    .din        (uart_din),
    .din_vld    (din_vld),
    .din_data   (din_data)
);

Segment2 segment2 (
    .clk            (clk),
    .rst            (rst),
    .output_data    (output_data),
    .output_valid   (8'HFF),
    .d              (seg_data),
    .an             (seg_an)
);

always @(posedge clk) begin
    if (rst)
        output_data <= 32'B0;
    else if (din_vld)
        output_data <= {output_data[23:0], din_data};
end
endmodule


module Segment2(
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