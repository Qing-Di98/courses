`timescale 1ns / 1ps
`define ADD                 5'B00000    //加法
`define SUB                 5'B00010    //减法
`define SLT                 5'B00100    //有符号比较，小于则为1，否则为0
`define SLTU                5'B00101    //无符号比较，小于则为1，否则为0
`define AND                 5'B01001    //按位与 
`define OR                  5'B01010    //按位或
`define XOR                 5'B01011    //按位异或
`define SLL                 5'B01110    //左移
`define SRL                 5'B01111    //右移
`define SRA                 5'B10000    //算术右移
`define SRC0                5'B10001    //选择数据0
`define SRC1                5'B10010    //选择数据1
module ALU (
    input                   [31 : 0]            alu_src0,  //数据1
    input                   [31 : 0]            alu_src1,  //数据2
    input                   [ 4 : 0]            alu_op,    //操作数

    output      reg         [31 : 0]            alu_res
);
    always @(*) begin
        case(alu_op)
            `ADD  :
                alu_res = alu_src0 + alu_src1;
            `SUB  :
                alu_res = alu_src0 - alu_src1;
            `SLT  :
                alu_res = ($signed(alu_src0) < $signed(alu_src1)) ? 32'd1 : 32'd0;
            `SLTU :
                alu_res = (alu_src0 < alu_src1) ? 32'd1 : 32'd0;
            `AND  :
                alu_res = alu_src0 & alu_src1;
            `OR   :
                alu_res = alu_src0 | alu_src1;
            `XOR  :
                alu_res = alu_src0 ^ alu_src1;
            `SLL  :
                alu_res = alu_src0 << alu_src1[4:0];
            `SRL  :
                alu_res = alu_src0 >> alu_src1[4:0];
            `SRA  :
                alu_res = $signed(alu_src0) >>> alu_src1[4:0];
            `SRC0 :
                alu_res = alu_src0;
            `SRC1 :
                alu_res = alu_src1;
            default :
                alu_res = 32'H0;
        endcase
    end
endmodule