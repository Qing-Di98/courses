`timescale 1ns / 1ps

module Control (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,
    input                   [ 0 : 0]            btn,

    input                   [ 5 : 0]            check_result,
    output      reg         [ 0 : 0]            check_start,
    output      reg         [ 0 : 0]            timer_en,
    output      reg         [ 0 : 0]            timer_set,
    input                   [ 0 : 0]            timer_finish,

    output      reg         [ 1 : 0]            led_sel,
    output      reg         [ 1 : 0]            seg_sel
);

localparam State_reset     = 3'b000;  // 复位状态
localparam State_newgame   = 3'b001;  // 新游戏初始化
localparam State_waitinput = 3'b010;  // 等待输入猜测
localparam State_trigcheck = 3'b011;  // 猜测检查
localparam State_judge     = 3'b100;  // 胜负判定
localparam State_gamewin   = 3'b101;  // 游戏胜利
localparam State_gamelose  = 3'b110;  // 游戏失败

// 状态寄存器
reg [2:0] curr_state;  // 当前状态
reg [2:0] next_state;  // 下一个状态

reg [1:0] btn_sync;
reg btn_pos_edge;   // 上升沿标志

always @(posedge clk or posedge rst) begin
    if(rst) begin
        btn_sync <= 2'b00;
        btn_pos_edge <= 1'b0;
    end else begin
        btn_sync <= {btn_sync[0], btn};
        btn_pos_edge <= (~btn_sync[1]) & btn_sync[0];
    end
end

always @(posedge clk or posedge rst) begin
    if(rst) begin
        curr_state <= State_reset;
    end else begin
        curr_state <= next_state;
    end
end

always @(*) begin

    next_state = curr_state;
    check_start = 1'b0;
    timer_en = 1'b0;
    timer_set = 1'b0;
    led_sel = 2'b00;
    seg_sel = 2'b00;

    case(curr_state)
        State_reset: begin
            if(!rst) begin
                next_state = State_newgame;
            end
        end

        State_newgame: begin
            timer_set = 1'b1;          
            timer_en = 1'b0;
            led_sel = 2'b00;
            seg_sel = 2'b00;
            next_state = State_waitinput;
        end

        State_waitinput: begin
            timer_en = 1'b1;
            led_sel = 2'b00;           // LED显示流水灯
            seg_sel = 2'b00;           // 数码管显示倒计时

            if(timer_finish) begin
                next_state = State_gamelose;
            end
            else if(btn_pos_edge) begin
                next_state = State_trigcheck;
            end
        end

        State_trigcheck: begin
            timer_en = 1'b1;
            check_start = 1'b1;
            led_sel = 2'b01; 
            seg_sel = 2'b00; 
            next_state = State_judge;
        end

        State_judge: begin
            timer_en = 1'b1;
            led_sel = 2'b01;
            seg_sel = 2'b00;
            if(timer_finish) begin
                next_state = State_gamelose;
            end
            else if(check_result == 6'b100000) begin
                next_state = State_gamewin;
            end
            else if(btn_pos_edge) begin
                next_state = State_waitinput;
            end
        end

        State_gamewin: begin
            timer_en = 1'b0;           // 停止计时
            led_sel = 2'b10;           // LED全亮（胜利提示）
            seg_sel = 2'b01;           // 数码管显示88888888
            if(btn_pos_edge) begin
                next_state = State_newgame;
            end
        end

        State_gamelose: begin
            timer_en = 1'b0;           // 停止计时
            led_sel = 2'b11;           // LED全灭（失败提示）
            seg_sel = 2'b10;           // 数码管显示44444444
            // 按下确认按钮，启动新游戏
            if(btn_pos_edge) begin
                next_state = State_newgame;
            end
        end

        default: begin
            next_state = State_reset;
        end
    endcase
end
endmodule