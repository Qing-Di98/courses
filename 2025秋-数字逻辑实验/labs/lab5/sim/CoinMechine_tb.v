`timescale 1ns / 1ps

module tb_CoinMachine;

reg clk;
reg rst;
reg A;
reg B;
wire Y;
wire Z;

CoinMachine dut (
    .clk(clk),
    .rst(rst),
    .A(A),
    .B(B),
    .Y(Y),
    .Z(Z)
);

// 时钟生成 
always #5 clk = ~clk;

initial begin
    clk = 0;
    rst = 1;
    A = 0;
    B = 0;
    

    #20;
    rst = 0;
    
    // 测试用例1: 投入5分 + 5分
    @(posedge clk);
    A = 1; B = 0; 
    @(posedge clk);
    A = 0; B = 0;  
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;
    repeat(2) @(posedge clk);
    
    // 测试用例2: 直接投入10分
    @(posedge clk);
    A = 0; B = 1; 
    @(posedge clk);
    A = 0; B = 0;
    repeat(2) @(posedge clk);
    
    // 测试用例3: 投入5分 + 10分
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;  
    @(posedge clk);
    A = 0; B = 1;  
    @(posedge clk);
    A = 0; B = 0;
    repeat(2) @(posedge clk);
    
    // 测试用例4: 复杂复位测试
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;
    @(posedge clk);
    rst = 1;       
    @(posedge clk);
    rst = 0;
    
    // 复位后继续测试
    @(posedge clk);
    A = 0; B = 1; 
    @(posedge clk);
    A = 0; B = 0;
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;
    
    // 再次复位
    @(posedge clk);
    rst = 1;
    @(posedge clk);
    rst = 0;
    
    // 复位后测试复杂序列
    @(posedge clk);
    A = 1; B = 0;  
    @(posedge clk);
    A = 0; B = 0;
    @(posedge clk);
    A = 0; B = 1;  
    @(posedge clk);
    A = 0; B = 0;
    @(posedge clk);
    A = 0; B = 1;  
    @(posedge clk);
    A = 0; B = 0;
    
    #100;
    $finish;
end

endmodule