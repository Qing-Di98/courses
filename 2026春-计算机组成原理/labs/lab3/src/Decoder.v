module DECODE (
    input                   [31 : 0]            inst,

    output                  [ 4 : 0]            alu_op,
    output                  [31 : 0]            imm,

    output                  [ 4 : 0]            rf_ra0,
    output                  [ 4 : 0]            rf_ra1,
    output                  [ 4 : 0]            rf_wa,
    output                  [ 0 : 0]            rf_we,

    output                  [ 0 : 0]            alu_src0_sel,
    output                  [ 0 : 0]            alu_src1_sel
);

    // ALU 操作码定义 (与 ALU 模块一致)
    localparam ADD  = 5'b00000;
    localparam SUB  = 5'b00010;
    localparam SLT  = 5'b00100;
    localparam SLTU = 5'b00101;
    localparam AND  = 5'b01001;
    localparam OR   = 5'b01010;
    localparam XOR  = 5'b01011;
    localparam SLL  = 5'b01110;
    localparam SRL  = 5'b01111;
    localparam SRA  = 5'b10000;
    localparam SRCO = 5'b10001;
    localparam SRC1 = 5'b10010;

    // 指令字段提取
    wire [6:0] opcode = inst[6:0];
    wire [4:0] rd     = inst[11:7];
    wire [4:0] rs1    = inst[19:15];
    wire [4:0] rs2    = inst[24:20];
    wire [2:0] funct3 = inst[14:12];
    wire [6:0] funct7 = inst[31:25];
    wire [4:0] shamt  = inst[24:20];   // 用于移位立即数

    // 立即数生成 (组合逻辑)
    reg [31:0] imm_reg;
    always @(*) begin
        case (opcode)
            7'b0110111: imm_reg = { inst[31:12], 12'b0 };                     // lui
            7'b0010111: imm_reg = { inst[31:12], 12'b0 };                     // auipc
            7'b1101111: imm_reg = { {12{inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0 }; // jal
            7'b1100111: imm_reg = { {20{inst[31]}}, inst[31:20] };            // jalr
            7'b1100011: imm_reg = { {20{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0 }; // b-type
            7'b0000011: imm_reg = { {20{inst[31]}}, inst[31:20] };            // lw/lh/lb/lbu
            7'b0100011: imm_reg = { {20{inst[31]}}, inst[31:25], inst[11:7] }; // sw/sh/sb
            7'b0010011: imm_reg = { {20{inst[31]}}, inst[31:20] };            // addi/slti/andi/ori/xori/slli/srli/srai
            default:     imm_reg = 32'b0;
        endcase
    end
    assign imm = imm_reg;

    // 控制信号生成
    reg [4:0]  alu_op_reg;
    reg [4:0]  rf_ra0_reg, rf_ra1_reg, rf_wa_reg;
    reg        rf_we_reg;
    reg        alu_src0_sel_reg, alu_src1_sel_reg;

    always @(*) begin
        // 默认值
        alu_op_reg      = ADD;
        rf_ra0_reg      = rs1;
        rf_ra1_reg      = rs2;
        rf_wa_reg       = rd;
        rf_we_reg       = 1'b0;
        alu_src0_sel_reg = 1'b0;
        alu_src1_sel_reg = 1'b0;

        case (opcode)
            7'b0110011: begin  // R-type
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b0;
                case ({funct7, funct3})
                    {7'b0000000, 3'b000}: alu_op_reg = ADD;   // add
                    {7'b0100000, 3'b000}: alu_op_reg = SUB;   // sub
                    {7'b0000000, 3'b001}: alu_op_reg = SLL;   // sll
                    {7'b0000000, 3'b010}: alu_op_reg = SLT;   // slt
                    {7'b0000000, 3'b011}: alu_op_reg = SLTU;  // sltu
                    {7'b0000000, 3'b100}: alu_op_reg = XOR;   // xor
                    {7'b0000000, 3'b101}: alu_op_reg = SRL;   // srl
                    {7'b0100000, 3'b101}: alu_op_reg = SRA;   // sra
                    {7'b0000000, 3'b110}: alu_op_reg = OR;    // or
                    {7'b0000000, 3'b111}: alu_op_reg = AND;   // and
                    default: alu_op_reg = ADD;
                endcase
            end

            7'b0010011: begin  // I-type 算术/逻辑/移位
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b1;  // 立即数
                case (funct3)
                    3'b000: alu_op_reg = ADD;   // addi
                    3'b010: alu_op_reg = SLT;   // slti
                    3'b011: alu_op_reg = SLTU;  // sltiu
                    3'b100: alu_op_reg = XOR;   // xori
                    3'b110: alu_op_reg = OR;    // ori
                    3'b111: alu_op_reg = AND;   // andi
                    3'b001: begin // slli
                        if (funct7 == 7'b0000000)
                            alu_op_reg = SLL;
                        else
                            alu_op_reg = ADD;
                    end
                    3'b101: begin // srli / srai
                        if (funct7 == 7'b0000000)
                            alu_op_reg = SRL;
                        else if (funct7 == 7'b0100000)
                            alu_op_reg = SRA;
                        else
                            alu_op_reg = ADD;
                    end
                    default: alu_op_reg = ADD;
                endcase
            end

            7'b0000011: begin  // 加载指令 (lw, lh, lb, lbu)
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b1;
                alu_op_reg = ADD;   // 地址计算
            end

            7'b0100011: begin  // 存储指令 (sw, sh, sb)
                rf_we_reg = 1'b0;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b1;
                alu_op_reg = ADD;   // 地址计算
            end

            7'b1100011: begin  // B-type 分支指令
                rf_we_reg = 1'b0;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b0;
                // 比较操作使用 ALU 减法或比较
                case (funct3)
                    3'b000: alu_op_reg = SUB;   // beq  (实际比较相等用减法结果为零)
                    3'b001: alu_op_reg = SUB;   // bne
                    3'b100: alu_op_reg = SLT;   // blt
                    3'b101: alu_op_reg = SLT;   // bge (用 slt 取反)
                    3'b110: alu_op_reg = SLTU;  // bltu
                    3'b111: alu_op_reg = SLTU;  // bgeu
                    default: alu_op_reg = SUB;
                endcase
            end

            7'b0110111: begin  // lui
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;
                alu_src1_sel_reg = 1'b1;
                alu_op_reg = SRC1;   // 直接输出 imm (已左移12位)
            end

            7'b0010111: begin  // auipc
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b1;  // PC
                alu_src1_sel_reg = 1'b1;  // imm
                alu_op_reg = ADD;
            end

            7'b1101111: begin  // jal
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b1;  // PC
                alu_src1_sel_reg = 1'b1;  // imm (跳转偏移)
                alu_op_reg = ADD;         // 计算 PC+4 写入 rd (实际上 PC+4 由上层提供，这里用 ADD 占位)
                // 注意：实际写入 rd 的值是 PC+4，而跳转地址是 PC+imm，本模块不处理跳转
            end

            7'b1100111: begin  // jalr
                rf_we_reg = 1'b1;
                alu_src0_sel_reg = 1'b0;  // rs1
                alu_src1_sel_reg = 1'b1;  // imm
                alu_op_reg = ADD;         // 计算 rs1 + imm 作为跳转地址，同时写 rd = PC+4
            end

            default: begin
                rf_we_reg = 1'b0;
                alu_op_reg = ADD;
            end
        endcase
    end

    assign alu_op        = alu_op_reg;
    assign rf_ra0        = rf_ra0_reg;
    assign rf_ra1        = rf_ra1_reg;
    assign rf_wa         = rf_wa_reg;
    assign rf_we         = rf_we_reg;
    assign alu_src0_sel  = alu_src0_sel_reg;
    assign alu_src1_sel  = alu_src1_sel_reg;

endmodule