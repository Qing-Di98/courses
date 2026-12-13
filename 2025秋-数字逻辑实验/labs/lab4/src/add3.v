`timescale 1ns / 1ps
module adder3_10(
    input [11:0]      a,
    input [11:0]      b,
    output reg [11:0] sum,
    output reg        cout
);

//半加器
function [7:0] bcd_half_adder;
    input [3:0] a, b;
    reg [4:0] temp_sum;
    reg [3:0] bcd_sum;
    reg carry;
    begin
        temp_sum = a + b;        
        // BCD修正
        if (temp_sum > 5'd9) begin
            bcd_sum = temp_sum + 4'd6;  
            carry = 1'b1;               
        end else begin
            bcd_sum = temp_sum[3:0];    
            carry = 1'b0;               
        end     
        bcd_half_adder = {carry, 3'b0, bcd_sum};  
    end
endfunction

// 全加器
function [7:0] bcd_full_adder;
    input [3:0] a, b, cin;
    reg [7:0] half_sum1, half_sum2;
    reg final_carry;
    begin
        half_sum1 = bcd_half_adder(a, b);
        half_sum2 = bcd_half_adder(half_sum1[3:0], cin);
        final_carry = half_sum1[7] | half_sum2[7];
        bcd_full_adder = {final_carry, 3'b0, half_sum2[3:0]};
    end
endfunction


reg [7:0] sum0, sum1, sum2;

always @(*) begin
    sum0 = bcd_full_adder(a[3:0], b[3:0], 4'd0);
    sum[3:0] = sum0[3:0];

    sum1 = bcd_full_adder(a[7:4], b[7:4], {3'b0, sum0[7]});
    sum[7:4] = sum1[3:0];
       
    sum2 = bcd_full_adder(a[11:8], b[11:8], {3'b0, sum1[7]});
    sum[11:8] = sum2[3:0];
    
    cout = sum2[7];
end

endmodule