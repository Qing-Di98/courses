`timescale 1ns / 1ps
module adder3_10_tb;
    reg [11:0] a;
    reg [11:0] b;
    wire [11:0] sum;
    wire cout;
    
    adder3_10 uut (
        .a(a),
        .b(b),
        .sum(sum),
        .cout(cout)
    );
    
    // 测试用例
    initial begin
        a = 12'h089;  // 1000_1001
        b = 12'h007;  // 0000_0111
        #10;
        $display("Test 1: 89 + 7 = %d, cout = %b", 
                 $unsigned(sum[11:8])*100 + $unsigned(sum[7:4])*10 + $unsigned(sum[3:0]),
                 cout);
        a = 12'h123;  // 0001_0010_0011
        b = 12'h456;  // 0100_0101_0110
        #10;
        $display("Test 2: 123 + 456 = %d, cout = %b", 
                 $unsigned(sum[11:8])*100 + $unsigned(sum[7:4])*10 + $unsigned(sum[3:0]),
                 cout);
        a = 12'h999;  //  1001_1001_1001
        b = 12'h999;  //  1001_1001_1001
        #10;
        $display("Test 3: 999 + 999 = %d, cout = %b", 
                 $unsigned(sum[11:8])*100 + $unsigned(sum[7:4])*10 + $unsigned(sum[3:0]),
                 cout);
        
        $display("Simulation completed");
        $finish;
    end
    
endmodule