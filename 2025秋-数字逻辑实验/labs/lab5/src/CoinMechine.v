`timescale 1ns / 1ps

module CoinMachine (
    input clk,
    input rst,
    input A,
    input B,
    output reg Y,
    output reg Z
);

localparam S0 = 0;  
localparam S1 = 1; 

reg state;       
reg next_state;  
reg comb_Y;     
reg comb_Z;      

always @(posedge clk or posedge rst) begin
    if (rst) begin
        state <= S0;
    end else begin
        state <= next_state;
    end
end

always @(*) begin
    next_state = state;  
    comb_Y = 0;        
    comb_Z = 0;
    
    case (state)
        S0: begin
            if (A && !B) begin  
                next_state = S1;
            end else if (!A && B) begin 
                comb_Y = 1;
                next_state = S0;
            end
        end
        
        S1: begin
            if (A && !B) begin 
                comb_Y = 1;
                next_state = S0;
            end else if (!A && B) begin 
                comb_Y = 1;
                comb_Z = 1;
                next_state = S0;
            end
        end
    endcase
end

always @(posedge clk or posedge rst) begin
    if (rst) begin
        Y <= 0;
        Z <= 0;
    end else begin
        Y <= comb_Y;
        Z <= comb_Z;
    end
end

endmodule