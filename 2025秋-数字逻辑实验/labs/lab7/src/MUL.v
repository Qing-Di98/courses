`timescale 1ns / 1ps

module MUL #(
    parameter WIDTH = 32
) (
    input                   [0:0]            clk,
    input                   [0:0]            rst,
    input                   [0:0]            start,
    input                   [WIDTH-1:0]       a,
    input                   [WIDTH-1:0]       b,
    output      reg         [2*WIDTH-1:0]     res,
    output      reg         [0:0]            finish
);
reg [2*WIDTH-1:0]     multiplicand;       // 被乘数
reg [WIDTH-1:0]       multiplier;         // 乘数
reg [2*WIDTH-1:0]     product;            // 乘积
reg [4:0]             cnt;               

localparam IDLE = 2'b00;
localparam INIT = 2'b01;
localparam CALC = 2'b10;
localparam DONE = 2'b11;
reg [1:0] current_state, next_state;

always @(posedge clk or posedge rst) begin
    if (rst)
        current_state <= IDLE;
    else
        current_state <= next_state;
end

always @(*) begin
    next_state = current_state;
    case (current_state)
        IDLE:  if (start) next_state = INIT;  
        INIT:  next_state = CALC;             
        CALC:  if (cnt == WIDTH-1) next_state = DONE;  
        DONE:  next_state = IDLE;             
    endcase
end


always @(posedge clk or posedge rst) begin
    if (rst) begin
        multiplicand <= 0;
        multiplier <= 0;
        product <= 0;
        cnt <= 0;
        res <= 0;
    end else begin
        case (current_state)
            IDLE: begin  
                cnt <= 0;
                product <= 0;
            end
            INIT: begin  
                multiplicand <= {{WIDTH{1'b0}}, a};  
                multiplier <= b;
                product <= 0;
                cnt <= 0;
            end
            CALC: begin  
                if (multiplier[0]) product <= product + multiplicand;  
                multiplicand <= multiplicand << 1;  
                multiplier <= multiplier >> 1;      
                cnt <= cnt + 1;                     
            end
            DONE: begin  
                res <= product;
            end
        endcase
    end
end


always @(*) begin
    finish = (current_state == DONE);
end

endmodule