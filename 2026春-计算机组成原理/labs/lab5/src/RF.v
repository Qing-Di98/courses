module REG_FILE (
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