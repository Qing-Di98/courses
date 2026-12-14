`timescale 1ns / 1ps
module PipelineReg (
    input               clk,        // 时钟
    input               rst,        // 同步复位
    input               en,         // 全局使能
    input               stall,      // 流水线暂停（高电平：保持不变）
    input               flush,      // 流水线清空（高电平：置为NOP）

    // 输入数据
    input               commit_in,
    input       [31:0]  pc_in,
    input       [31:0]  inst_in,
    input       [31:0]  rf_rd0_in,
    input       [31:0]  rf_rd1_in,
    input       [31:0]  imm_in,
    input       [4:0]   rf_wa_in,
    input               rf_we_in,
    input       [4:0]   alu_op_in,
    input               alu_src0_sel_in,
    input               alu_src1_sel_in,
    input       [3:0]   br_type_in,
    input       [3:0]   dmem_access_in,
    input       [31:0]  alu_res_in,
    input       [31:0]  slu_rdata_in,
    input       [1:0]   rf_wd_sel_in,


    input               dmem_we_in,
    input       [31:0]  dmem_addr_in,
    input       [31:0]  dmem_wdata_in,

    // 输出数据
    output reg  [31:0]  pc_out,
    output reg  [31:0]  inst_out,
    output reg  [31:0]  rf_rd0_out,
    output reg  [31:0]  rf_rd1_out,
    output reg  [31:0]  imm_out,
    output reg  [4:0]   rf_wa_out,
    output reg          rf_we_out,
    output reg  [4:0]   alu_op_out,
    output reg          alu_src0_sel_out,
    output reg          alu_src1_sel_out,
    output reg  [3:0]   br_type_out,
    output reg  [3:0]   dmem_access_out,
    output reg  [31:0]  alu_res_out,
    output reg  [31:0]  slu_rdata_out,
    output reg  [1:0]   rf_wd_sel_out,
    output reg          commit_out,


    output reg          dmem_we_out,
    output reg  [31:0]  dmem_addr_out,
    output reg  [31:0]  dmem_wdata_out
);

// 优先级：rst > flush > stall > en
always @(posedge clk) begin
    // 1. 同步复位：全部清零
    if (rst) begin
        pc_out          <= 32'h00400000;
        inst_out        <= 32'd0;
        commit_out      <= 1'b0;
        rf_rd0_out      <= 32'd0;
        rf_rd1_out      <= 32'd0;
        imm_out         <= 32'd0;
        rf_wa_out       <= 5'd0;
        rf_we_out       <= 1'b0;    
        alu_op_out      <= 5'd0;
        alu_src0_sel_out<= 1'b0;
        alu_src1_sel_out<= 1'b0;
        br_type_out     <= 4'd0;
        dmem_access_out <= 4'd0;
        alu_res_out     <= 32'd0;
        slu_rdata_out   <= 32'd0;
        rf_wd_sel_out   <= 2'd0;

        // 访存写复位清零
        dmem_we_out     <= 1'b0;
        dmem_addr_out   <= 32'd0;
        dmem_wdata_out  <= 32'd0;
    end
    else if (en) begin
        // 2. flush：清空成NOP，
        if (flush) begin
            pc_out          <= pc_in;
            inst_out        <= 32'h00000013;
            commit_out      <= 1'b0;

            rf_we_out       <= 1'b0;
            br_type_out     <= 4'd0;
            dmem_access_out <= 4'd0; 

            dmem_we_out     <= 1'b0;
            dmem_addr_out   <= 32'd0;
            dmem_wdata_out  <= 32'd0;
        end
        // 3. stall：保持所有输出不变
        else if (stall) begin
        end
        // 4. 正常流水：全部逐拍传递
        else begin
            pc_out          <= pc_in;
            commit_out      <= commit_in;  
            inst_out        <= inst_in;
            rf_rd0_out      <= rf_rd0_in;
            rf_rd1_out      <= rf_rd1_in;
            imm_out         <= imm_in;
            rf_wa_out       <= rf_wa_in;
            rf_we_out       <= rf_we_in;
            alu_op_out      <= alu_op_in;
            alu_src0_sel_out<= alu_src0_sel_in;
            alu_src1_sel_out<= alu_src1_sel_in;
            br_type_out     <= br_type_in;
            dmem_access_out <= dmem_access_in;
            alu_res_out     <= alu_res_in;
            slu_rdata_out   <= slu_rdata_in;
            rf_wd_sel_out   <= rf_wd_sel_in;


            dmem_we_out     <= dmem_we_in;
            dmem_addr_out   <= dmem_addr_in;
            dmem_wdata_out  <= dmem_wdata_in;
        end
    end
end

endmodule