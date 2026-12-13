`timescale 1ns / 1ps
`timescale 1ns / 1ps

module ALU_tb();

reg [31:0] src0, src1;
reg [11:0] sel;
wire [31:0] res;

// 实例化被测ALU
ALU uut(
    .src0(src0),
    .src1(src1),
    .sel(sel),
    .res(res)
);

initial begin
    // 初始化信号
    src0 = 32'h0;
    src1 = 32'h0;
    sel = 12'h0;
    #10;

    // 测试ADD
    src0 = 32'h00000001;
    src1 = 32'h00000002;
    sel = 12'h001;
    #10;
    $display("ADD: src0=1, src1=2 → res=0x%h (期望0x00000003)", res);

    // 测试SUB
    src0 = 32'h00000005;
    src1 = 32'h00000003;
    sel = 12'h002;
    #10;
    $display("SUB: src0=5, src1=3 → res=0x%h (期望0x00000002)", res);

    // 测试SLT（有符号：-1 < 1）
    src0 = 32'hffffffff;
    src1 = 32'h00000001;
    sel = 12'h004;
    #10;
    $display("SLT: src0=-1, src1=1 → res=0x%h (期望0x00000001)", res);

    // 测试SLTU
    sel = 12'h008;
    #10;
    $display("SLTU: src0=0xffffffff, src1=1 → res=0x%h (期望0x00000000)", res);

    // 测试AND
    src0 = 32'h0000ffff;
    src1 = 32'hffff0000;
    sel = 12'h010;
    #10;
    $display("AND: src0=0x0000ffff, src1=0xffff0000 → res=0x%h (期望0x00000000)", res);

    // 测试OR
    sel = 12'h020;
    #10;
    $display("OR: res=0x%h (期望0xffffffff)", res);

    // 测试NOR
    sel = 12'h040;
    #10;
    $display("NOR: res=0x%h (期望0x00000000)", res);

    // 测试XOR
    sel = 12'h080;
    #10;
    $display("XOR: res=0x%h (期望0xffffffff)", res);

    // 测试SLL（左移1位）
    src0 = 32'h00000001;
    src1 = 32'h00000001;
    sel = 12'h100;
    #10;
    $display("SLL: src0=1, src1=1 → res=0x%h (期望0x00000002)", res);

    // 测试SRL（逻辑右移1位）
    src0 = 32'h80000000;
    src1 = 32'h00000001;
    sel = 12'h200;
    #10;
    $display("SRL: src0=0x80000000, src1=1 → res=0x%h (期望0x40000000)", res);

    // 测试SRA（算术右移1位）
    sel = 12'h400;
    #10;
    $display("SRA: src0=0x80000000, src1=1 → res=0x%h (期望0xc0000000)", res);

    // 测试SRC1
    sel = 12'h800;
    #10;
    $display("SRC1: res=0x%h (期望0x00000001)", res);

    // 测试ROR（循环右移4位）
    src0 = 32'h0000000f;
    src1 = 32'h00000004;
    sel = 12'h011;
    #10;
    $display("ROR: src0=0x0000000f, src1=4 → res=0x%h (期望0xf0000000)", res);

    #10 $finish; // 结束仿真
end

endmodule