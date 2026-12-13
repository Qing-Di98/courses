`timescale 1ns / 1ps

module TIMER (
    input    clk, rst,
    output    reg [3:0] out,
    output    reg [2:0] select
);

reg [26:0] counter;     
reg [3:0] hour;          
reg [5:0] minute;        
reg [5:0] second;        
reg [15:0] scan_counter; 
wire one_second;        

reg [3:0] digit [4:0]; 

assign one_second = (counter == 27'd99_999_999);

always @(posedge clk) begin
    if (rst) begin
        hour <= 4'd9;
        minute <= 6'd58;
        second <= 6'd30;
        counter <= 27'd0;
    end else begin
        if (counter == 27'd99_999_999) begin
            counter <= 27'd0;
            second <= second + 1;
            
            if (second == 6'd59) begin
                second <= 6'd0;
                minute <= minute + 1;
                if (minute == 6'd59) begin
                    minute <= 6'd0;
                    if (hour == 4'd11) begin  
                        hour <= 4'd0;
                    end else begin
                        hour <= hour + 1;
                    end
                end
            end
        end else begin
            counter <= counter + 1;
        end
    end
end

always @(*) begin
    digit[4] = hour;                    
    digit[3] = (minute / 6'd10);        
    digit[2] = (minute % 6'd10);        
    digit[1] = (second / 6'd10);        
    digit[0] = (second % 6'd10);        
end

always @(posedge clk) begin
    scan_counter <= scan_counter + 1;
    case (scan_counter[15:13])
        3'b000: begin
            select <= 3'b000;
            out <= digit[0];
        end
        3'b001: begin
            select <= 3'b001;
            out <= digit[1];
        end
        3'b010: begin
            select <= 3'b010;
            out <= digit[2];
        end
        3'b011: begin
            select <= 3'b011;
            out <= digit[3];
        end
        3'b100: begin
            select <= 3'b100;
            out <= digit[4];
        end
        default: begin
            select <= 3'b000;
            out <= digit[0];
        end
    endcase
end
endmodule