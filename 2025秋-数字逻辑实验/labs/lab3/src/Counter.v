`timescale 1ns / 1ps
module Counter #(
    parameter MAX_VALUE = 26'd50000000 
)(
    input clk,         
    input rst,        
    output out         
);

reg [25:0] counter;  

always @(posedge clk) begin
    if (rst)
        counter <= 26'd0;
    else begin
        if (counter >= MAX_VALUE)
            counter <= 26'd0;  
        else
            counter <= counter + 26'd1;  
    end
end
assign out = (counter == MAX_VALUE);  
endmodule

module LED_Flasher (
    input clk,          
    input rst,          
    output [7:0] led    
);

wire toggle;          
reg led_state;      

Counter #(
    .MAX_VALUE(26'd50000000)
) u_counter (
    .clk(clk),
    .rst(rst),
    .out(toggle)
);

always @(posedge clk or posedge rst) begin
    if (rst)
        led_state <= 1'b0;  
    else if (toggle)
        led_state <= ~led_state;  
end

assign led = {8{led_state}};

endmodule