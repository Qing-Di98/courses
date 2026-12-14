module ALU_tb();

    reg  [31:0] src0, src1;
    reg  [4:0]  sel;
    wire [31:0] res;

    // 实例化 ALU（假设模块名为 ALU，端口名为 alu_src0, alu_src1, alu_op, alu_res）
    ALU u_alu (
        .alu_src0(src0),
        .alu_src1(src1),
        .alu_op (sel),
        .alu_res(res)
    );

    initial begin
        $display("========== ALU Testbench Start ==========");
        $monitor("sel=%0d (%-4s), src0=0x%h, src1=0x%h, res=0x%h",
                 sel, get_op_name(sel), src0, src1, res);

        // ----- ADD (sel=0) -----
        sel = 5'b00000;
        src0 = 32'h00000001; src1 = 32'h00000002; #20;  // 1+2=3
        src0 = 32'hFFFFFFFE; src1 = 32'hFFFFFFFF; #20;  // -2 + (-1) = -3 (0xFFFFFFFD)

        // ----- SUB (sel=2) -----
        sel = 5'b00010;
        src0 = 32'h00000005; src1 = 32'h00000003; #20;  // 5-3=2
        src0 = 32'hFFFFFFF0; src1 = 32'h00000010; #20;  // -16-16=-32 (0xFFFFFFE0)

        // ----- SLT (sel=4) -----
        sel = 5'b00100;
        src0 = 32'h80000000; src1 = 32'h00000001; #20;  // -2^31 < 1 → 1
        src0 = 32'h00000005; src1 = 32'hFFFFFFFB; #20;  // 5 < -5? 假 → 0

        // ----- SLTU (sel=5) -----
        sel = 5'b00101;
        src0 = 32'h00000001; src1 = 32'h80000000; #20;  // 1 < 0x80000000 → 1
        src0 = 32'hFFFFFFFF; src1 = 32'h00000001; #20;  // 最大数 > 1 → 0

        // ----- AND (sel=9) -----
        sel = 5'b01001;
        src0 = 32'hA5A5A5A5; src1 = 32'h5A5A5A5A; #20;  // 全0
        src0 = 32'hFFFF0000; src1 = 32'h00FF00FF; #20;  // 0x00FF0000

        // ----- OR (sel=10) -----
        sel = 5'b01010;
        src0 = 32'hA5A5A5A5; src1 = 32'h5A5A5A5A; #20;  // 全1
        src0 = 32'hFFFF0000; src1 = 32'h0000FFFF; #20;  // 0xFFFFFFFF

        // ----- XOR (sel=11) -----
        sel = 5'b01011;
        src0 = 32'hA5A5A5A5; src1 = 32'hA5A5A5A5; #20;  // 0
        src0 = 32'hFFFF0000; src1 = 32'h00FF00FF; #20;  // 0xFF00FF00

        // ----- SLL (sel=14) -----
        sel = 5'b01110;
        src0 = 32'h00000001; src1 = 32'h00000004; #20;  // 1 << 4 = 16
        src0 = 32'h80000000; src1 = 32'h00000001; #20;  // 0x80000000 << 1 = 0

        // ----- SRL (sel=15) -----
        sel = 5'b01111;
        src0 = 32'h80000000; src1 = 32'h00000002; #20;  // 0x80000000 >> 2 = 0x20000000
        src0 = 32'h00000008; src1 = 32'h00000002; #20;  // 8 >> 2 = 2

        // ----- SRA (sel=16) -----
        sel = 5'b10000;
        src0 = 32'h80000000; src1 = 32'h00000002; #20;  // 算术右移 → 0xE0000000
        src0 = 32'h00000008; src1 = 32'h00000001; #20;  // 8 >> 1 = 4

        // ----- SRCO (sel=17) -----
        sel = 5'b10001;
        src0 = 32'hDEADBEEF; src1 = 32'h12345678; #20;  // 输出 src0 = 0xDEADBEEF
        src0 = 32'hCAFECAFE; src1 = 32'h00000000; #20;  // 输出 src0 = 0xCAFECAFE

        // ----- SRC1 (sel=18) -----
        sel = 5'b10010;
        src0 = 32'hDEADBEEF; src1 = 32'h12345678; #20;  // 输出 src1 = 0x12345678
        src0 = 32'h00000000; src1 = 32'hCAFECAFE; #20;  // 输出 src1 = 0xCAFECAFE

        $display("========== Simulation Finished ==========");
        $finish;
    end

    // 辅助函数：将操作码转换为可读字符串（仅用于显示）
    function [31:0] get_op_name;
        input [4:0] op;
        begin
            case (op)
                5'b00000: get_op_name = "ADD ";
                5'b00010: get_op_name = "SUB ";
                5'b00100: get_op_name = "SLT ";
                5'b00101: get_op_name = "SLTU";
                5'b01001: get_op_name = "AND ";
                5'b01010: get_op_name = "OR  ";
                5'b01011: get_op_name = "XOR ";
                5'b01110: get_op_name = "SLL ";
                5'b01111: get_op_name = "SRL ";
                5'b10000: get_op_name = "SRA ";
                5'b10001: get_op_name = "SRCO";
                5'b10010: get_op_name = "SRC1";
                default:  get_op_name = "??? ";
            endcase
        end
    endfunction

endmodule