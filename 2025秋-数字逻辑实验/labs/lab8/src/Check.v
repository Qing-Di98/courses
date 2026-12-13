`timescale 1ns / 1ps

module Check(
    input                   [ 0 : 0]            clk,
    input                   [ 0 : 0]            rst,

    input                   [11 : 0]            input_number,
    input                   [11 : 0]            target_number,
    input                   [ 0 : 0]            start_check,

    output                  [ 5 : 0]            check_result
);

// 模块内部用寄存器暂存输入信号，从而避免外部信号突变带来的影响
reg [11:0] current_input_data, current_target_data;
always @(posedge clk) begin
    if (rst) begin
        current_input_data <= 0;
        current_target_data <= 0;
    end
    else if (start_check) begin 
        current_input_data <= input_number;
        current_target_data <= target_number;
    end
end
// 使用组合逻辑产生比较结果
wire [3:0] target_number_3, target_number_2, target_number_1;
wire [3:0] input_number_3, input_number_2, input_number_1;
assign input_number_1 = current_input_data[3:0];
assign input_number_2 = current_input_data[7:4];
assign input_number_3 = current_input_data[11:8];
assign target_number_1 = current_target_data[3:0];
assign target_number_2 = current_target_data[7:4];
assign target_number_3 = current_target_data[11:8];

// 比较各位数字
wire i1t1, i1t2, i1t3, i2t1, i2t2, i2t3, i3t1, i3t2, i3t3;
assign i1t1 = (input_number_1 == target_number_1);
assign i1t2 = (input_number_1 == target_number_2);
assign i1t3 = (input_number_1 == target_number_3);
assign i2t1 = (input_number_2 == target_number_1);
assign i2t2 = (input_number_2 == target_number_2);
assign i2t3 = (input_number_2 == target_number_3);
assign i3t1 = (input_number_3 == target_number_1);
assign i3t2 = (input_number_3 == target_number_2);
assign i3t3 = (input_number_3 == target_number_3);

// TODO：按照游戏规则，补充 check_result 信号的产生逻辑

// 正确且位置正确
wire [1:0] correct_pos;
assign correct_pos = i1t1 + i2t2 + i3t3;

// 数字正确但位置错误
reg [1:0] correct_num;
reg [2:0] target_used;
always @(*) begin
    correct_num = 2'd0;
    // 标记正确且位置正确的目标数字
    target_used = {i3t3, i2t2, i1t1};
 
    if (!i1t1) begin
        if (!target_used[1] && i1t2) begin
            correct_num = correct_num + 2'd1;
            target_used[1] = 1'b1;
        end
        else if (!target_used[2] && i1t3) begin
            correct_num = correct_num + 2'd1;
            target_used[2] = 1'b1;
        end
    end
  
    if (!i2t2) begin
        if (!target_used[0] && i2t1) begin
            correct_num = correct_num + 2'd1;
            target_used[0] = 1'b1;
        end
        else if (!target_used[2] && i2t3) begin
            correct_num = correct_num + 2'd1;
            target_used[2] = 1'b1;
        end
    end

    if (!i3t3) begin
        if (!target_used[0] && i3t1) begin
            correct_num = correct_num + 2'd1;
            target_used[0] = 1'b1;
        end
        else if (!target_used[1] && i3t2) begin
            correct_num = correct_num + 2'd1;
            target_used[1] = 1'b1;
        end
    end
end

reg [5:0] result_reg;
always @(*) begin
    result_reg = 6'b000000;
    
    case(correct_pos)
        2'd0: begin
            case(correct_num)
                2'd0: result_reg = 6'b000000;
                2'd1: result_reg = 6'b000001;
                2'd2: result_reg = 6'b000010;
                2'd3: result_reg = 6'b000100;
                default: result_reg = 6'b000000;
            endcase
        end
        2'd1: begin
            case(correct_num)
                2'd0: result_reg = 6'b001000;
                2'd1: result_reg = 6'b001001;
                2'd2: result_reg = 6'b001010;
                default: result_reg = 6'b001000;
            endcase
        end
        2'd2: begin
            case(correct_num)
                2'd0: result_reg = 6'b010000;
                2'd1: result_reg = 6'b010001;
                default: result_reg = 6'b010000;
            endcase
        end
        2'd3: begin
            result_reg = 6'b100000;
        end
        default: result_reg = 6'b000000;
    endcase
end

assign check_result = result_reg;

endmodule