`timescale 1ns / 1ps
module BRANCH(
    input      [3:0]  br_type,    // 分支类型
    input      [31:0] br_src0,   // 寄存器源1
    input      [31:0] br_src1,   // 寄存器源2
    output reg [1:0]  npc_sel    // NPC选择控制 00:pc+4 01:分支跳转 10:jalr跳转
);

always @(*) begin
    npc_sel = 2'b00; // 默认PC+4
    case(br_type)
        4'b0001: begin // beq 相等跳转
            if(br_src0 == br_src1) npc_sel = 2'b01;
        end
        4'b0010: begin // bne 不等跳转
            if(br_src0 != br_src1) npc_sel = 2'b01;
        end
        4'b0011: begin // blt 有符号小于
            if($signed(br_src0) < $signed(br_src1)) npc_sel = 2'b01;
        end
        4'b0100: begin // bge 有符号大于等于
            if($signed(br_src0) >= $signed(br_src1)) npc_sel = 2'b01;
        end
        4'b0101: begin // bltu 无符号小于
            if(br_src0 < br_src1) npc_sel = 2'b01;
        end
        4'b0110: begin // bgeu 无符号大于等于
            if(br_src0 >= br_src1) npc_sel = 2'b01;
        end
        4'b1000: npc_sel = 2'b01;  // j/bl 无条件跳转
        4'b1001: npc_sel = 2'b10;  // jalr 间接跳转
        default: npc_sel = 2'b00;
    endcase
end

endmodule