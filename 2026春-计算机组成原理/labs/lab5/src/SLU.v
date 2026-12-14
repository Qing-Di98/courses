`timescale 1ns / 1ps
module SLU(
    input      [31:0] addr,      // 访存地址
    input      [3:0]  dmem_access,// 访存类型
    input      [31:0] rd_in,     // 存储器原始读数据
    input      [31:0] wd_in,     // 待写入原始数据
    output reg [31:0] rd_out,    // 处理后读数据
    output reg [31:0] wd_out     // 处理后写数据
);

wire [1:0] byte_offset = addr[1:0];

always @(*) begin
    rd_out = 32'd0;
    wd_out = 32'd0;
    case(dmem_access)
        // 加载指令
        4'b0001: rd_out = rd_in;                          // lw
        4'b0010: begin // lh
            if(byte_offset == 2'b00) rd_out = {{16{rd_in[15]}}, rd_in[15:0]};
            else if(byte_offset == 2'b10) rd_out = {{16{rd_in[31]}}, rd_in[31:16]};
        end
        4'b0011: begin // lhu
            if(byte_offset == 2'b00) rd_out = {16'd0, rd_in[15:0]};
            else if(byte_offset == 2'b10) rd_out = {16'd0, rd_in[31:16]};
        end
        4'b0100: begin // lb
            case(byte_offset)
                2'b00: rd_out = {{24{rd_in[7]}}, rd_in[7:0]};
                2'b01: rd_out = {{24{rd_in[15]}}, rd_in[15:8]};
                2'b10: rd_out = {{24{rd_in[23]}}, rd_in[23:16]};
                2'b11: rd_out = {{24{rd_in[31]}}, rd_in[31:24]};
            endcase
        end
        4'b0101: begin // lbu
            case(byte_offset)
                2'b00: rd_out = {24'd0, rd_in[7:0]};
                2'b01: rd_out = {24'd0, rd_in[15:8]};
                2'b10: rd_out = {24'd0, rd_in[23:16]};
                2'b11: rd_out = {24'd0, rd_in[31:24]};
            endcase
        end
        // 存储指令
        4'b1001: wd_out = wd_in;                          // sw
        4'b1010: begin // sh
            case(byte_offset)
                2'b00: wd_out = {rd_in[31:16], wd_in[15:0]};
                2'b10: wd_out = {wd_in[15:0], rd_in[15:0]};
            default: wd_out = 32'd0;
            endcase
        end
        4'b1011: begin // sb
            case(byte_offset)
                2'b00: wd_out = {rd_in[31:8], wd_in[7:0]};
                2'b01: wd_out = {rd_in[31:16], wd_in[7:0], rd_in[7:0]};
                2'b10: wd_out = {rd_in[31:24], wd_in[7:0], rd_in[15:0]};
                2'b11: wd_out = {wd_in[7:0], rd_in[23:0]};
            endcase
        end
        default: begin rd_out = 32'd0; wd_out = 32'd0; end
    endcase
end
endmodule