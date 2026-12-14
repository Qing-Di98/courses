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

    `define HALT_INST 32'h00100073

    // ---------- PC 和 NPC ----------
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;
    wire [31:0] pc_branch, pc_jump, npc;

    // 译码器输出
    wire [31:0] imm;
    wire [4:0]  alu_op;
    wire [3:0]  dmem_op;
    wire [4:0]  rf_ra0, rf_ra1, rf_wa;
    wire        rf_we;
    wire [1:0]  rf_wd_sel;
    wire        alu_src0_sel, alu_src1_sel;
    wire [2:0]  br_type;
    wire        jump_en; // 不使用

    // 指令 opcode 提取
    wire [31:0] inst = imem_rdata;
    wire [6:0]  opcode = inst[6:0];

    // 跳转判断（无条件）
    wire is_jal  = (opcode == 7'b1101111);
    wire is_jalr = (opcode == 7'b1100111);
    wire jump_taken = is_jal || is_jalr;

    // 分支判断（有条件）
    wire is_branch = (opcode == 7'b1100011);
    wire branch_taken_raw;
    wire branch_taken = is_branch && branch_taken_raw;

    // 分支目标地址
    assign pc_branch = pc + imm;
    // 跳转目标地址（来自 ALU 结果，最低位清零）
    wire [31:0] alu_res;
    assign pc_jump = {alu_res[31:1], 1'b0};

    // NPC 选择信号
    reg [1:0] npc_sel;
    always @(*) begin
        if (jump_taken)
            npc_sel = 2'b10;
        else if (branch_taken)
            npc_sel = 2'b01;
        else
            npc_sel = 2'b00;
    end

    // NPC 选择器
    reg [31:0] npc_reg;
    always @(*) begin
        case (npc_sel)
            2'b01: npc_reg = pc_branch;
            2'b10: npc_reg = pc_jump;
            default: npc_reg = pc_plus4;
        endcase
    end
    assign npc = npc_reg;

    // PC 更新
    always @(posedge clk or posedge rst) begin
        if (rst)
            pc <= 32'h00400000;
        else if (global_en)
            pc <= npc;
    end
    assign imem_raddr = pc;

    // ---------- 译码器 ----------
    DECODER decoder (
        .inst(inst),
        .alu_op(alu_op),
        .dmem_op(dmem_op),
        .imm(imm),
        .rf_ra0(rf_ra0),
        .rf_ra1(rf_ra1),
        .rf_wa(rf_wa),
        .rf_we(rf_we),
        .rf_wd_sel(rf_wd_sel),
        .alu_src0_sel(alu_src0_sel),
        .alu_src1_sel(alu_src1_sel),
        .br_type(br_type),
        .jump_en(jump_en)
    );

    // ---------- 寄存器堆 ----------
    reg [31:0] reg_file [0:31];
    integer i;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1)
                reg_file[i] <= 32'b0;
        end else if (rf_we && (rf_wa != 5'b0)) begin
            reg_file[rf_wa] <= rf_wd_final;
        end
    end

    wire [31:0] rf_rd0 = (rf_ra0 == 5'b0) ? 32'b0 : reg_file[rf_ra0];
    wire [31:0] rf_rd1 = (rf_ra1 == 5'b0) ? 32'b0 : reg_file[rf_ra1];
    assign debug_reg_rd = (debug_reg_ra == 5'b0) ? 32'b0 : reg_file[debug_reg_ra];

    // ---------- ALU 输入选择 ----------
    wire [31:0] alu_src0, alu_src1;
    MUX1 #(.WIDTH(32)) mux_alu_src0 (
        .src0(rf_rd0),
        .src1(pc),
        .sel(alu_src0_sel),
        .res(alu_src0)
    );
    MUX1 #(.WIDTH(32)) mux_alu_src1 (
        .src0(rf_rd1),
        .src1(imm),
        .sel(alu_src1_sel),
        .res(alu_src1)
    );

    // ---------- ALU ----------
    ALU alu_inst (
        .alu_src0(alu_src0),
        .alu_src1(alu_src1),
        .alu_op(alu_op),
        .alu_res(alu_res)
    );

    // ---------- 分支模块 ----------
    BRANCH branch_inst (
        .br_src0(rf_rd0),
        .br_src1(rf_rd1),
        .br_type(br_type),
        .branch_taken(branch_taken_raw)
    );

    // ---------- 访存处理单元 ----------
    wire        dmem_we_sig;
    wire [31:0] dmem_wdata_adj, dmem_rdata_adj;
    wire [31:0] dmem_addr_calc = alu_res;

    SLU slu_inst (
        .dmem_rdata(dmem_rdata),
        .dmem_addr(dmem_addr_calc),
        .dmem_op(dmem_op),
        .wdata_in(rf_rd1),
        .load_data(dmem_rdata_adj),
        .wdata_out(dmem_wdata_adj)
    );

    assign dmem_we_sig = (dmem_op == 4'b1001) || (dmem_op == 4'b1010) || (dmem_op == 4'b1011);
    assign dmem_we    = dmem_we_sig;
    assign dmem_addr  = dmem_addr_calc;
    assign dmem_wdata = dmem_wdata_adj;

    // ---------- 寄存器堆写回选择器 ----------
    wire [31:0] rf_wd_final;
    MUX2 mux_rf_wd (
        .src0(alu_res),
        .src1(dmem_rdata_adj),
        .src2(pc_plus4),
        .src3(32'b0),
        .sel(rf_wd_sel),
        .res(rf_wd_final)
    );

    // ---------- Commit 调试信号 ----------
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
        end else if (global_en) begin
            commit_reg          <= 1'b1;
            commit_pc_reg       <= pc;
            commit_instr_reg    <= inst;
            commit_halt_reg     <= (inst == `HALT_INST);
            commit_reg_we_reg   <= rf_we;
            commit_reg_wa_reg   <= rf_wa;
            commit_reg_wd_reg   <= rf_wd_final;
            commit_dmem_we_reg  <= dmem_we_sig;
            commit_dmem_wa_reg  <= dmem_addr_calc;
            commit_dmem_wd_reg  <= dmem_wdata_adj;
        end
    end

    assign commit           = commit_reg;
    assign commit_pc        = commit_pc_reg;
    assign commit_instr     = commit_instr_reg;
    assign commit_halt      = commit_halt_reg;
    assign commit_reg_we    = commit_reg_we_reg;
    assign commit_reg_wa    = commit_reg_wa_reg;
    assign commit_reg_wd    = commit_reg_wd_reg;
    assign commit_dmem_we   = commit_dmem_we_reg;
    assign commit_dmem_wa   = commit_dmem_wa_reg;
    assign commit_dmem_wd   = commit_dmem_wd_reg;

endmodule

module PC (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,
    input                   [ 0 : 0]            en,
    input                   [31 : 0]            npc,
    output      reg         [31 : 0]            pc
);

    always @(posedge clk) begin
        if (rst) begin
            pc <= 32'h00400000;     // RV32I 程序起始地址
        end else if (en) begin
            pc <= npc;
        end
    end

endmodule



module NPC (
    input  [31:0] pc_plus4,
    input  [31:0] branch_target,
    input  [31:0] jump_target,
    input  [1:0]  npc_sel,   // 00: pc+4, 01: branch, 10: jump, 11: reserved
    output [31:0] npc
);
    assign npc = (npc_sel == 2'b01) ? branch_target :
                 (npc_sel == 2'b10) ? jump_target : pc_plus4;
endmodule


module REGFILE (
    input                   [ 0 : 0]        clk,
    input                   [ 0 : 0]        rst,
    input                   [ 4 : 0]        rf_ra0,
    input                   [ 4 : 0]        rf_ra1,
    output                  [31 : 0]        rf_rd0,
    output                  [31 : 0]        rf_rd1,
    input                   [ 4 : 0]        rf_wa,
    input                   [ 0 : 0]        rf_we,
    input                   [31 : 0]        rf_wd,
    input                   [ 4 : 0]        debug_reg_ra,
    output                  [31 : 0]        debug_reg_rd
);
    reg [31:0] reg_file [0:31];
    integer i;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1)
                reg_file[i] <= 32'b0;
        end else if (rf_we && (rf_wa != 5'b0)) begin
            reg_file[rf_wa] <= rf_wd;
        end
    end
    assign rf_rd0 = (rf_ra0 == 5'b0) ? 32'b0 : reg_file[rf_ra0];
    assign rf_rd1 = (rf_ra1 == 5'b0) ? 32'b0 : reg_file[rf_ra1];
    assign debug_reg_rd = (debug_reg_ra == 5'b0) ? 32'b0 : reg_file[debug_reg_ra];
endmodule



module MUX1 #(parameter WIDTH = 32) (
    input  [WIDTH-1:0] src0,
    input  [WIDTH-1:0] src1,
    input              sel,
    output [WIDTH-1:0] res
);
    assign res = sel ? src1 : src0;
endmodule


module MUX2 (
    input  [31:0] src0,
    input  [31:0] src1,
    input  [31:0] src2,
    input  [31:0] src3,
    input  [1:0]  sel,
    output [31:0] res
);
    assign res = (sel == 2'b00) ? src0 :
                 (sel == 2'b01) ? src1 :
                 (sel == 2'b10) ? src2 : src3;
endmodule


`define ADD   5'b00000
`define SUB   5'b00010
`define SLT   5'b00100
`define SLTU  5'b00101
`define AND   5'b01001
`define OR    5'b01010
`define XOR   5'b01011
`define SLL   5'b01110
`define SRL   5'b01111
`define SRA   5'b10000
`define SRCO  5'b10001
`define SRC1  5'b10010

module ALU (
    input  [31:0] alu_src0,
    input  [31:0] alu_src1,
    input  [4:0]  alu_op,
    output reg [31:0] alu_res
);
    always @(*) begin
        case(alu_op)
            `ADD  : alu_res = alu_src0 + alu_src1;
            `SUB  : alu_res = alu_src0 - alu_src1;
            `SLT  : alu_res = ($signed(alu_src0) < $signed(alu_src1)) ? 32'd1 : 32'd0;
            `SLTU : alu_res = (alu_src0 < alu_src1) ? 32'd1 : 32'd0;
            `AND  : alu_res = alu_src0 & alu_src1;
            `OR   : alu_res = alu_src0 | alu_src1;
            `XOR  : alu_res = alu_src0 ^ alu_src1;
            `SLL  : alu_res = alu_src0 << alu_src1[4:0];
            `SRL  : alu_res = alu_src0 >> alu_src1[4:0];
            `SRA  : alu_res = $signed(alu_src0) >>> alu_src1[4:0];
            `SRCO : alu_res = alu_src0;
            `SRC1 : alu_res = alu_src1;
            default: alu_res = 32'h0;
        endcase
    end
endmodule


module DECODER (
    input  [31:0] inst,

    // 原有输出
    output [4:0]  alu_op,
    output [31:0] imm,
    output [4:0]  rf_ra0,
    output [4:0]  rf_ra1,
    output [4:0]  rf_wa,
    output        rf_we,
    output        alu_src0_sel,
    output        alu_src1_sel,

    // 新增输出
    output [3:0]  dmem_op,      // 访存操作类型 (见说明)
    output [1:0]  rf_wd_sel,    // 寄存器写回数据选择: 00: ALU, 01: 数据存储器, 10: PC+4, 11: 0
    output [2:0]  br_type,      // 分支类型 (同BRANCH模块定义)
    output        jump_en       // 跳转使能 (jal/jalr)
);

    // 指令字段
    wire [6:0] opcode = inst[6:0];
    wire [4:0] rd     = inst[11:7];
    wire [4:0] rs1    = inst[19:15];
    wire [4:0] rs2    = inst[24:20];
    wire [2:0] funct3 = inst[14:12];
    wire [6:0] funct7 = inst[31:25];
    wire [4:0] shamt  = inst[24:20];

    // ALU操作码定义 (与ALU.v一致)
    localparam ADD  = 5'b00000, SUB = 5'b00010, SLT = 5'b00100, SLTU = 5'b00101,
               AND  = 5'b01001, OR  = 5'b01010, XOR = 5'b01011,
               SLL  = 5'b01110, SRL = 5'b01111, SRA = 5'b10000,
               SRCO = 5'b10001, SRC1 = 5'b10010;

    // 立即数生成
    reg [31:0] imm_reg;
    always @(*) begin
        case (opcode)
            7'b0110111, 7'b0010111: imm_reg = { inst[31:12], 12'b0 };      // lui, auipc
            7'b1101111: imm_reg = { {12{inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0 }; // jal
            7'b1100111: imm_reg = { {20{inst[31]}}, inst[31:20] };         // jalr
            7'b1100011: imm_reg = { {20{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0 }; // b-type
            7'b0000011, 7'b0010011: imm_reg = { {20{inst[31]}}, inst[31:20] }; // load, I-type
            7'b0100011: imm_reg = { {20{inst[31]}}, inst[31:25], inst[11:7] }; // store
            default: imm_reg = 32'b0;
        endcase
    end
    assign imm = imm_reg;

    // 控制信号寄存器
    reg [4:0]  alu_op_reg;
    reg [4:0]  rf_ra0_reg, rf_ra1_reg, rf_wa_reg;
    reg        rf_we_reg;
    reg        alu_src0_sel_reg, alu_src1_sel_reg;
    reg [3:0]  dmem_op_reg;
    reg [1:0]  rf_wd_sel_reg;
    reg [2:0]  br_type_reg;
    reg        jump_en_reg;

    always @(*) begin
        // 默认值
        alu_op_reg      = ADD;
        rf_ra0_reg      = rs1;
        rf_ra1_reg      = rs2;
        rf_wa_reg       = rd;
        rf_we_reg       = 1'b0;
        alu_src0_sel_reg = 1'b0;
        alu_src1_sel_reg = 1'b0;
        dmem_op_reg     = 4'b0000;   // 无访存
        rf_wd_sel_reg   = 2'b00;     // 默认写回ALU结果
        br_type_reg     = 3'b000;
        jump_en_reg     = 1'b0;

        case (opcode)
            // -------------------- R-type --------------------
            7'b0110011: begin
                rf_we_reg = 1'b1;
                case ({funct7, funct3})
                    {7'b0000000, 3'b000}: alu_op_reg = ADD;
                    {7'b0100000, 3'b000}: alu_op_reg = SUB;
                    {7'b0000000, 3'b001}: alu_op_reg = SLL;
                    {7'b0000000, 3'b010}: alu_op_reg = SLT;
                    {7'b0000000, 3'b011}: alu_op_reg = SLTU;
                    {7'b0000000, 3'b100}: alu_op_reg = XOR;
                    {7'b0000000, 3'b101}: alu_op_reg = SRL;
                    {7'b0100000, 3'b101}: alu_op_reg = SRA;
                    {7'b0000000, 3'b110}: alu_op_reg = OR;
                    {7'b0000000, 3'b111}: alu_op_reg = AND;
                    default: alu_op_reg = ADD;
                endcase
            end

            // -------------------- I-type (算术/逻辑/移位) --------------------
            7'b0010011: begin
                rf_we_reg = 1'b1;
                alu_src1_sel_reg = 1'b1;
                case (funct3)
                    3'b000: alu_op_reg = ADD;
                    3'b010: alu_op_reg = SLT;
                    3'b011: alu_op_reg = SLTU;
                    3'b100: alu_op_reg = XOR;
                    3'b110: alu_op_reg = OR;
                    3'b111: alu_op_reg = AND;
                    3'b001: alu_op_reg = SLL;               // slli
                    3'b101: alu_op_reg = (funct7[5] ? SRA : SRL); // srai / srli
                    default: alu_op_reg = ADD;
                endcase
            end

            // -------------------- lui --------------------
            7'b0110111: begin
                rf_we_reg = 1'b1;
                alu_src1_sel_reg = 1'b1;
                alu_op_reg = SRC1;      // 直接输出 imm
                rf_wd_sel_reg = 2'b00;  // ALU结果
            end

            // -------------------- auipc --------------------
            7'b0010111: begin
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b1;   // PC
                alu_src1_sel_reg = 1'b1;   // imm
                alu_op_reg = ADD;
                rf_wd_sel_reg = 2'b00;
            end

            // -------------------- 分支指令 --------------------
            7'b1100011: begin
                rf_we_reg = 1'b0;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b0;
                case (funct3)
                    3'b000: br_type_reg = 3'b000; // beq
                    3'b001: br_type_reg = 3'b001; // bne
                    3'b100: br_type_reg = 3'b010; // blt
                    3'b101: br_type_reg = 3'b011; // bge
                    3'b110: br_type_reg = 3'b100; // bltu
                    3'b111: br_type_reg = 3'b101; // bgeu
                    default: br_type_reg = 3'b000;
                endcase
            end

            // -------------------- jal --------------------
            7'b1101111: begin
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b1;   // PC
                alu_src1_sel_reg = 1'b1;   // imm
                alu_op_reg = ADD;
                rf_wd_sel_reg = 2'b10;     // 写回 PC+4
                jump_en_reg = 1'b1;
            end

            // -------------------- jalr --------------------
            7'b1100111: begin
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;   // rs1
                alu_src1_sel_reg = 1'b1;   // imm
                alu_op_reg = ADD;
                rf_wd_sel_reg = 2'b10;     // 写回 PC+4
                jump_en_reg = 1'b1;
            end

            // -------------------- 加载指令 --------------------
            7'b0000011: begin
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;   // rs1
                alu_src1_sel_reg = 1'b1;   // imm
                alu_op_reg = ADD;
                rf_wd_sel_reg = 2'b01;     // 写回数据存储器读数据
                case (funct3)
                    3'b000: dmem_op_reg = 4'b0001; // lb
                    3'b001: dmem_op_reg = 4'b0010; // lh
                    3'b010: dmem_op_reg = 4'b0011; // lw
                    3'b100: dmem_op_reg = 4'b0100; // lbu
                    3'b101: dmem_op_reg = 4'b0101; // lhu
                    default: dmem_op_reg = 4'b0000;
                endcase
            end

            // -------------------- 存储指令 --------------------
            7'b0100011: begin
                rf_we_reg = 1'b0;
                alu_src0_sel_reg = 1'b0;   // rs1
                alu_src1_sel_reg = 1'b1;   // imm
                alu_op_reg = ADD;
                case (funct3)
                    3'b000: dmem_op_reg = 4'b1001; // sb
                    3'b001: dmem_op_reg = 4'b1010; // sh
                    3'b010: dmem_op_reg = 4'b1011; // sw
                    default: dmem_op_reg = 4'b0000;
                endcase
            end

            default: ;
        endcase
    end

    assign alu_op        = alu_op_reg;
    assign rf_ra0        = rf_ra0_reg;
    assign rf_ra1        = rf_ra1_reg;
    assign rf_wa         = rf_wa_reg;
    assign rf_we         = rf_we_reg;
    assign alu_src0_sel  = alu_src0_sel_reg;
    assign alu_src1_sel  = alu_src1_sel_reg;
    assign dmem_op       = dmem_op_reg;
    assign rf_wd_sel     = rf_wd_sel_reg;
    assign br_type       = br_type_reg;
    assign jump_en       = jump_en_reg;

endmodule


module BRANCH (
    input  [31:0] br_src0,
    input  [31:0] br_src1,
    input  [2:0]  br_type,
    output        branch_taken
);
    reg taken;
    always @(*) begin
        case (br_type)
            3'b000: taken = (br_src0 == br_src1);
            3'b001: taken = (br_src0 != br_src1);
            3'b010: taken = ($signed(br_src0) < $signed(br_src1));
            3'b011: taken = ($signed(br_src0) >= $signed(br_src1));
            3'b100: taken = (br_src0 < br_src1);
            3'b101: taken = (br_src0 >= br_src1);
            default: taken = 1'b0;
        endcase
    end
    assign branch_taken = taken;
endmodule


module SLU (
    input  [31:0] dmem_rdata,
    input  [31:0] dmem_addr,
    input  [3:0]  dmem_op,
    input  [31:0] wdata_in,
    output [31:0] load_data,
    output [31:0] wdata_out,
    output        dmem_we
);
    wire [1:0] addr_low = dmem_addr[1:0];
    wire [31:0] rd_word = dmem_rdata;

    // Read data processing
    reg [31:0] load_reg;
    always @(*) begin
        case (dmem_op)
            4'b0001: begin // lb
                case (addr_low)
                    2'b00: load_reg = {{24{rd_word[7]}}, rd_word[7:0]};
                    2'b01: load_reg = {{24{rd_word[15]}}, rd_word[15:8]};
                    2'b10: load_reg = {{24{rd_word[23]}}, rd_word[23:16]};
                    2'b11: load_reg = {{24{rd_word[31]}}, rd_word[31:24]};
                endcase
            end
            4'b0010: begin // lh
                case (addr_low[1])
                    1'b0: load_reg = {{16{rd_word[15]}}, rd_word[15:0]};
                    1'b1: load_reg = {{16{rd_word[31]}}, rd_word[31:16]};
                endcase
            end
            4'b0011: load_reg = rd_word; // lw
            4'b0100: begin // lbu
                case (addr_low)
                    2'b00: load_reg = {24'b0, rd_word[7:0]};
                    2'b01: load_reg = {24'b0, rd_word[15:8]};
                    2'b10: load_reg = {24'b0, rd_word[23:16]};
                    2'b11: load_reg = {24'b0, rd_word[31:24]};
                endcase
            end
            4'b0101: begin // lhu
                case (addr_low[1])
                    1'b0: load_reg = {16'b0, rd_word[15:0]};
                    1'b1: load_reg = {16'b0, rd_word[31:16]};
                endcase
            end
            default: load_reg = 32'b0;
        endcase
    end
    assign load_data = load_reg;

    // Write data processing
    reg [31:0] wdata_reg;
    always @(*) begin
        case (dmem_op)
            4'b1001: begin // sb
                case (addr_low)
                    2'b00: wdata_reg = {rd_word[31:8], wdata_in[7:0]};
                    2'b01: wdata_reg = {rd_word[31:16], wdata_in[7:0], rd_word[7:0]};
                    2'b10: wdata_reg = {rd_word[31:24], wdata_in[7:0], rd_word[15:0]};
                    2'b11: wdata_reg = {wdata_in[7:0], rd_word[23:0]};
                endcase
            end
            4'b1010: begin // sh
                case (addr_low[1])
                    1'b0: wdata_reg = {rd_word[31:16], wdata_in[15:0]};
                    1'b1: wdata_reg = {wdata_in[15:0], rd_word[15:0]};
                endcase
            end
            4'b1011: wdata_reg = wdata_in; // sw
            default: wdata_reg = wdata_in;
        endcase
    end
    assign wdata_out = wdata_reg;
    assign dmem_we = (dmem_op == 4'b1001) || (dmem_op == 4'b1010) || (dmem_op == 4'b1011);
endmodule