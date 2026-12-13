`timescale 1ns / 1ps
module Shifter_tb();
    reg [31:0] src0;
    reg [4:0]  src1;
    wire [31:0] res1;  // 逻辑右移
    wire [31:0] res2;  // 算术右移

    // 例化移位器模块
    Shifter u_Shifter(
        .src0(src0),
        .src1(src1),
        .res1(res1),
        .res2(res2)
    );

    // 测试激励：遍历所有移位位数（0~31）
    initial begin
        src0 = 32'h80000001;  // 测试输入数据
        src1 = 5'h0;      // 初始移位位数0
        
        // 遍历移位位数0~31
        repeat(32) begin
            #50;  // 每个移位位数停留50时间单位
            $display("src1=%d: SRL=%h, SRA=%h", src1, res1, res2);
            src1 = src1 + 1;
        end
        
        #50;
        $finish;  // 结束仿真
    end

endmodule