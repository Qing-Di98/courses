`timescale 1ns / 1ps

module MULp_top (
    input                   clk,
    output        [ 7 : 0]  led,            // LED 输出（暂未使用，可用于调试）
    input         [ 2 : 0]  a,              // 被乘数（3 位）
    input         [ 2 : 0]  b,              // 乘数（3 位）
    input         [ 7 : 7]  rst,            // 复位信号（rst[7]）
    input                   start,          // 开始计算信号（按钮）
    output        [ 3 : 0]  d,              // 7 段数码管数据（低 4 位显示乘积）
    output        [ 2 : 0]  an,             // 7 段数码管片选（位置选择）
    // 以下信号虽在约束中定义，但在该设计中暂未使用
    output                  rxd,            // 串口接收（预留）
    output                  txd,            // 串口发送（预留）
    output                  sck,            // SPI 时钟（预留）
    output                  mosi,           // SPI 主出从入（预留）
    output                  miso            // SPI 主入从出（预留）
);

// 内部信号
wire [7:0]  mul_res;                        // 乘法器输出（8 位乘积，实际有效位为 6 位）
wire        mul_finish;                     // 乘法完成标志
wire        rst_sync;                       // 同步后的复位信号
reg  [3:0]  seg_data_reg;                   // 7 段数码管显示数据寄存器
reg  [2:0]  seg_an_reg;                     // 数码管片选信号寄存器
reg  [19:0] refresh_cnt;                    // 数码管刷新计数器
wire [3:0]  digit0, digit1;                 // 两位数码管的显示数字

// ========== 1. 复位信号同步 ==========
// 将 rst[7] 展开为单位复位信号
assign rst_sync = rst[7];

// ========== 2. 实例化乘法器模块 ==========
MULp #(.WIDTH(4)) mul_inst (
    .clk(clk),
    .rst(rst_sync),
    .start(start),
    .a({1'b0, a}),                          // {1'b0, a[2:0]} 扩展为 4 位
    .b({1'b0, b}),                          // {1'b0, b[2:0]} 扩展为 4 位
    .res(mul_res),                          // 8 位乘积
    .finish(mul_finish)
);

// ========== 3. 乘积分解为两位数字 ==========
// mul_res 最大值为 (2^4-1) * (2^4-1) = 225，但输入 a,b 为 3 位，所以最大为 7*7=49
// 显示格式：十位数在 an[1]，个位数在 an[0]

// 计算个位数和十位数
// 个位：mul_res % 10
// 十位：mul_res / 10
assign digit0 = mul_res % 10;               // 个位数
assign digit1 = mul_res / 10;               // 十位数

// 7段数码管编码表（共阴极，0=亮，1=灭）
// a b c d e f g (对应位置：d[0] d[1] d[2] d[3] ...)
// 显示数字 0-9 的编码
function [3:0] bcd_encode;
    input [3:0] digit;
    begin
        case (digit)
            4'd0:  bcd_encode = 4'b0000;    // 0
            4'd1:  bcd_encode = 4'b0001;    // 1
            4'd2:  bcd_encode = 4'b0010;    // 2
            4'd3:  bcd_encode = 4'b0011;    // 3
            4'd4:  bcd_encode = 4'b0100;    // 4
            4'd5:  bcd_encode = 4'b0101;    // 5
            4'd6:  bcd_encode = 4'b0110;    // 6
            4'd7:  bcd_encode = 4'b0111;    // 7
            4'd8:  bcd_encode = 4'b1000;    // 8
            4'd9:  bcd_encode = 4'b1001;    // 9
            default: bcd_encode = 4'b1111;  // 熄灭
        endcase
    end
endfunction

// ========== 4. 数码管显示控制（动态扫描） ==========
// 数码管刷新频率：clk = 100MHz，使用高位作为刷新时钟
always @(posedge clk) begin
    if (rst_sync) begin
        refresh_cnt <= 0;
        seg_data_reg <= 4'b0000;
        seg_an_reg <= 3'b111;               // 初始熄灭所有数码管
    end else begin
        refresh_cnt <= refresh_cnt + 1;
        
        // 根据刷新计数器的高位选择显示的数码管
        if (refresh_cnt[18] == 1'b0) begin
            // 显示个位数（an[0] = 0，其他 = 1）
            seg_data_reg <= bcd_encode(digit0);
            seg_an_reg <= 3'b110;           // an[0] = 0, an[1:2] = 1
        end else begin
            // 显示十位数（an[1] = 0，其他 = 1）
            seg_data_reg <= bcd_encode(digit1);
            seg_an_reg <= 3'b101;           // an[1] = 0, an[0] = 1, an[2] = 1
        end
    end
end

// ========== 5. 分配输出 ==========
// 数码管输出
assign d = seg_data_reg;
assign an = seg_an_reg;

// LED 输出（可用于调试，显示乘法完成标志或其他状态）
assign led = {7'b0000000, mul_finish};      // LED[0] 显示完成标志，其他 LED 熄灭

// ========== 6. 预留输出（暂未使用） ==========
assign rxd = 1'b1;
assign txd = 1'b1;
assign sck = 1'b0;
assign mosi = 1'b0;
assign miso = 1'b0;

endmodule
