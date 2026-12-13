`timescale 1ns / 1ps

module MUX4 # (
    parameter               WIDTH                   = 32
)(
    input                   [WIDTH-1 : 0]           src0, src1, src2, src3,
    input                   [      1 : 0]           sel,

    output                  [WIDTH-1 : 0]           res
);

assign res = sel[1] ? (sel[0] ? src3 : src2) : (sel[0] ? src1 : src0);
endmodule

module Top (
    input        [0:0]    clk,
    input        [0:0]    btn,

    input        [7:0]    sw,
    output       [7:0]    led,
    output       [2:0]    seg_an,
    output       [3:0]    seg_data
);
wire rst = sw[7];

//子模块信
//input
wire [3:0] hex;
wire pulse;
wire [31:0] shift_dout;
wire [11:0] input_number;
assign input_number = shift_dout[11:0];//取最后三次
////////////////////////////////
wire [11:0] target_number = 12'b0001_0010_0011;


// Check
wire [5:0] check_result;
wire check_start;

// Timer
wire timer_en;
wire timer_set;
wire timer_finish;
wire [7:0] min;
wire [7:0] sec;
wire [11:0] micro_second;
// Control
wire [1:0] led_sel;
wire [1:0] seg_sel;

// 显示选择器源信号
wire [7:0] led_src0, led_src1, led_src2, led_src3;
wire [31:0] seg_src0, seg_src1, seg_src2, seg_src3;


//例化子模块

Input u_Input (
    .clk(clk),
    .rst(rst),
    .sw(sw),
    .hex(hex),
    .pulse(pulse)
);

ShiftReg u_ShiftReg (
    .clk(clk),
    .rst(rst),
    .hex(hex),
    .pulse(pulse),
    .dout(shift_dout)
);

/*
Random u_Random (
    .clk(clk),
    .rst(rst),
    .generate_random(timer_set),
    .sw(sw),
    .random_data(target_number)
);
*/

Check u_Check (
    .clk(clk),
    .rst(rst),
    .input_number(input_number),
    .target_number(target_number),
    .start_check(check_start),
    .check_result(check_result)
);

Timer u_Timer (
    .clk(clk),
    .rst(rst),
    .set(timer_set),
    .en(timer_en),
    .minute(min), 
    .second(sec),
    .micro_second(micro_second),
    .finish(timer_finish)
);

Control u_Control (
    .clk(clk),
    .rst(rst),
    .btn(btn),
    .check_result(check_result),
    .check_start(check_start),
    .timer_en(timer_en),
    .timer_set(timer_set),
    .timer_finish(timer_finish),
    .led_sel(led_sel),
    .seg_sel(seg_sel)
);

// 流水灯
wire [7:0] led_follow;
LED follow (
    .clk(clk),
    .btn(btn),
    .led(led_follow)
);

assign led_src0 = led_follow; 
assign led_src1 = {2'b00, check_result}; 
assign led_src2 = 8'b11111111; 
assign led_src3 = 8'b00000000; 

// 例化LED四选一选择器
MUX4 #(8) u_led_mux (
    .src0(led_src0),
    .src1(led_src1),
    .src2(led_src2),
    .src3(led_src3),
    .sel(led_sel),
    .res(led)   // 输出到8位LED
);

wire [31:0] time_bcd;
assign time_bcd = {4'b0, min, sec, micro_second};
assign seg_src0 = time_bcd;         
assign seg_src1 = 32'h88888888;  
assign seg_src2 = 32'h44444444; 
assign seg_src3 = 32'h00000000;

wire [31:0] output_data;

MUX4 #(32) u_seg_mux (
    .src0(seg_src0),
    .src1(seg_src1),
    .src2(seg_src2),
    .src3(seg_src3),
    .sel(seg_sel),
    .res(output_data)  // 输出到8位数码管
);

Segment segment (
    .clk(clk),
    .rst(rst),
    .output_data(output_data),
    .seg_an(seg_an),
    .seg_data(seg_data)
);

endmodule