`timescale 1ns / 1ps

module Clock # (
    parameter               WIDTH               = 32,
    parameter               MIN_VALUE           = 0,
    parameter               MAX_VALUE           = 999,
    parameter               SET_VALUE           = 500    
) (
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,

    input                   [ 0 : 0]            set,
    input                   [ 0 : 0]            carry_in,
    output      reg         [ 0 : 0]            carry_out,
    output      reg         [WIDTH-1: 0]        value
);

always @(posedge clk) begin
    if (rst)
        value <= 0;
    else if (set)
        value <= SET_VALUE;
    else if (carry_in) begin
        if (value <= MIN_VALUE)
            value <= MAX_VALUE;
        else
            value <= value - 1;
    end
end
always @(*)
    carry_out = (carry_in) && (value == MIN_VALUE);
endmodule

module Timer(
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,
    input                   [ 0 : 0]            set,
    input                   [ 0 : 0]            en,
    output                  [ 7 : 0]            minute,
    output                  [ 7 : 0]            second,
    output                  [11 : 0]            micro_second,
    output                  [ 0 : 0]            finish
);
localparam CNT_1MS = 100_000_000 / 1000;

reg [31:0] ms_counter;

always @(posedge clk) begin
    if (rst || set) begin
        ms_counter <= 32'd0;
    end else if (en && !finish) begin
        if (ms_counter >= CNT_1MS - 1) begin
            ms_counter <= 32'd0;
        end else begin
            ms_counter <= ms_counter + 1;
        end
    end
end
    
wire carry_in[2:0];
assign carry_in[0] = (ms_counter == CNT_1MS - 1) && en && !finish;

Clock # (
    .WIDTH                  (8)    ,
    .MIN_VALUE              (0)    ,
    .MAX_VALUE              (59)   ,
    .SET_VALUE              (1)      
) minute_clock (
    .clk                    (clk),
    .rst                    (rst),
    .set                    (set),
    .carry_in               (carry_in[2]),
    .carry_out              (),
    .value                  (minute)
);

Clock # (
    .WIDTH                  (8)   ,
    .MIN_VALUE              (0)   ,
    .MAX_VALUE              (59)  ,
    .SET_VALUE              (0)      
) second_clock (
    .clk                    (clk),
    .rst                    (rst),
    .set                    (set),
    .carry_in               (carry_in[1]),
    .carry_out              (carry_in[2]),
    .value                  (second)
);
Clock # (
    .WIDTH                  (12)   ,
    .MIN_VALUE              (0)    ,
    .MAX_VALUE              (999)  ,
    .SET_VALUE              (0)      
) micro_second_clock (
    .clk                    (clk),
    .rst                    (rst),
    .set                    (set),
    .carry_in               (carry_in[0]),
    .carry_out              (carry_in[1]),
    .value                  (micro_second)
);

reg finish_reg; 
always @(posedge clk) begin
    if (rst) begin
        finish_reg <= 1'b0;
    end else if (set) begin
        finish_reg <= 1'b0;
    end else if (en) begin
        if (minute == 8'd0 && second == 8'd0 && micro_second == 12'd0) begin
            finish_reg <= 1'b1;
        end
    end
end
assign finish = finish_reg;

endmodule