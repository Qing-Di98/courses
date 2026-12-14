#!/usr/bin/env python3
"""Generate testbench with stats and run a single test for MODE=1"""
import os, sys, re
from random import randint, seed, shuffle

SRC_DIR = "src"
MODE = 1
BranchP = 0.1
READ_NUM = 2000
WRITE_NUM = 1000
WORD_WIDTH = 32
INDEX_WIDTH = 3
LINE_OFFSET_WIDTH = 2
SPACE_OFFSET = 2
MEM_ADDR_WIDTH = 10

way_num = int(sys.argv[1]) if len(sys.argv) > 1 else 2
replace_mode = int(sys.argv[2]) if len(sys.argv) > 2 else 0

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# 1. Set cache params
with open(f'{SRC_DIR}/simple_cache.v', 'r', encoding='utf-8') as f:
    code = f.read()
code = re.sub(r'parameter WAY_NUM\s*=\s*\d+', f'parameter WAY_NUM           = {way_num}', code)
code = re.sub(r'parameter REPLACE_MODE\s*=\s*\d+', f'parameter REPLACE_MODE      = {replace_mode}', code)
with open(f'{SRC_DIR}/simple_cache.v', 'w', encoding='utf-8') as f:
    f.write(code)
print(f"simple_cache.v: WAY_NUM={way_num}, REPLACE_MODE={replace_mode}")

# 2. Generate mem_bram
seed(42)
mem = {}
for i in range(1 << MEM_ADDR_WIDTH):
    mem[i] = randint(0, 2**WORD_WIDTH - 1)

with open(f'{SRC_DIR}/mem_bram.v', 'w', encoding='utf-8') as f:
    f.write('`timescale 1ns/1ps\nmodule mem_bram #(\n    parameter ADDR_WIDTH = 10,\n    parameter DATA_WIDTH = 128\n)(\n    input clk, input [ADDR_WIDTH-1:0] raddr, input [ADDR_WIDTH-1:0] waddr,\n    input [DATA_WIDTH-1:0] din, input we, output [DATA_WIDTH-1:0] dout\n);\n')
    f.write('    reg [ADDR_WIDTH-1:0] addr_r;\n    reg [DATA_WIDTH-1:0] ram [0:(1 << ADDR_WIDTH)-1];\n    integer i;\n    initial begin\n')
    for i in range(0, 1 << MEM_ADDR_WIDTH, 1 << LINE_OFFSET_WIDTH):
        for j in range(1 << LINE_OFFSET_WIDTH):
            idx = ((i+j)>>SPACE_OFFSET)
            f.write(f'        ram[{idx}][{(j+1)*WORD_WIDTH-1}:{j*WORD_WIDTH}] = 32\'d{mem[i+j]};\n')
    f.write('    end\n    always @(posedge clk) begin addr_r <= raddr; if(we) ram[waddr] <= din; end\n    assign dout = ram[addr_r];\nendmodule\n')
print("Generated mem_bram.v")

# 3. Generate cache_tb.v
seed(12345)
test_data = []
for i in range(READ_NUM):
    test_data.append(0)
for i in range(WRITE_NUM):
    test_data.append(randint(0, 2**WORD_WIDTH - 1) | (1 << 32))

test_addr = [0]
return_flag = 0
ret_test_addr = 0
for i in range(1, READ_NUM + WRITE_NUM):
    if randint(0, 100) < BranchP * 100:
        if return_flag == 0:
            ret_test_addr = test_addr[i-1]
            return_flag = 1
            test_addr.append(randint(0, 2**MEM_ADDR_WIDTH - 1))
        else:
            test_addr.append(ret_test_addr + 1)
            return_flag = 0
    else:
        test_addr.append(test_addr[i-1] + 1)
    test_addr[i] = test_addr[i] % (2**MEM_ADDR_WIDTH)

shuffle(test_data)

with open(f'{SRC_DIR}/cache_tb.v', 'w', encoding='utf-8') as f:
    f.write('`timescale 1ns/1ps\nmodule cache_tb();\n')
    f.write(f'parameter READ_NUM={READ_NUM}, WRITE_NUM={WRITE_NUM};\n')
    f.write(f'parameter INDEX_WIDTH={INDEX_WIDTH}, LINE_OFFSET_WIDTH={LINE_OFFSET_WIDTH}, SPACE_OFFSET={SPACE_OFFSET}, MEM_ADDR_WIDTH={MEM_ADDR_WIDTH}, WAY_NUM={way_num};\n')
    f.write('''
reg clk=1, rstn=1, stat=0;
initial begin #1 rstn=0; #1 rstn=1; stat=1; end
always #1 clk=~clk;

wire [31:0] addr, r_data, w_data;
wire r_req, w_req, miss, mem_r, mem_w, mem_ready;
wire [31:0] mem_addr;
wire [127:0] mem_w_data, mem_r_data;

reg [MEM_ADDR_WIDTH-1:0] test_addr[0:READ_NUM+WRITE_NUM-1];
reg [32:0] test_data[0:READ_NUM+WRITE_NUM-1];
reg [31:0] test_cnt=0;
reg diff=0;

// Stats
reg [31:0] miss_cnt, total_cyc;
reg miss_prev, done;
initial begin miss_cnt=0; total_cyc=0; miss_prev=0; done=0; end

always @(posedge clk) begin
    if(stat && !done) begin
        total_cyc <= total_cyc+1;
        if(!miss_prev && miss) miss_cnt <= miss_cnt+1;
        miss_prev <= miss;
    end
end

wire op; wire[31:0] data;
assign op = test_data[test_cnt-1][32];
assign data = test_data[test_cnt-1][31:0];
assign addr = test_addr[test_cnt]<<SPACE_OFFSET;
assign r_req = test_data[test_cnt][32]==0?1:0;
assign w_req = test_data[test_cnt][32]==1?1:0;
assign w_data = test_data[test_cnt][31:0];

always @(posedge clk) begin
    if(!miss && test_cnt<READ_NUM+WRITE_NUM && stat) begin
        if(test_data[test_cnt-1][32]==0 && r_data!=test_data[test_cnt-1][31:0]) begin
            $display("ERR %d exp %h got %h", test_cnt, test_data[test_cnt-1][31:0], r_data);
            diff=1;
        end
        test_cnt <= test_cnt+1;
    end
end

always @(posedge clk) begin
    if(test_cnt>=READ_NUM+WRITE_NUM && !done) begin
        done<=1;
        $display("STATS|Hit=%d|Miss=%d|Rate=%.2f%%|Cyc=%d|Avg=%.2f|%s",
            READ_NUM+WRITE_NUM-miss_cnt, miss_cnt,
            100.0*(READ_NUM+WRITE_NUM-miss_cnt)/(READ_NUM+WRITE_NUM),
            total_cyc, total_cyc*1.0/(READ_NUM+WRITE_NUM),
            diff?"FAIL":"PASS");
        $finish;
    end
end

cache #(.INDEX_WIDTH(INDEX_WIDTH),.LINE_OFFSET_WIDTH(LINE_OFFSET_WIDTH),.SPACE_OFFSET(SPACE_OFFSET),.WAY_NUM(WAY_NUM))
cache_inst(.clk(clk),.rstn(rstn),.addr(addr),.r_req(r_req),.w_req(w_req),.w_data(w_data),.r_data(r_data),.miss(miss),.mem_r(mem_r),.mem_w(mem_w),.mem_addr(mem_addr),.mem_w_data(mem_w_data),.mem_r_data(mem_r_data),.mem_ready(mem_ready));

mem #(.INDEX_WIDTH(INDEX_WIDTH),.LINE_OFFSET_WIDTH(LINE_OFFSET_WIDTH),.SPACE_OFFSET(SPACE_OFFSET),.MEM_ADDR_WIDTH(MEM_ADDR_WIDTH-LINE_OFFSET_WIDTH),.WAY_NUM(WAY_NUM))
mem_inst(.clk(clk),.rstn(rstn),.mem_r(mem_r),.mem_w(mem_w),.mem_addr(mem_addr),.mem_w_data(mem_w_data),.mem_r_data(mem_r_data),.mem_ready(mem_ready));

initial begin
''')
    for i in range(READ_NUM + WRITE_NUM):
        f.write(f'    test_addr[{i}] = {test_addr[i]};\n')
        if test_data[i] >> 32 == 1:
            mem[test_addr[i]] = test_data[i] & 0xffffffff
            f.write(f'    test_data[{i}] = 33\'d{test_data[i]};\n')
        else:
            f.write(f'    test_data[{i}] = 33\'d{mem[test_addr[i]]};\n')
    f.write('end\nendmodule\n')
print(f"Generated cache_tb.v ({READ_NUM+WRITE_NUM} operations)")
