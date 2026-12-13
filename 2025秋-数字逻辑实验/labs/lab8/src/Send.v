`timescale 1ns / 1ps
module Send(
    input                   clk, 
    input                   rst,

    output      reg         dout,

    input                   dout_vld,
    input           [7:0]   dout_data
);

localparam FullT = 10416; 
localparam TOTAL_BITS   = 8;    

reg [15:0] div_cnt;  
reg [3:0]  dout_cnt;  

// 状态机：仅2个状态
localparam WAIT  = 1'b0;
localparam SEND    = 1'b1;
reg state;

// 数据锁存寄存器
reg [7:0] SEND_data;

// 数据锁存（dout_vld有效时锁存） 
always @(posedge clk or posedge rst) begin
    if (rst) begin
        SEND_data <= 8'd0;
    end else if (dout_vld && state == WAIT) begin  // 仅在发送态+valid时锁存
        SEND_data <= dout_data;
    end
end

// 状态机（dout_vld后进入发送态）
always @(posedge clk or posedge rst) begin
    if (rst) begin
        state <= WAIT;
    end else begin
        case(state)
            WAIT: begin
                if (dout_vld) begin
                    state <= SEND;
                end
            end
            SEND: begin
                if (dout_cnt == TOTAL_BITS && div_cnt == FullT) begin
                    state <= WAIT;
                end
            end
        endcase
    end
end

// 分频计数器
always @(posedge clk or posedge rst) begin
    if (rst) begin
        div_cnt <= 16'd0;
    end else if (state == SEND) begin
        // 计满周期后清零
        div_cnt <= (div_cnt == FullT) ? 16'd0 : div_cnt + 1'd1;
    end else begin
        div_cnt <= 16'd0;
    end
end

//  位计数器
always @(posedge clk or posedge rst) begin
    if (rst) begin
        dout_cnt <= 4'd0;
    end else if (state == SEND) begin
        if (div_cnt == FullT) begin
            dout_cnt <= dout_cnt + 1'd1;
        end
    end else begin
        dout_cnt <= 4'd0;
    end
end

always @(posedge clk or posedge rst) begin
    if (rst) begin
        dout <= 1'b1;  // 空闲态为高电平
    end else if (state == SEND) begin
        // 起始位 → 数据位 → 停止位
        case(dout_cnt)
            4'd0: dout <= 1'b0;          
            4'd1: dout <= SEND_data[0];    
            4'd2: dout <= SEND_data[1];
            4'd3: dout <= SEND_data[2];
            4'd4: dout <= SEND_data[3];
            4'd5: dout <= SEND_data[4];
            4'd6: dout <= SEND_data[5];
            4'd7: dout <= SEND_data[6];
            4'd8: dout <= SEND_data[7];    
            4'd9: dout <= 1'b1;          
            default: dout <= 1'b1;
        endcase
    end else begin
        dout <= 1'b1;  // 空闲态保持高电平
    end
end

endmodule

module Top(
    input                   [ 0 : 0]        clk,
    input                   [ 0 : 0]        btn,

    input                   [ 7 : 0]        sw,

    output                  [ 3 : 0]        seg_data,
    output                  [ 2 : 0]        seg_an,

    output                  [ 0 : 0]        uart_dout
);

wire [ 0 : 0]   rst = sw[7];
wire [ 7 : 0]   dout_data;

reg             [0:0]      btn_r1, btn_r2;  // 两级寄存器同步btn
wire            [0:0]      btn_pos_edge;    // btn上升沿脉冲

wire [ 0 : 0]   dout_vld = btn_pos_edge;  
reg  [31 : 0]   output_data;

// 两级寄存器法进行边沿检测
always @(posedge clk) begin
    if (rst) begin
        btn_r1 <= 1'b0;
        btn_r2 <= 1'b0;
    end else begin
        btn_r1 <= btn;    
        btn_r2 <= btn_r1; 
    end
end

// 上升沿判定
assign btn_pos_edge = btn_r1 & ~btn_r2;

Send send (
    .clk            (clk), 
    .rst            (rst),
    .dout           (uart_dout),
    .dout_vld       (dout_vld),
    .dout_data      (dout_data)
);

Segment segment (
    .clk            (clk),
    .rst            (rst),
    .output_data    (output_data),
    .output_valid   (8'H03),
    .d              (seg_data),
    .an             (seg_an)
);

always @(posedge clk) begin
    if (rst)
        output_data <= 0;
    else
        output_data <= {25'B0, sw[6:0]};
end

assign dout_data = output_data[7:0];

endmodule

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

