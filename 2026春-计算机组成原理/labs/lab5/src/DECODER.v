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
// ===================== 新增：NOP指令机器码 =====================
`define NOP_INST            32'h00000013    // NOP指令：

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

// ===================== 核心译码 =====================
always @(*) begin
    // 默认值
    alu_op      = `ADD;
    br_type     = 4'b0000;
    dmem_access = 4'b0000;

    // ==============判断NOP，直接输出空操作 ================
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

            // ===================== Load 指令 =====================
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

            // ===================== Store 指令 =====================
            7'b0100011: begin
                alu_op = `ADD;
                case(func3)
                    3'b010: dmem_access = 4'b1001; // sw
                    3'b001: dmem_access = 4'b1010; // sh
                    3'b000: dmem_access = 4'b1011; // sb
                    default: dmem_access = 4'b0000;
                endcase
            end

            // ===================== 分支指令 =====================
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

            // =====================  跳转指令 =====================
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