module REGFILE (
    input                   [ 0 : 0]        clk,

    // 常规读端口（组合逻辑读出）
    input                   [ 4 : 0]        rf_ra0,
    input                   [ 4 : 0]        rf_ra1,
    output                  [31 : 0]        rf_rd0,
    output                  [31 : 0]        rf_rd1,

    // 写端口（时钟上升沿写入）
    input                   [ 4 : 0]        rf_wa,
    input                   [ 0 : 0]        rf_we,
    input                   [31 : 0]        rf_wd,

    // Debug 接口
    input                   [ 4 : 0]        debug_reg_ra,
    output                  [31 : 0]        debug_reg_rd
);

    reg [31 : 0] reg_file [0 : 31];

    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            reg_file[i] = 32'b0;
    end

    // 写操作：时钟上升沿，写使能有效且地址非 0 时写入
    always @(posedge clk) begin
        if (rf_we && (rf_wa != 5'b0)) begin
            reg_file[rf_wa] <= rf_wd;
        end
    end

    // 常规读端口：组合逻辑读出，0 号寄存器恒为 0
    assign rf_rd0 = (rf_ra0 == 5'b0) ? 32'b0 : reg_file[rf_ra0];
    assign rf_rd1 = (rf_ra1 == 5'b0) ? 32'b0 : reg_file[rf_ra1];

    // Debug 读端口：组合逻辑读出，0 号寄存器恒为 0
    assign debug_reg_rd = (debug_reg_ra == 5'b0) ? 32'b0 : reg_file[debug_reg_ra];

endmodule