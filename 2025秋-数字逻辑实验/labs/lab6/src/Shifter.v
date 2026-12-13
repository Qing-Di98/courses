`timescale 1ns / 1ps
module Shifter(
    input      [31:0] src0,
    input      [4:0]  src1,
    output     [31:0] res1,  
    output     [31:0] res2   
);

// 逻辑右移 
// 高3位枚举，低2位按位拼接
wire [31:0] srl_high;
assign srl_high = (src1[4:2] == 3'b000) ? src0 :                      // 0
                  (src1[4:2] == 3'b001) ? {4'b0, src0[31:4]} :        // 4
                  (src1[4:2] == 3'b010) ? {8'b0, src0[31:8]} :        // 8
                  (src1[4:2] == 3'b011) ? {12'b0, src0[31:12]} :      // 12
                  (src1[4:2] == 3'b100) ? {16'b0, src0[31:16]} :      // 16
                  (src1[4:2] == 3'b101) ? {20'b0, src0[31:20]} :      // 20
                  (src1[4:2] == 3'b110) ? {24'b0, src0[31:24]} :      // 24
                  {28'b0, src0[31:28]};                               // 28

wire [31:0] temp;  
wire [31:0] srl_low;
assign temp = src1[0] ? (srl_high >> 1) : srl_high;
assign srl_low = src1[1] ? (temp >> 2) : temp;
assign res1 = srl_low;

// 算术右移 
wire [31:0] sra_high;
assign sra_high = (src1[4:2] == 3'b000) ? src0 :                                  
                  (src1[4:2] == 3'b001) ? {{4{src0[31]}}, src0[31:4]} :          
                  (src1[4:2] == 3'b010) ? {{8{src0[31]}}, src0[31:8]} :         
                  (src1[4:2] == 3'b011) ? {{12{src0[31]}}, src0[31:12]} :        
                  (src1[4:2] == 3'b100) ? {{16{src0[31]}}, src0[31:16]} :
                  (src1[4:2] == 3'b101) ? {{20{src0[31]}}, src0[31:20]} :  
                  (src1[4:2] == 3'b110) ? {{24{src0[31]}}, src0[31:24]} :        
                  {{28{src0[31]}}, src0[31:28]};    

wire [31:0] sra_temp; 
assign sra_temp = src1[0] ? {sra_high[31], sra_high[31:1]} : sra_high;
wire [31:0] sra_low;
assign sra_low = src1[1] ? {sra_temp[31], sra_temp[31], sra_temp[31:2]} : sra_temp;
assign res2 = sra_low;

endmodule

