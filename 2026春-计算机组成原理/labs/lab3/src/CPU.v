`define HALT_INST 32'h00100073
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

    // ========== 内部信号定义 ==========
    wire        [31:0]      cur_pc;             // 当前指令地址
    wire        [31:0]      cur_npc;            // 下一指令地址
    wire        [31:0]      pc_plus4;           // PC + 4
    wire        [31:0]      inst;               // 当前指令

    // 译码器输出
    wire        [4:0]       alu_op;
    wire        [31:0]      imm;
    wire        [4:0]       rf_ra0;
    wire        [4:0]       rf_ra1;
    wire        [4:0]       rf_wa;
    wire                    rf_we;
    wire                    alu_src0_sel;
    wire                    alu_src1_sel;

    // 寄存器堆输出
    wire        [31:0]      rf_rd0;
    wire        [31:0]      rf_rd1;

    // ALU 输入/输出
    wire        [31:0]      alu_src0;
    wire        [31:0]      alu_src1;
    wire        [31:0]      alu_res;

    // 寄存器堆写数据 (来自 ALU 结果，后续可增加来自数据存储器的选择)
    wire        [31:0]      rf_wd = alu_res;

    // 数据存储器接口（本次实验暂时不使用，置为默认值）
    assign dmem_we   = 1'b0;
    assign dmem_addr = 32'b0;
    assign dmem_wdata= 32'b0;

    // ========== 模块例化 ==========

    // 1. PC 寄存器
    PC my_pc (
        .clk    (clk),
        .rst    (rst),
        .en     (global_en),
        .npc    (cur_npc),
        .pc     (cur_pc)
    );

    // 2. PC + 4 加法器
    assign pc_plus4 = cur_pc + 32'd4;
    // 暂时将下一指令地址设为 PC+4（后续分支跳转时需扩展为选择器）
    assign cur_npc = pc_plus4;

    // 3. 指令存储器地址输出
    assign imem_raddr = cur_pc;
    assign inst = imem_rdata;

    // 4. 译码器
    DECODE my_decode (
        .inst           (inst),
        .alu_op         (alu_op),
        .imm            (imm),
        .rf_ra0         (rf_ra0),
        .rf_ra1         (rf_ra1),
        .rf_wa          (rf_wa),
        .rf_we          (rf_we),
        .alu_src0_sel   (alu_src0_sel),
        .alu_src1_sel   (alu_src1_sel)
    );

    // 5. 寄存器堆（带 Debug 接口）
    REGFILE my_regfile (
        .clk            (clk),
        .rf_ra0         (rf_ra0),
        .rf_ra1         (rf_ra1),
        .rf_rd0         (rf_rd0),
        .rf_rd1         (rf_rd1),
        .rf_wa          (rf_wa),
        .rf_we          (rf_we),
        .rf_wd          (rf_wd),
        .debug_reg_ra   (debug_reg_ra),
        .debug_reg_rd   (debug_reg_rd)
    );

    // 6. ALU 源操作数选择器 MUX0（alu_src0）
    MUX1 #(.WIDTH(32)) mux_alu_src0 (
        .src0   (rf_rd0),           // 当 alu_src0_sel=0 时选择寄存器值
        .src1   (cur_pc),           // 当 alu_src0_sel=1 时选择 PC
        .sel    (alu_src0_sel),
        .res    (alu_src0)
    );

    // 7. ALU 源操作数选择器 MUX1（alu_src1）
    MUX1 #(.WIDTH(32)) mux_alu_src1 (
        .src0   (rf_rd1),           // 当 alu_src1_sel=0 时选择寄存器值
        .src1   (imm),              // 当 alu_src1_sel=1 时选择立即数
        .sel    (alu_src1_sel),
        .res    (alu_src1)
    );

    // 8. ALU
    ALU my_alu (
        .alu_src0   (alu_src0),
        .alu_src1   (alu_src1),
        .alu_op     (alu_op),
        .alu_res    (alu_res)
    );

    // ========== Commit 调试信息记录 ==========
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
            // 每个指令执行周期记录调试信息
            commit_reg          <= 1'b1;
            commit_pc_reg       <= cur_pc;
            commit_instr_reg    <= inst;
            commit_halt_reg     <= inst == `HALT_INST;                      
            commit_reg_we_reg   <= rf_we;                    // 是否写寄存器
            commit_reg_wa_reg   <= rf_wa;                    // 写寄存器地址
            commit_reg_wd_reg   <= rf_wd;                    // 写数据
            commit_dmem_we_reg  <= 1'b0;                     // 本实验未实现数据存储
            commit_dmem_wa_reg  <= 32'b0;
            commit_dmem_wd_reg  <= 32'b0;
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