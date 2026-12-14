`timescale 1ns / 1ps
module CPU (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,

    input                   [ 0 : 0]            global_en,

/* ------------------------------ Memory (inst) ----------------------------- */
    output                  [31 : 0]            imem_raddr,
    input                   [31 : 0]            imem_rdata,

/* ------------------------------ Memory (data) ----------------------------- */
    input                   [31 : 0]            dmem_rdata,
    output                  [ 0 : 0]            dmem_we,
    output                  [31 : 0]            dmem_addr,
    output                  [31 : 0]            dmem_wdata,

/* ---------------------------------- Debug --------------------------------- */
    output                  [ 0 : 0]            commit,
    output                  [31 : 0]            commit_pc,
    output                  [31 : 0]            commit_instr,
    output                  [ 0 : 0]            commit_halt,
    output                  [ 0 : 0]            commit_reg_we,
    output                  [ 4 : 0]            commit_reg_wa,
    output                  [31 : 0]            commit_reg_wd,
    output                  [ 0 : 0]            commit_dmem_we,
    output                  [31 : 0]            commit_dmem_wa,
    output                  [31 : 0]            commit_dmem_wd,

    input                   [ 4 : 0]            debug_reg_ra,
    output                  [31 : 0]            debug_reg_rd
);

// ====================== 流水线控制信号 ======================
wire        stall;          // 暂停信号（低电平有效，无冲突时=0）
wire        if_id_flush;    // IF/ID清空
wire        id_ex_flush;    // ID/EX清空
assign stall       = 1'b0;
assign if_id_flush = (npc_sel != 2'b00);
assign id_ex_flush = (npc_sel != 2'b00);

// ====================== 段间寄存器 输出信号 ======================
// IF/ID 输出
wire        id_commit;
wire [31:0] id_pc;
wire [31:0] id_inst;
// ID/EX 输出
wire        ex_commit;
wire [31:0] ex_pc;
wire [31:0] ex_inst;
wire [31:0] ex_rf_rd0;
wire [31:0] ex_rf_rd1;
wire [31:0] ex_imm;
wire [4:0]  ex_rf_wa;
wire        ex_rf_we;
wire [4:0]  ex_alu_op;
wire        ex_alu_src0_sel;
wire        ex_alu_src1_sel;
wire [3:0]  ex_br_type;
wire [3:0]  ex_dmem_access;
// EX/MEM 输出
wire        mem_commit;
wire [31:0] mem_pc;
wire [31:0] mem_inst;
wire [31:0] mem_alu_res;
wire [31:0] mem_rf_rd1;
wire [4:0]  mem_rf_wa;
wire        mem_rf_we;
wire [3:0]  mem_dmem_access;
wire [1:0]  mem_rf_wd_sel;
// 新增：EX/MEM访存信号
wire        mem_dmem_we;
wire [31:0] mem_dmem_addr;
wire [31:0] mem_dmem_wdata;
// MEM/WB 输出
wire        wb_commit;
wire [31:0] wb_pc;
wire [31:0] wb_inst;
wire [31:0] wb_alu_res;
wire [31:0] wb_slu_rdata;
wire [4:0]  wb_rf_wa;
wire        wb_rf_we;
wire [1:0]  wb_rf_wd_sel;
// 新增：MEM/WB访存信号（commit专用）
wire        wb_dmem_we;
wire [31:0] wb_dmem_addr;
wire [31:0] wb_dmem_wdata;

// ====================== 内部信号 ======================
wire [31:0] pc;
wire [31:0] npc;
wire [31:0] pc_add4;
wire [31:0] branch_addr;
wire [31:0] jalr_addr;

wire [4:0]  alu_op;
wire [31:0] imm;
wire [4:0]  rf_ra0;
wire [4:0]  rf_ra1;
wire [4:0]  rf_wa;
wire        rf_we;
wire        alu_src0_sel;
wire        alu_src1_sel;
wire [3:0]  br_type;
wire [3:0]  dmem_access;

wire [31:0] rf_rd0;
wire [31:0] rf_rd1;
wire [31:0] alu_src0;
wire [31:0] alu_src1;
wire [31:0] alu_res;

wire [31:0] slu_rdata;
wire [31:0] slu_wdata;
wire [1:0]  npc_sel;
wire [1:0]  rf_wd_sel;
wire [31:0] wd_mux_out;

wire        global_en_reg;
wire        halt_inst;
assign pc_add4 = pc + 32'd4;
assign halt_inst = (wb_inst == 32'h00100073); 
assign global_en_reg = global_en && ~halt_inst;

// ==================== 四级段间寄存器（适配新版PipelineReg） =====================
// 1. IF -> ID
PipelineReg u_IF_ID (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(stall), .flush(if_id_flush),
    .pc_in(pc), .inst_in(imem_rdata), .commit_in(1'b1),
    .rf_rd0_in(32'd0),.rf_rd1_in(32'd0),.imm_in(32'd0),.rf_wa_in(5'd0),.rf_we_in(1'd0),
    .alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(4'd0),.alu_res_in(32'd0),.slu_rdata_in(32'd0),.rf_wd_sel_in(2'd0),
    .dmem_we_in(1'b0),.dmem_addr_in(32'd0),.dmem_wdata_in(32'd0),
    .pc_out(id_pc),.inst_out(id_inst),.commit_out(id_commit),
    .rf_rd0_out(),.rf_rd1_out(),.imm_out(),.rf_wa_out(),.rf_we_out(),
    .alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(),.alu_res_out(),.slu_rdata_out(),.rf_wd_sel_out(),
    .dmem_we_out(),.dmem_addr_out(),.dmem_wdata_out()
);

// 2. ID -> EX
PipelineReg u_ID_EX (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(stall), .flush(id_ex_flush),
    .pc_in(id_pc), .inst_in(id_inst), .commit_in(id_commit),
    .rf_rd0_in(rf_rd0),.rf_rd1_in(rf_rd1),.imm_in(imm),
    .rf_wa_in(rf_wa),.rf_we_in(rf_we),.alu_op_in(alu_op),.alu_src0_sel_in(alu_src0_sel),.alu_src1_sel_in(alu_src1_sel),
    .br_type_in(br_type),.dmem_access_in(dmem_access),.alu_res_in(32'd0),.slu_rdata_in(32'd0),.rf_wd_sel_in(rf_wd_sel),
    .dmem_we_in(1'b0),.dmem_addr_in(32'd0),.dmem_wdata_in(32'd0),
    .pc_out(ex_pc),.inst_out(ex_inst),.commit_out(ex_commit),
    .rf_rd0_out(ex_rf_rd0),.rf_rd1_out(ex_rf_rd1),.imm_out(ex_imm),
    .rf_wa_out(ex_rf_wa),.rf_we_out(ex_rf_we),.alu_op_out(ex_alu_op),.alu_src0_sel_out(ex_alu_src0_sel),.alu_src1_sel_out(ex_alu_src1_sel),
    .br_type_out(ex_br_type),.dmem_access_out(ex_dmem_access),.alu_res_out(),.slu_rdata_out(),.rf_wd_sel_out(),
    .dmem_we_out(),.dmem_addr_out(),.dmem_wdata_out()
);

// 3. EX -> MEM
PipelineReg u_EX_MEM (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(stall), .flush(1'b0),
    .pc_in(ex_pc),.inst_in(ex_inst),.commit_in(ex_commit),
    .rf_rd0_in(32'd0),.rf_rd1_in(ex_rf_rd1),.imm_in(32'd0),
    .rf_wa_in(ex_rf_wa),.rf_we_in(ex_rf_we),.alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(ex_dmem_access),.alu_res_in(alu_res),.slu_rdata_in(32'd0),.rf_wd_sel_in(rf_wd_sel),
    .dmem_we_in(ex_dmem_access[3]),.dmem_addr_in(alu_res),.dmem_wdata_in(ex_rf_rd1),
    .pc_out(mem_pc),.inst_out(mem_inst),.commit_out(mem_commit),
    .rf_rd0_out(),.rf_rd1_out(mem_rf_rd1),.imm_out(),
    .rf_wa_out(mem_rf_wa),.rf_we_out(mem_rf_we),.alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(mem_dmem_access),.alu_res_out(mem_alu_res),.slu_rdata_out(),.rf_wd_sel_out(mem_rf_wd_sel),
    .dmem_we_out(mem_dmem_we),.dmem_addr_out(mem_dmem_addr),.dmem_wdata_out(mem_dmem_wdata)
);

// 4. MEM -> WB
PipelineReg u_MEM_WB (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(stall), .flush(1'b0),
    .pc_in(mem_pc),.inst_in(mem_inst),.commit_in(mem_commit),
    .rf_rd0_in(32'd0),.rf_rd1_in(32'd0),.imm_in(32'd0),
    .rf_wa_in(mem_rf_wa),.rf_we_in(mem_rf_we),.alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(4'd0),.alu_res_in(mem_alu_res),.slu_rdata_in(slu_rdata),.rf_wd_sel_in(mem_rf_wd_sel),
    .dmem_we_in(mem_dmem_we),.dmem_addr_in(mem_dmem_addr),.dmem_wdata_in(mem_dmem_wdata),
    .pc_out(wb_pc),.inst_out(wb_inst),.commit_out(wb_commit),
    .rf_rd0_out(),.rf_rd1_out(),.imm_out(),
    .rf_wa_out(wb_rf_wa),.rf_we_out(wb_rf_we),.alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(),.alu_res_out(wb_alu_res),.slu_rdata_out(wb_slu_rdata),.rf_wd_sel_out(wb_rf_wd_sel),
    .dmem_we_out(wb_dmem_we),.dmem_addr_out(wb_dmem_addr),.dmem_wdata_out(wb_dmem_wdata)
);

// ====================== PC 模块 ======================
PC u_PC (
    .clk    (clk),
    .rst    (rst),
    .en     (global_en_reg & ~stall),
    .npc    (npc),
    .pc     (pc)
);

assign imem_raddr = pc;

// ====================== 指令译码器 ======================
DECODER u_Decoder (
    .inst           (id_inst),
    .alu_op         (alu_op),
    .imm            (imm),
    .rf_ra0         (rf_ra0),
    .rf_ra1         (rf_ra1),
    .rf_wa          (rf_wa),
    .rf_we          (rf_we),
    .alu_src0_sel   (alu_src0_sel),
    .alu_src1_sel   (alu_src1_sel),
    .br_type        (br_type),
    .dmem_access    (dmem_access)
);

// ====================== 分支判断模块 ======================
BRANCH u_BRANCH (
    .br_type    (ex_br_type),
    .br_src0    (ex_rf_rd0),
    .br_src1    (ex_rf_rd1),
    .npc_sel    (npc_sel)
);

// ====================== NPC 选择器 ======================
assign branch_addr = ex_pc + ex_imm;
assign jalr_addr   = alu_res & 32'hfffffffe;

MUX3 #(32) u_NPC_MUX (
    .src0   (pc_add4),
    .src1   (branch_addr),
    .src2   (jalr_addr),
    .sel    (npc_sel),
    .res    (npc)
);

// ====================== 寄存器堆 ======================
REG_FILE u_REG_FILE (
    .clk        (clk),
    .rf_ra0     (rf_ra0),
    .rf_ra1     (rf_ra1),
    .rf_wa      (wb_rf_wa),
    .rf_we      (wb_rf_we),
    .rf_wd      (wd_mux_out),
    .rf_rd0     (rf_rd0),
    .rf_rd1     (rf_rd1)
);

// ====================== ALU 操作数选择器 ======================
MUX1 #(32) u_mux_src0 (
    .src0   (ex_rf_rd0),
    .src1   (ex_pc),
    .sel    (ex_alu_src0_sel),
    .res    (alu_src0)
);

MUX1 #(32) u_mux_src1 (
    .src0   (ex_rf_rd1),
    .src1   (ex_imm),
    .sel    (ex_alu_src1_sel),
    .res    (alu_src1)
);

// ====================== ALU ======================
ALU u_ALU (
    .alu_src0   (alu_src0),
    .alu_src1   (alu_src1),
    .alu_op     (ex_alu_op),
    .alu_res    (alu_res)
);

// ====================== 访存控制单元 SLU ======================
SLU u_SLU (
    .addr       (mem_alu_res),
    .dmem_access(mem_dmem_access),
    .rd_in      (dmem_rdata),
    .wd_in      (mem_rf_rd1),
    .rd_out     (slu_rdata),
    .wd_out     (slu_wdata)
);

// ====================== 寄存器写回选择器 ======================
assign rf_wd_sel = (ex_dmem_access != 4'b0000 && ex_dmem_access[3] == 1'b0) ? 2'b10 :
                   (ex_br_type == 4'b1000 || ex_br_type == 4'b1001) ? 2'b01 : 2'b00;

MUX4 #(32) u_WD_MUX (
    .src0   (wb_alu_res),
    .src1   (wb_pc + 32'd4),
    .src2   (wb_slu_rdata),
    .src3   (32'b0),
    .sel    (wb_rf_wd_sel),
    .res    (wd_mux_out)
);

// ====================== 数据存储器接口 ======================
assign dmem_we     = mem_dmem_we;
assign dmem_addr   = mem_dmem_addr;
assign dmem_wdata  = slu_wdata;

// 调试寄存器
assign debug_reg_rd = u_REG_FILE.reg_file[debug_reg_ra];

// ====================== 调试 Commit 信号 ======================
reg  [ 0 : 0]   commit_reg          ;
reg  [31 : 0]   commit_pc_reg       ;
reg  [31 : 0]   commit_instr_reg    ;
reg  [ 0 : 0]   commit_halt_reg     ;
reg  [ 0 : 0]   commit_reg_we_reg   ;
reg  [ 4 : 0]   commit_reg_wa_reg   ;
reg  [31 : 0]   commit_reg_wd_reg   ;
reg  [ 0 : 0]   commit_dmem_we_reg  ;
reg  [31 : 0]   commit_dmem_wa_reg  ;
reg  [31 : 0]   commit_dmem_wd_reg  ;

always @(posedge clk) begin
    if (rst) begin
        commit_reg          <= 1'b0;
        commit_pc_reg       <= 32'b0;
        commit_instr_reg    <= 32'b0;
        commit_halt_reg     <= 1'b0;
        commit_reg_we_reg   <= 1'b0;
        commit_reg_wa_reg   <= 5'b0;
        commit_reg_wd_reg   <= 32'b0;
        commit_dmem_we_reg  <= 1'b0;
        commit_dmem_wa_reg  <= 32'b0;
        commit_dmem_wd_reg  <= 32'b0;
    end
    else if (global_en) begin
        commit_reg          <= wb_commit;
        commit_pc_reg       <= wb_pc;
        commit_instr_reg    <= wb_inst;
        commit_halt_reg     <= halt_inst;
        commit_reg_we_reg   <= wb_rf_we;
        commit_reg_wa_reg   <= wb_rf_wa;
        commit_reg_wd_reg   <= wd_mux_out;
        commit_dmem_we_reg  <= wb_dmem_we;
        commit_dmem_wa_reg  <= wb_dmem_addr;
        commit_dmem_wd_reg  <= wb_dmem_wdata;
    end
end

assign commit               = commit_reg;
assign commit_pc            = commit_pc_reg;
assign commit_instr         = commit_instr_reg;
assign commit_halt          = commit_halt_reg;
assign commit_reg_we        = commit_reg_we_reg;
assign commit_reg_wa        = commit_reg_wa_reg;
assign commit_reg_wd        = commit_reg_wd_reg;
assign commit_dmem_we       = commit_dmem_we_reg;
assign commit_dmem_wa       = commit_dmem_wa_reg;
assign commit_dmem_wd       = commit_dmem_wd_reg;



endmodule