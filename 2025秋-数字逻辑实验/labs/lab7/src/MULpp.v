`timescale 1ns / 1ps
module MULpp #(
    parameter WIDTH = 32
)(
    input                   [0:0]            clk,
    input                   [0:0]            rst,
    input                   [0:0]            start,
    input                   [0:0]            mul_signed,  
    input                   [WIDTH-1:0]      a,
    input                   [WIDTH-1:0]      b,
    output      reg         [2*WIDTH-1:0]    res,
    output      reg         [0:0]            finish
);

reg [WIDTH-1:0]     multiplicand;       // 被乘数
reg [2*WIDTH:0]     product;            // 乘积+乘数寄
reg                 sign;               // 符号位
reg [31:0]          cnt;                // 循环计数器


localparam IDLE  = 2'b00;
localparam INIT  = 2'b01;
localparam CALC  = 2'b10;
localparam DONE  = 2'b11;
reg [1:0] current_state, next_state;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        current_state <= IDLE;
    end else begin
        current_state <= next_state;
    end
end

always @(*) begin
    next_state = current_state;
    case (current_state)
        IDLE:  begin
            if (start) next_state = INIT; 
        end
        INIT:  begin
            next_state = CALC;  
        end
        CALC:  begin
            if (cnt == WIDTH-1 ) next_state = DONE;  
        end
        DONE:  begin
            next_state = IDLE;  
        end
    endcase
end

always @(posedge clk or posedge rst) begin
    if (rst) begin
        multiplicand <= 0;
        product      <= 0;
        sign         <= 0;
        cnt          <= 0;
        res          <= 0;
        finish       <= 0;
    end else begin
        case (current_state)
            IDLE:  begin
                multiplicand <= 0;
                product      <= 0;
                sign         <= 0;
                cnt          <= 0;
                finish       <= 0;
            end
            INIT:  begin
                if (mul_signed) begin
                    multiplicand <= (a[WIDTH-1]) ? (~a + 1) : a;  
                    product[WIDTH-1:0] <= (b[WIDTH-1]) ? (~b + 1) : b;  
                    sign <= a[WIDTH-1] ^ b[WIDTH-1];  // 异或
                end else begin
                    multiplicand <= a;
                    product[WIDTH-1:0] <= b;
                    sign <= 0;
                end
                product[2*WIDTH:WIDTH] <= 0;  
                cnt <= 0;
            end
            CALC:  begin
                if (product[0] == 1) begin
                    product[2*WIDTH:WIDTH] = product[2*WIDTH:WIDTH] + multiplicand;
                end
                product <= product >> 1;
                cnt <= cnt + 1;  
            end
            DONE:  begin
                if (mul_signed && sign) begin
                    res <= ~product[2*WIDTH-1:0] + 1;
                end else begin
                    res <= product[2*WIDTH-1:0];
                end
                finish <= 1;  
            end
        endcase
    end
end

endmodule