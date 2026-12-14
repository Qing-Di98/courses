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
`define NOP_INST            32'h00000013 // NOP指令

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

// 流水线控制信号 
wire        stall_pc;        // PC 和 IF/ID 暂停信号
wire        stall_if_id;     // IF/ID 暂停信号
wire        flush_if_id;     // IF/ID 清空
wire        flush_id_ex;     // ID/EX 清空

SegCtrl u_SegCtrl (
    .rf_we_ex      (ex_rf_we),
    .rf_wd_sel_ex  (ex_rf_wd_sel),
    .rf_wa_ex      (ex_rf_wa),
    .rf_ra0_id     (rf_ra0),
    .rf_ra1_id     (rf_ra1),
    .npc_sel_ex    (npc_sel),
    .stall_pc      (stall_pc),
    .stall_if_id   (stall_if_id),
    .flush_if_id   (flush_if_id),
    .flush_id_ex   (flush_id_ex)
);

// 段间寄存器 输出信号 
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
wire [1:0]  ex_rf_wd_sel;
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
wire [4:0]  mem_rf_ra0;
wire [4:0]  mem_rf_ra1;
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
// MEM/WB访存信号（commit专用）
wire        wb_dmem_we;
wire [31:0] wb_dmem_addr;
wire [31:0] wb_dmem_wdata;

//  内部信号 
wire [31:0] pc;
wire [31:0] npc;
wire [31:0] pc_add4;
wire [31:0] branch_addr;
wire [31:0] jalr_addr;
wire [31:0] mem_rf_rd1_fwd;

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

// EX stage source register indexes (从 ID/EX 寄存器传来)
wire [4:0] ex_rf_ra0;
wire [4:0] ex_rf_ra1;

// 前递后的操作数
wire [31:0] ex_rf_rd0_fwd;
wire [31:0] ex_rf_rd1_fwd;

wire        global_en_reg;
wire        halt_inst;

assign pc_add4 = pc + 32'd4;
assign halt_inst = (wb_inst == 32'h00100073); 
assign global_en_reg = global_en && ~halt_inst;

// 四级段间寄存器
// 1. IF -> ID
PipelineReg u_IF_ID (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(stall_if_id), .flush(flush_if_id),
    .pc_in(pc), .inst_in(imem_rdata), .commit_in(1'b1),
    .rf_rd0_in(32'd0),.rf_rd1_in(32'd0),.imm_in(32'd0),.rf_wa_in(5'd0),.rf_we_in(1'd0),
    .alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(4'd0),.alu_res_in(32'd0),.slu_rdata_in(32'd0),.rf_wd_sel_in(2'd0),
    .rf_ra0_in(5'd0),.rf_ra1_in(5'd0),
    .dmem_we_in(1'b0),.dmem_addr_in(32'd0),.dmem_wdata_in(32'd0),
    .pc_out(id_pc),.inst_out(id_inst),.commit_out(id_commit),
    .rf_rd0_out(),.rf_rd1_out(),.imm_out(),.rf_wa_out(),.rf_we_out(),
    .alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(),.alu_res_out(),.slu_rdata_out(),.rf_wd_sel_out(),
    .rf_ra0_out(),.rf_ra1_out(),
    .dmem_we_out(),.dmem_addr_out(),.dmem_wdata_out()
);

// 2. ID -> EX
PipelineReg u_ID_EX (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(1'b0), .flush(flush_id_ex),
    .pc_in(id_pc), .inst_in(id_inst), .commit_in(id_commit),
    .rf_rd0_in(rf_rd0),.rf_rd1_in(rf_rd1),.imm_in(imm),
    .rf_wa_in(rf_wa),.rf_we_in(rf_we),.alu_op_in(alu_op),.alu_src0_sel_in(alu_src0_sel),.alu_src1_sel_in(alu_src1_sel),
    .br_type_in(br_type),.dmem_access_in(dmem_access),.alu_res_in(32'd0),.slu_rdata_in(32'd0),.rf_wd_sel_in(rf_wd_sel),.rf_ra0_in(rf_ra0),.rf_ra1_in(rf_ra1),
    .dmem_we_in(1'b0),.dmem_addr_in(32'd0),.dmem_wdata_in(32'd0),
    .pc_out(ex_pc),.inst_out(ex_inst),.commit_out(ex_commit),
    .rf_rd0_out(ex_rf_rd0),.rf_rd1_out(ex_rf_rd1),.imm_out(ex_imm),
    .rf_wa_out(ex_rf_wa),.rf_we_out(ex_rf_we),.alu_op_out(ex_alu_op),.alu_src0_sel_out(ex_alu_src0_sel),.alu_src1_sel_out(ex_alu_src1_sel),
    .br_type_out(ex_br_type),.dmem_access_out(ex_dmem_access),.alu_res_out(),.slu_rdata_out(),.rf_wd_sel_out(ex_rf_wd_sel),.rf_ra0_out(ex_rf_ra0),.rf_ra1_out(ex_rf_ra1),
    .dmem_we_out(),.dmem_addr_out(),.dmem_wdata_out()
);

// 3. EX -> MEM
PipelineReg u_EX_MEM (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(1'b0), .flush(1'b0),
    .pc_in(ex_pc),.inst_in(ex_inst),.commit_in(ex_commit),
    .rf_rd0_in(32'd0),.rf_rd1_in(ex_rf_rd1),.imm_in(32'd0),
    .rf_wa_in(ex_rf_wa),.rf_we_in(ex_rf_we),.alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(ex_dmem_access),.alu_res_in(alu_res),.slu_rdata_in(32'd0),.rf_wd_sel_in(ex_rf_wd_sel),.rf_ra0_in(ex_rf_ra0),.rf_ra1_in(ex_rf_ra1),
    .dmem_we_in(ex_dmem_access[3]),.dmem_addr_in(alu_res),.dmem_wdata_in(ex_rf_rd1),
    .pc_out(mem_pc),.inst_out(mem_inst),.commit_out(mem_commit),
    .rf_rd0_out(),.rf_rd1_out(mem_rf_rd1),.imm_out(),
    .rf_wa_out(mem_rf_wa),.rf_we_out(mem_rf_we),.alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(mem_dmem_access),.alu_res_out(mem_alu_res),.slu_rdata_out(),.rf_wd_sel_out(mem_rf_wd_sel),.rf_ra0_out(mem_rf_ra0),.rf_ra1_out(mem_rf_ra1),
    .dmem_we_out(mem_dmem_we),.dmem_addr_out(mem_dmem_addr),.dmem_wdata_out(mem_dmem_wdata)
);

// 4. MEM -> WB
PipelineReg u_MEM_WB (
    .clk(clk), .rst(rst), .en(global_en_reg), .stall(1'b0), .flush(1'b0),
    .pc_in(mem_pc),.inst_in(mem_inst),.commit_in(mem_commit),
    .rf_rd0_in(32'd0),.rf_rd1_in(32'd0),.imm_in(32'd0),
    .rf_wa_in(mem_rf_wa),.rf_we_in(mem_rf_we),.alu_op_in(5'd0),.alu_src0_sel_in(1'd0),.alu_src1_sel_in(1'd0),
    .br_type_in(4'd0),.dmem_access_in(4'd0),.alu_res_in(mem_alu_res),.slu_rdata_in(slu_rdata),.rf_wd_sel_in(mem_rf_wd_sel),.rf_ra0_in(5'd0),.rf_ra1_in(5'd0),
    .dmem_we_in(mem_dmem_we),.dmem_addr_in(mem_dmem_addr),.dmem_wdata_in(slu_wdata),
    .pc_out(wb_pc),.inst_out(wb_inst),.commit_out(wb_commit),
    .rf_rd0_out(),.rf_rd1_out(),.imm_out(),
    .rf_wa_out(wb_rf_wa),.rf_we_out(wb_rf_we),.alu_op_out(),.alu_src0_sel_out(),.alu_src1_sel_out(),
    .br_type_out(),.dmem_access_out(),.alu_res_out(wb_alu_res),.slu_rdata_out(wb_slu_rdata),.rf_wd_sel_out(wb_rf_wd_sel),.rf_ra0_out(),.rf_ra1_out(),
    .dmem_we_out(wb_dmem_we),.dmem_addr_out(wb_dmem_addr),.dmem_wdata_out(wb_dmem_wdata)
);

PC u_PC (
    .clk    (clk),
    .rst    (rst),
    .en     (global_en_reg),
    .stall  (stall_pc),
    .flush  (flush_if_id),
    .npc    (npc),
    .pc     (pc)
);

assign imem_raddr = pc;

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

BRANCH u_BRANCH (
    .br_type    (ex_br_type),
    .br_src0    (ex_rf_rd0_fwd),
    .br_src1    (ex_rf_rd1_fwd),
    .npc_sel    (npc_sel)
);

assign branch_addr = ex_pc + ex_imm;
assign jalr_addr   = alu_res & 32'hfffffffe;

NPC #(32) u_NPC_MUX (
    .src0   (pc_add4),
    .src1   (branch_addr),
    .src2   (jalr_addr),
    .sel    (npc_sel),
    .res    (npc)
);

REGFILE u_REG_FILE (
    .clk        (clk),
    .rf_ra0     (rf_ra0),
    .rf_ra1     (rf_ra1),
    .rf_wa      (wb_rf_wa),
    .rf_we      (wb_rf_we),
    .rf_wd      (wd_mux_out),
    .rf_rd0     (rf_rd0),
    .rf_rd1     (rf_rd1)
);

MUX1 #(32) u_mux_src0 (
    .src0   (ex_rf_rd0_fwd),
    .src1   (ex_pc),
    .sel    (ex_alu_src0_sel),
    .res    (alu_src0)
);

MUX1 #(32) u_mux_src1 (
    .src0   (ex_rf_rd1_fwd),
    .src1   (ex_imm),
    .sel    (ex_alu_src1_sel),
    .res    (alu_src1)
);

ALU u_ALU (
    .alu_src0   (alu_src0),
    .alu_src1   (alu_src1),
    .alu_op     (ex_alu_op),
    .alu_res    (alu_res)
);

SLU u_SLU (
    .addr       (mem_alu_res),
    .dmem_access(mem_dmem_access),
    .rd_in      (dmem_rdata),
    .wd_in      (mem_rf_rd1_fwd),
    .rd_out     (slu_rdata),
    .wd_out     (slu_wdata)
);

// 寄存器写回选择器 
assign rf_wd_sel = (dmem_access != 4'b0000 && dmem_access[3] == 1'b0) ? 2'b10 :
                   (br_type == 4'b1000 || br_type == 4'b1001) ? 2'b01 : 2'b00;

MUX2 #(32) u_WD_MUX (
    .src0   (wb_alu_res),
    .src1   (wb_pc + 32'd4),
    .src2   (wb_slu_rdata),
    .src3   (32'b0),
    .sel    (wb_rf_wd_sel),
    .res    (wd_mux_out)
);

// 数据存储器接口 
assign dmem_we     = mem_dmem_we;
assign dmem_addr   = mem_dmem_addr;
assign dmem_wdata  = slu_wdata;
assign mem_rf_rd1_fwd = (wb_rf_we && wb_rf_wa != 5'd0 && wb_rf_wa == mem_rf_ra1) ? wd_mux_out : mem_rf_rd1;

// 调试寄存器
assign debug_reg_rd = u_REG_FILE.reg_file[debug_reg_ra];

Forwarding u_Forwarding (
    .ex_rs1         (ex_rf_ra0),
    .ex_rs2         (ex_rf_ra1),
    .ex_rd0         (ex_rf_rd0),
    .ex_rd1         (ex_rf_rd1),
    .mem_rf_we      (mem_rf_we),
    .mem_rf_wa      (mem_rf_wa),
    .mem_rf_wd_sel  (mem_rf_wd_sel),
    .mem_alu_res    (mem_alu_res),
    .mem_pc         (mem_pc),
    .mem_slu_rdata  (slu_rdata),
    .wb_rf_we       (wb_rf_we),
    .wb_rf_wa       (wb_rf_wa),
    .wb_wd          (wd_mux_out),
    .out_rd0        (ex_rf_rd0_fwd),
    .out_rd1        (ex_rf_rd1_fwd)
);
//  调试 Commit 信号 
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
        commit_reg_wa_reg   <= wb_rf_we ? wb_rf_wa : 5'b0;
        commit_reg_wd_reg   <= wb_rf_we ? wd_mux_out : 32'b0;
        commit_dmem_we_reg  <= wb_dmem_we;
        commit_dmem_wa_reg  <= wb_dmem_we ? wb_dmem_addr : 32'b0;
        commit_dmem_wd_reg  <= wb_dmem_we ? wb_dmem_wdata : 32'b0;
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


module DECODER (
    input       [31  : 0]        inst,

    output reg  [ 4  : 0]        alu_op,
    output      [31  : 0]        imm,

    output      [ 4  : 0]        rf_ra0,
    output      [ 4  : 0]        rf_ra1,
    output      [ 4  : 0]        rf_wa,
    output      [ 0  : 0]        rf_we,

    output      [ 0  : 0]        alu_src0_sel,      // 0——>rs1, 1——>PC
    output      [ 0  : 0]        alu_src1_sel,      // 0——>rs2, 1——>imm


    output reg  [ 3  : 0]        br_type,           // 分支类型
    output reg  [ 3  : 0]        dmem_access       // 访存类型
);

// 指令字段拆分
wire [6:0] op     = inst[6:0];
wire [2:0] func3  = inst[14:12];
wire [6:0] func7  = inst[31:25];
wire [4:0] rs1    = inst[19:15];
wire [4:0] rs2    = inst[24:20];
wire [4:0] rd     = inst[11:7];

//nop指令
wire is_nop = (inst == `NOP_INST);

// 寄存器地址截取
assign rf_ra0 = rs1;
assign rf_ra1 = rs2;
assign rf_wa  = rd;

// 立即数生成
reg [31:0] imm_r;
always @(*) begin
    case(op)
        //R型
        7'b0110011: imm_r = 32'b0;                     

        // I型算数、Load、Jalr
        7'b0000011,7'b0010011,7'b1100111: imm_r = {{20{inst[31]}}, inst[31:20]};

        // U型lui/auipc
        7'b0110111,7'b0010111: imm_r = {inst[31:12], 12'b0}; // U型
        
        // S型存储       
        7'b0100011: imm_r = {{20{inst[31]}}, inst[31:25], inst[11:7]};

        //B型分支
        7'b1100011: imm_r = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};

        //J型跳转
        7'b1101111: imm_r = {{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0};

        
        default: imm_r = 32'b0;
    endcase
end
assign imm = imm_r;

// 寄存器写使能
assign rf_we = (is_nop) ? 1'b1 :      // 
               (op == 7'b0110011) |   // R型
               (op == 7'b0010011) |   // I型
               (op == 7'b0110111) |   // lui
               (op == 7'b0010111) |   // auipc
               (op == 7'b0000011) |   // load
               (op == 7'b1101111) |   // jal
               (op == 7'b1100111);    // jalr

// ALU 源操作数选择（
assign alu_src0_sel = (op == 7'b0010111);                           // auipc → PC
assign alu_src1_sel = (op != 7'b0110011) && (op != 7'b1100011);     // 非R/非B → imm

always @(*) begin
    // 默认值
    alu_op      = `ADD;
    br_type     = 4'b0000;
    dmem_access = 4'b0000;

    // 判断NOP，直接输出空操作
    if (is_nop) begin
        alu_op      = `ADD;        // 运算
        br_type     = 4'b0000;     // 不分支
        dmem_access = 4'b0000;     // 不访存
    end
    else begin
        case(op)
            7'b0110011: begin // R型
                case({func7, func3})
                    10'b0000000_000: alu_op = `ADD;
                    10'b0100000_000: alu_op = `SUB;
                    10'b0000000_111: alu_op = `AND;
                    10'b0000000_110: alu_op = `OR;
                    10'b0000000_100: alu_op = `XOR;
                    10'b0000000_001: alu_op = `SLL;
                    10'b0000000_101: alu_op = `SRL;
                    10'b0100000_101: alu_op = `SRA;
                    10'b0000000_010: alu_op = `SLT;
                    10'b0000000_011: alu_op = `SLTU;
                    default:         alu_op = `ADD;
                endcase
            end

            7'b0010011: begin // I型算数
                case(func3)
                    3'b000:  alu_op = `ADD;
                    3'b111:  alu_op = `AND;
                    3'b110:  alu_op = `OR;
                    3'b100:  alu_op = `XOR;
                    3'b010:  alu_op = `SLT;
                    3'b011:  alu_op = `SLTU;
                    3'b001:  alu_op = `SLL;
                    3'b101: alu_op = (func7 == 7'b0000000) ? `SRL : `SRA;
                    default: alu_op = `ADD;
                endcase
            end

            7'b0110111: alu_op = `SRC1; // lui
            7'b0010111: alu_op = `ADD;  // auipc

            // Load 指令 
            7'b0000011: begin
                alu_op = `ADD;
                case(func3)
                    3'b010:  dmem_access = 4'b0001; // lw
                    3'b001:  dmem_access = 4'b0010; // lh
                    3'b000:  dmem_access = 4'b0100; // lb
                    3'b101:  dmem_access = 4'b0011; // lhu
                    3'b100:  dmem_access = 4'b0101; // lbu
                    default: dmem_access = 4'b0000;
                endcase
            end

            // Store 指令
            7'b0100011: begin
                alu_op = `ADD;
                case(func3)
                    3'b010: dmem_access = 4'b1001; // sw
                    3'b001: dmem_access = 4'b1010; // sh
                    3'b000: dmem_access = 4'b1011; // sb
                    default: dmem_access = 4'b0000;
                endcase
            end

            // 分支指令 
            7'b1100011: begin
                case(func3)
                    3'b000: begin alu_op = `SUB;  br_type = 4'b0001; end // beq
                    3'b001: begin alu_op = `SUB;  br_type = 4'b0010; end // bne
                    3'b100: begin alu_op = `SLT;  br_type = 4'b0011; end // blt
                    3'b101: begin alu_op = `SLT;  br_type = 4'b0100; end // bge
                    3'b110: begin alu_op = `SLTU; br_type = 4'b0101; end // bltu
                    3'b111: begin alu_op = `SLTU; br_type = 4'b0110; end // bgeu
                    default: begin alu_op = `ADD; br_type = 4'b0000; end
                endcase
            end

            // 跳转指令 
            7'b1101111: begin 
                alu_op = `ADD; 
                br_type = 4'b1000; 
                end // jal
            7'b1100111: begin 
                alu_op = `ADD; 
                br_type = 4'b1001; 
                end // jalr
            default : begin
                alu_op      = `ADD;
                br_type     = 4'b0000;
                dmem_access = 4'b0000;
            end
        endcase
    end 
end

endmodule

module Forwarding (
    input  [4:0] ex_rs1,
    input  [4:0] ex_rs2,
    input  [31:0] ex_rd0,    // 原始从寄存器读出的值
    input  [31:0] ex_rd1,

    // MEM 阶段写回相关信号
    input         mem_rf_we,
    input  [4:0]  mem_rf_wa,
    input  [1:0]  mem_rf_wd_sel,
    input  [31:0] mem_alu_res,
    input  [31:0] mem_pc,
    input  [31:0] mem_slu_rdata,

    // WB 阶段写回相关信号
    input         wb_rf_we,
    input  [4:0]  wb_rf_wa,
    input  [31:0] wb_wd,    // WB 实际写回的数据（wd_mux_out）

    output reg [31:0] out_rd0,
    output reg [31:0] out_rd1
);

    // 优先级：MEM > WB > 原始寄存器值
    always @(*) begin
        // 默认不前递
        out_rd0 = ex_rd0;
        out_rd1 = ex_rd1;

        // 先检查 RS1 的前递条件
        if (mem_rf_we && (mem_rf_wa != 5'd0) && (mem_rf_wa == ex_rs1)) begin
            case (mem_rf_wd_sel)
                2'b00: out_rd0 = mem_alu_res;            // ALU 结果
                2'b01: out_rd0 = mem_pc + 32'd4;        // PC+4
                2'b10: out_rd0 = mem_slu_rdata;        // Load 的数据
                default: out_rd0 = mem_alu_res;
            endcase
        end
        else if (wb_rf_we && (wb_rf_wa != 5'd0) && (wb_rf_wa == ex_rs1)) begin
            out_rd0 = wb_wd;
        end

        // 再检查 RS2 的前递条件
        if (mem_rf_we && (mem_rf_wa != 5'd0) && (mem_rf_wa == ex_rs2)) begin
            case (mem_rf_wd_sel)
                2'b00: out_rd1 = mem_alu_res;
                2'b01: out_rd1 = mem_pc + 32'd4;
                2'b10: out_rd1 = mem_slu_rdata;
                default: out_rd1 = mem_alu_res;
            endcase
        end
        else if (wb_rf_we && (wb_rf_wa != 5'd0) && (wb_rf_wa == ex_rs2)) begin
            out_rd1 = wb_wd;
        end
    end

endmodule


module MUX1 #(parameter WIDTH = 32) (
    input  [WIDTH-1:0] src0,
    input  [WIDTH-1:0] src1,
    input              sel,
    output [WIDTH-1:0] res
);
    assign res = sel ? src1 : src0;
endmodule

module MUX2 # (
    parameter               WIDTH                   = 32
)(
    input                   [WIDTH-1 : 0]           src0, src1, src2, src3,
    input                   [      1 : 0]           sel,

    output                  [WIDTH-1 : 0]           res
);

    assign res = sel[1] ? (sel[0] ? src3 : src2) : (sel[0] ? src1 : src0);

endmodule

module NPC #(parameter WIDTH=32)(
    input      [WIDTH-1:0] src0, src1, src2,
    input      [1:0]       sel,
    output     [WIDTH-1:0] res
);
    assign res = sel[1] ? src2 : (sel[0] ? src1 : src0);
endmodule


module PC (
    input             clk,
    input             rst,
    input             en,
    input             stall,
    input             flush,
    input      [31:0] npc,
    output reg [31:0] pc
);

    // PC 在流水线中相当于一个段间寄存器：
    // 优先级：rst > flush > (en && ~stall)
    // - flush: 当发生分支/跳转，需要立刻将 PC 更新为 NPC（丢弃 IF/ID、ID/EX 中的错误指令）
    // - stall: 当流水线暂停时，PC 保持不更新
    always @(posedge clk or posedge rst) begin
        if (rst)
            pc <= 32'h00400000;
        else if (flush)
            pc <= npc;
        else if (en && ~stall)
            pc <= npc;
    end
endmodule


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
    input       [4:0]   rf_ra0_in,
    input       [4:0]   rf_ra1_in,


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
    output reg  [4:0]   rf_ra0_out,
    output reg  [4:0]   rf_ra1_out,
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
        rf_ra0_out      <= 5'd0;
        rf_ra1_out      <= 5'd0;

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
            rf_ra0_out      <= 5'd0;
            rf_ra1_out      <= 5'd0;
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
            rf_ra0_out      <= rf_ra0_in;
            rf_ra1_out      <= rf_ra1_in;


            dmem_we_out     <= dmem_we_in;
            dmem_addr_out   <= dmem_addr_in;
            dmem_wdata_out  <= dmem_wdata_in;
        end
    end
end

endmodule


module REGFILE (
    input                   [ 0 : 0]        clk,

    input                   [ 4 : 0]        rf_ra0,      // 读地址1
    input                   [ 4 : 0]        rf_ra1,      // 读地址2
    input                   [ 4 : 0]        rf_wa,       // 写地址
    input                   [ 0 : 0]        rf_we,       // 写使能信号
    input                   [31 : 0]        rf_wd,       // 写数据

    output                  [31 : 0]        rf_rd0,      // 读数据1
    output                  [31 : 0]        rf_rd1       // 读数据2
);

    reg [31 : 0] reg_file [0 : 31];

    // 初始化寄存器，全部清零
    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            reg_file[i] = 0;
    end

    // 时序逻辑：时钟上升沿写寄存器
    always @(posedge clk) begin
        if(rf_we && rf_wa != 5'd0) begin
            reg_file[rf_wa] <= rf_wd;
        end
    end
    // 组合逻辑：读寄存器，写优先判断
    // 读端口0
    assign rf_rd0 = (rf_we && (rf_ra0 == rf_wa) && (rf_wa != 5'd0)) ? rf_wd : reg_file[rf_ra0];
    
    // 读端口1
    assign rf_rd1 = (rf_we && (rf_ra1 == rf_wa) && (rf_wa != 5'd0)) ? rf_wd : reg_file[rf_ra1];

endmodule


module SegCtrl (
    input         rf_we_ex,
    input  [1:0]  rf_wd_sel_ex,
    input  [4:0]  rf_wa_ex,
    input  [4:0]  rf_ra0_id,
    input  [4:0]  rf_ra1_id,
    input  [1:0]  npc_sel_ex,

    output reg    stall_pc,
    output reg    stall_if_id,
    output reg    flush_if_id,
    output reg    flush_id_ex
);

    // 1. Load-Use 冒险：如果 EX 级是 load 并且 ID 级源寄存器依赖该目标
    //    则暂停 PC 与 IF/ID，向 ID/EX 注入 bubble。
    // 2. 控制冒险：EX 级分支/跳转成功时，清空 IF/ID 与 ID/EX。
    always @(*) begin
        stall_pc      = 1'b0;
        stall_if_id   = 1'b0;
        flush_if_id   = 1'b0;
        flush_id_ex   = 1'b0;

        if (rf_we_ex && rf_wa_ex != 5'd0 && rf_wd_sel_ex == 2'b10 &&
            (rf_wa_ex == rf_ra0_id || rf_wa_ex == rf_ra1_id)) begin
            stall_pc      = 1'b1;
            stall_if_id   = 1'b1;
            flush_id_ex   = 1'b1;
        end
        else if (npc_sel_ex != 2'b00) begin
            flush_if_id   = 1'b1;
            flush_id_ex   = 1'b1;
        end
    end

endmodule


module SLU(
    input      [31:0] addr,
    input      [3:0]  dmem_access,
    input      [31:0] rd_in,
    input      [31:0] wd_in,
    output reg [31:0] rd_out,
    output reg [31:0] wd_out
);
wire [1:0] byte_offset = addr[1:0];
always @(*) begin
    rd_out = 32'd0;
    wd_out = 32'd0;
    case(dmem_access)
        4'b0001: rd_out = rd_in;                          // lw
        4'b0010: begin // lh
            if(byte_offset == 2'b00) rd_out = {{16{rd_in[15]}}, rd_in[15:0]};
            else if(byte_offset == 2'b10) rd_out = {{16{rd_in[31]}}, rd_in[31:16]};
        end
        4'b0011: begin // lhu
            if(byte_offset == 2'b00) rd_out = {16'd0, rd_in[15:0]};
            else if(byte_offset == 2'b10) rd_out = {16'd0, rd_in[31:16]};
        end
        4'b0100: begin // lb
            case(byte_offset)
                2'b00: rd_out = {{24{rd_in[7]}}, rd_in[7:0]};
                2'b01: rd_out = {{24{rd_in[15]}}, rd_in[15:8]};
                2'b10: rd_out = {{24{rd_in[23]}}, rd_in[23:16]};
                2'b11: rd_out = {{24{rd_in[31]}}, rd_in[31:24]};
            endcase
        end
        4'b0101: begin // lbu
            case(byte_offset)
                2'b00: rd_out = {24'd0, rd_in[7:0]};
                2'b01: rd_out = {24'd0, rd_in[15:8]};
                2'b10: rd_out = {24'd0, rd_in[23:16]};
                2'b11: rd_out = {24'd0, rd_in[31:24]};
            endcase
        end
        4'b1001: wd_out = wd_in;                          // sw
        4'b1010: begin // sh
            case(byte_offset)
                2'b00: wd_out = {rd_in[31:16], wd_in[15:0]};
                2'b10: wd_out = {wd_in[15:0], rd_in[15:0]};
                default: wd_out = 32'd0;
            endcase
        end
        4'b1011: begin // sb
            case(byte_offset)
                2'b00: wd_out = {rd_in[31:8], wd_in[7:0]};
                2'b01: wd_out = {rd_in[31:16], wd_in[7:0], rd_in[7:0]};
                2'b10: wd_out = {rd_in[31:24], wd_in[7:0], rd_in[15:0]};
                2'b11: wd_out = {wd_in[7:0], rd_in[23:0]};
            endcase
        end
        default: begin rd_out = 32'd0; wd_out = 32'd0; end
    endcase
end
endmodule