module MAX2 (
    input [7:0]  num1, num2,
    output [7:0] max
);
// Your codes should start from here.
assign max = (num1 > num2) ? num1 : num2;
// End of your codes.
endmodule

module MAX3 (
    input [7:0] num1, num2, num3,
    output [7:0] max
);
// Your codes should start from here.
wire [7:0] max_temp;

MAX2 u1_MAX2 (
    .num1(num1),
    .num2(num2),
    .max(max_temp)
);

MAX2 u2_MAX2 (
    .num1(max_temp),
    .num2(num3),
    .max(max)
);
// End of your codes.
endmodule
