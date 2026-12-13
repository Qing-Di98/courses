`timescale 1ns / 1ps
module MULp #(
    parameter WIDTH = 4
)(
    input                   [0:0]            clk,
    input                   [0:0]            rst,
    input                   [0:0]            start,
    input                   [WIDTH-1:0]      a,          
    input                   [WIDTH-1:0]      b,          
    output      reg         [2*WIDTH-1:0]    res,        
    output      reg         [0:0]            finish     
);

reg [WIDTH-1:0]     multiplicand;       // 被乘数
reg [2*WIDTH:0]     product;            // 乘积+乘数
reg [31:0]          cnt;               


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
        cnt          <= 0;
        res          <= 0;
        finish       <= 0;
    end else begin
        case (current_state)
            IDLE:  begin
                multiplicand <= 0;
                product      <= 0;
                cnt          <= 0;
                finish       <= 0;
            end
            INIT:  begin
                multiplicand <= a;                      
                product[WIDTH-1:0] <= b;               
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
                res <= product[2*WIDTH-1:0];
                finish <= 1; 
            end
        endcase
    end
end
endmodule

module Top (
    input                   [5:0]    sw,
    input                   [0:0]    start,        // 按钮
    input                   [0:0]    clk,        
    input                   [0:0]    rst,        // 复位
    output                  [3:0]    seg,        // 段选
    output                  [2:0]    dig         // 位选
);

wire [3:0]  a;         
wire [3:0]  b;         
wire [7:0]  res;       
wire        finish;     

assign a[3:0] = {{1'b0},{sw[5:3]}};
assign b[3:0] = {{1'b0},{sw[2:0]}}; 

MULp #(
    .WIDTH(4)
) mul_inst (
    .clk(clk),
    .rst(rst),
    .start(start),
    .a(a),
    .b(b),
    .res(res),
    .finish(finish)
);


Segment segment (
    .clk(clk),
    .rst(rst),
    .data(res),          // 乘积结果
    .seg(seg),           // 数码管段选
    .dig(dig)            // 数码管位选
);
endmodule

module Segment(
    input        clk,
    input        rst,
    input  [7:0] data,
    output reg [3:0] seg,
    output reg [2:0] dig
);

    reg [31:0] counter;
    always @(posedge clk) begin
        if (rst)
            counter <= 0;
        else begin
            if (counter == 32'd249999)
                counter <= 0;
            else
                counter <= counter + 1;
        end
    end

    reg [2:0] seg_id;
    always @(posedge clk) begin
        if (rst)
            seg_id <= 0;
        else begin
            if (counter == 0)  
                seg_id <= seg_id + 1;
                if(seg_id >=2) seg_id <=0;
        end
    end
    always @(*) begin
        dig = seg_id;  
        case(seg_id)
            3'd0: seg = data[3:0];    
            3'd1: seg = data[7:4];
            3'd2: seg = 0;
            3'd3: seg = 0;
            3'd4: seg = 0;
            3'd5: seg = 0;
            3'd6: seg = 0;
            3'd7: seg = 0;  
        endcase
    end
endmodule