module Count4Ones(
    input [2:0] in,
    output reg [1:0] out
);
// Your codes should start from here.
always @(*) begin
    out = in[0] + in[1] + in[2];
end
// End of your codes.
endmodule