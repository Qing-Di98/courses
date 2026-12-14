#!/usr/bin/env python3
"""
批量性能测试脚本: MODE=1 伪顺序读写
测试不同 WAY_NUM 和 REPLACE_MODE 组合的 Cache 命中率
"""
import os, sys, subprocess, re

# ====== 配置 ======
MODE = 1
BranchP = 0.1
READ_NUM = 2000
WRITE_NUM = 1000
WORD_WIDTH = 32
DATA_WIDTH = 128
INDEX_WIDTH = 3
LINE_OFFSET_WIDTH = 2
SPACE_OFFSET = 2
MEM_ADDR_WIDTH = 10

# 测试矩阵
WAY_NUMS = [1, 2, 4, 8]
REPLACE_MODES = {0: "LRU", 1: "FIFO", 2: "PseudoRandom"}

SRC_DIR = "./src"
IVERILOG = os.environ.get("IVERILOG", "iverilog")
VVP = os.environ.get("VVP", "vvp")

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def gen_mem_bram():
    """生成 mem_bram.v - 与原始 generate_tb.py 逻辑相同"""
    from random import randint, seed
    seed(42)  # 固定种子保证可复现
    mem = {}
    for i in range(1 << MEM_ADDR_WIDTH):
        mem[i] = randint(0, 2**WORD_WIDTH - 1)

    head = '''`timescale 1ns/1ps
module mem_bram #(
    parameter ADDR_WIDTH = 10,
    parameter DATA_WIDTH = 128
)(
    input                   clk,
    input [ADDR_WIDTH-1:0]  raddr,
    input [ADDR_WIDTH-1:0]  waddr,
    input [DATA_WIDTH-1:0]  din,
    input                   we,
    output [DATA_WIDTH-1:0] dout
);
    reg [ADDR_WIDTH-1:0] addr_r;
    reg [DATA_WIDTH-1:0] ram [0:(1 << ADDR_WIDTH)-1];
    integer i;
    initial begin
'''
    tail = '''
    end
    always @(posedge clk) begin
        addr_r <= raddr;
        if(we) ram[waddr] <= din;
    end
    assign dout = ram[addr_r];
endmodule
'''
    with open(f'{SRC_DIR}/mem_bram.v', 'w', encoding='utf-8') as f:
        f.write(head)
        for i in range(0, 1 << MEM_ADDR_WIDTH, 1 << LINE_OFFSET_WIDTH):
            for j in range(1 << LINE_OFFSET_WIDTH):
                f.write(f'        ram[{((i+j)>>SPACE_OFFSET)}][{(j+1)*WORD_WIDTH-1}:{j*WORD_WIDTH}] = 32\'d{mem[i+j]};\n')
        f.write(tail)
    return mem

def gen_cache_tb(mem, way_num, replace_mode):
    """生成带统计功能的 cache_tb.v (MODE=1 伪顺序读写)"""
    from random import randint, seed, shuffle
    seed(12345)  # 固定种子

    test_data = []
    for i in range(READ_NUM):
        test_data.append(0)
    for i in range(WRITE_NUM):
        test_data.append(randint(0, 2**WORD_WIDTH - 1) | (1 << 32))

    # MODE=1: 伪顺序读写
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

    head = '''/*
Auto-generated MODE=1 testbench with performance counters
*/
`timescale 1ns/1ps
module cache_tb();

'''
    body = f'''
    // 变化的信号 CPU发出
    reg clk=1;
    reg rstn=1;
    reg stat=0;
    initial begin
        #1 rstn = 0;
        #1 rstn = 1;
        stat = 1;
    end
    always #1 clk = ~clk;

    wire [31:0] addr;
    wire r_req;
    wire w_req;
    wire [31:0] w_data;
    wire [31:0] r_data;
    wire miss;
    wire mem_r;
    wire mem_w;
    wire [31:0] mem_addr;
    wire [127:0] mem_w_data;
    wire [127:0] mem_r_data;
    wire mem_ready;

    reg [{MEM_ADDR_WIDTH-1}:0] test_addr[0:{READ_NUM+WRITE_NUM-1}];
    reg [32:0] test_data[0:{READ_NUM+WRITE_NUM-1}];
    reg [31:0] test_cnt=0;
    reg diff=0;

    // ====== 性能统计 ======
    reg [31:0] miss_start_cnt;   // 缺失发生次数
    reg [31:0] read_hit_cnt;     // 读命中
    reg [31:0] read_miss_cnt;    // 读缺失
    reg [31:0] write_hit_cnt;    // 写命中
    reg [31:0] write_miss_cnt;   // 写缺失
    reg [31:0] total_cycles;
    reg        miss_prev;
    reg        miss_rising;
    reg        done;
    reg        req_active;       // 当前是否有活跃请求

    initial begin
        miss_start_cnt = 0;
        read_hit_cnt = 0;
        read_miss_cnt = 0;
        write_hit_cnt = 0;
        write_miss_cnt = 0;
        total_cycles = 0;
        miss_prev = 0;
        miss_rising = 0;
        done = 0;
        req_active = 0;
    end

    // 检测miss上升沿
    always @(posedge clk) begin
        if (stat && !done) begin
            total_cycles <= total_cycles + 1;
            miss_rising <= (!miss_prev && miss);
            miss_prev <= miss;
            if (!miss_prev && miss) begin
                miss_start_cnt <= miss_start_cnt + 1;
            end
            // 检测请求是否活跃: 看r_req或w_req
            req_active <= (test_cnt < {READ_NUM+WRITE_NUM}) && (r_req || w_req);
        end
    end

    // 区分读/写命中与缺失
    wire is_read;
    assign is_read = test_data[test_cnt][32] == 0;

    always @(posedge clk) begin
        if (stat && miss_rising && (test_cnt < {READ_NUM+WRITE_NUM})) begin
            if (is_read)
                read_miss_cnt <= read_miss_cnt + 1;
            else
                write_miss_cnt <= write_miss_cnt + 1;
        end
    end

    wire op;
    wire [31:0] data;
    assign op = test_data[test_cnt-1][32];
    assign data = test_data[test_cnt-1][31:0];

    assign addr = test_addr[test_cnt] << {SPACE_OFFSET};
    assign r_req = test_data[test_cnt][32] == 0 ? 1 : 0;
    assign w_req = test_data[test_cnt][32] == 1 ? 1 : 0;
    assign w_data = test_data[test_cnt][31:0];

    always @(posedge clk) begin
        if (!miss && (test_cnt < {READ_NUM+WRITE_NUM}) && stat) begin
            if (test_data[test_cnt-1][32] == 0) begin
                if (r_data != test_data[test_cnt-1][31:0]) begin
                    $display("Read error at %d, expect %h, get %h", test_cnt, test_data[test_cnt-1][31:0], r_data);
                    diff = 1;
                end
            end
            test_cnt <= test_cnt + 1;
        end
    end

    // 测试完成时打印统计
    always @(posedge clk) begin
        if (test_cnt >= {READ_NUM+WRITE_NUM} && !done) begin
            done <= 1;
            $display("========== PERF STATS ==========");
            $display("WAY_NUM: %d, REPLACE_MODE: {replace_mode}", way_num);
            $display("Total requests: %d (Read: %d, Write: %d)", {READ_NUM+WRITE_NUM}, {READ_NUM}, {WRITE_NUM});
            $display("Miss count: %d", miss_start_cnt);
            $display("Hit  count: %d", {READ_NUM+WRITE_NUM} - miss_start_cnt);
            $display("Hit rate: %.2f%%", 100.0 * ({READ_NUM+WRITE_NUM} - miss_start_cnt) / {READ_NUM+WRITE_NUM});
            $display("Total cycles: %d", total_cycles);
            $display("Avg cycles/request: %.2f", total_cycles * 1.0 / {READ_NUM+WRITE_NUM});
            $display("Read  miss: %d", read_miss_cnt);
            $display("Write miss: %d", write_miss_cnt);
            $display("=================================");
            if (diff)
                $display("RESULT: FAIL (data mismatch)");
            else
                $display("RESULT: PASS");
            $finish;
        end
    end

    cache #(
        .INDEX_WIDTH({INDEX_WIDTH}),
        .LINE_OFFSET_WIDTH({LINE_OFFSET_WIDTH}),
        .SPACE_OFFSET({SPACE_OFFSET}),
        .WAY_NUM({way_num})
    ) cache_inst (
        .clk(clk), .rstn(rstn),
        .addr(addr), .r_req(r_req), .w_req(w_req),
        .w_data(w_data), .r_data(r_data), .miss(miss),
        .mem_r(mem_r), .mem_w(mem_w), .mem_addr(mem_addr),
        .mem_w_data(mem_w_data), .mem_r_data(mem_r_data),
        .mem_ready(mem_ready)
    );

    mem #(
        .INDEX_WIDTH({INDEX_WIDTH}),
        .LINE_OFFSET_WIDTH({LINE_OFFSET_WIDTH}),
        .SPACE_OFFSET({SPACE_OFFSET}),
        .MEM_ADDR_WIDTH({MEM_ADDR_WIDTH - LINE_OFFSET_WIDTH}),
        .WAY_NUM({way_num})
    ) mem_inst (
        .clk(clk), .rstn(rstn),
        .mem_r(mem_r), .mem_w(mem_w), .mem_addr(mem_addr),
        .mem_w_data(mem_w_data), .mem_r_data(mem_r_data),
        .mem_ready(mem_ready)
    );

    initial begin
'''

    tail = '''
    end
endmodule
'''

    with open(f'{SRC_DIR}/cache_tb.v', 'w', encoding='utf-8') as f:
        f.write(head)
        f.write(f"    parameter READ_NUM = {READ_NUM};\n")
        f.write(f"    parameter WRITE_NUM = {WRITE_NUM};\n")
        f.write(f"    parameter INDEX_WIDTH = {INDEX_WIDTH};\n")
        f.write(f"    parameter LINE_OFFSET_WIDTH = {LINE_OFFSET_WIDTH};\n")
        f.write(f"    parameter SPACE_OFFSET = {SPACE_OFFSET};\n")
        f.write(f"    parameter MEM_ADDR_WIDTH = {MEM_ADDR_WIDTH};\n")
        f.write(f"    parameter WAY_NUM = {way_num};\n")
        f.write(body.format(
            MEM_ADDR_WIDTH=MEM_ADDR_WIDTH,
            READ_NUM=READ_NUM, WRITE_NUM=WRITE_NUM,
            INDEX_WIDTH=INDEX_WIDTH, LINE_OFFSET_WIDTH=LINE_OFFSET_WIDTH,
            SPACE_OFFSET=SPACE_OFFSET, MEM_ADDR_WIDTH_LINE=MEM_ADDR_WIDTH-LINE_OFFSET_WIDTH,
            way_num=way_num, replace_mode=replace_mode
        ))
        for i in range(READ_NUM + WRITE_NUM):
            f.write(f'        test_addr[{i}] = {test_addr[i]};\n')
            if test_data[i] >> 32 == 1:
                mem[test_addr[i]] = test_data[i] & 0xffffffff
                f.write(f'        test_data[{i}] = 33\'d{test_data[i]};\n')
            else:
                f.write(f'        test_data[{i}] = 33\'d{mem[test_addr[i]]};\n')
        f.write(tail)

def run_test(way_num, replace_mode):
    """运行单个测试，返回 (hit_count, miss_count, total, cycles, pass)"""
    label = f"WAY={way_num} MODE={REPLACE_MODES[replace_mode]}"
    print(f"\n{'='*60}")
    print(f"  Testing: {label}")
    print(f"{'='*60}")

    # 1. 设置 REPLACE_MODE 参数 (通过修改 simple_cache.v 的 default parameter)
    #    读取并修改 simple_cache.v 中的 WAY_NUM 和 REPLACE_MODE 默认值
    with open(f'{SRC_DIR}/simple_cache.v', 'r', encoding='utf-8') as f:
        code = f.read()

    # 修改 WAY_NUM 和 REPLACE_MODE 默认值
    import re as _re
    code = _re.sub(r'parameter WAY_NUM\s*=\s*\d+', f'parameter WAY_NUM           = {way_num}', code)
    code = _re.sub(r'parameter REPLACE_MODE\s*=\s*\d+', f'parameter REPLACE_MODE      = {replace_mode}', code)

    with open(f'{SRC_DIR}/simple_cache.v', 'w', encoding='utf-8') as f:
        f.write(code)

    # 2. 生成 mem_bram 和 cache_tb
    mem = gen_mem_bram()
    gen_cache_tb(mem, way_num, replace_mode)

    # 3. 编译
    compile_cmd = [
        IVERILOG, '-o', f'{SRC_DIR}/sim.out',
        f'{SRC_DIR}/bram.v', f'{SRC_DIR}/mem_bram.v',
        f'{SRC_DIR}/mem.v', f'{SRC_DIR}/simple_cache.v',
        f'{SRC_DIR}/cache_tb.v'
    ]
    result = subprocess.run(compile_cmd, capture_output=True, text=True, cwd='.')
    if result.returncode != 0:
        print(f"  COMPILE ERROR:\n{result.stderr[-500:]}")
        return None

    # 4. 运行仿真
    sim_result = subprocess.run(
        [VVP, f'{SRC_DIR}/sim.out'],
        capture_output=True, text=True, cwd='.', timeout=120
    )

    # 5. 解析输出
    output = sim_result.stdout
    hit_rate = None
    hit_count = None
    miss_count = None
    total = None
    avg_cycles = None
    passed = 'RESULT: PASS' in output

    for line in output.split('\n'):
        if 'Hit  count:' in line:
            hit_count = int(line.split(':')[1].strip())
        if 'Miss count:' in line:
            miss_count = int(line.split(':')[1].strip())
        if 'Hit rate:' in line:
            hit_rate = float(line.split(':')[1].strip().replace('%', ''))
        if 'Total requests:' in line:
            total = int(line.split(':')[1].split('(')[0].strip())
        if 'Avg cycles/request:' in line:
            avg_cycles = float(line.split(':')[1].strip())

    print(f"  Result: {'PASS' if passed else 'FAIL'}")
    if hit_rate is not None:
        print(f"  Hit Rate: {hit_rate:.2f}%  (Hit:{hit_count} Miss:{miss_count} Total:{total})")
        print(f"  Avg cycles/req: {avg_cycles:.2f}")
    else:
        print(f"  Output (last 30 lines):")
        for l in output.split('\n')[-30:]:
            print(f"    {l}")

    return {
        'way_num': way_num,
        'replace_mode': REPLACE_MODES[replace_mode],
        'hit_count': hit_count,
        'miss_count': miss_count,
        'total': total,
        'hit_rate': hit_rate,
        'avg_cycles': avg_cycles,
        'passed': passed
    }

def main():
    print("=" * 60)
    print("  Cache Performance Test Suite")
    print(f"  MODE=1 (Pseudo-sequential), READ={READ_NUM}, WRITE={WRITE_NUM}")
    print(f"  BranchP={BranchP}, INDEX_WIDTH={INDEX_WIDTH}")
    print("=" * 60)

    results = []
    for way_num in WAY_NUMS:
        for replace_mode in [0, 1, 2]:  # LRU, FIFO, PseudoRandom
            # 对于1路直接映射，替换策略无意义
            if way_num == 1 and replace_mode != 0:
                continue
            r = run_test(way_num, replace_mode)
            if r:
                results.append(r)

    # 打印汇总
    print("\n\n" + "=" * 80)
    print("  RESULTS SUMMARY - MODE=1 Pseudo-Sequential Access")
    print("=" * 80)
    print(f"{'Way':<6} {'Strategy':<15} {'Hit Rate':<12} {'Miss':<8} {'Total':<8} {'AvgCyc':<10} {'Status':<8}")
    print("-" * 80)
    for r in results:
        if r['hit_rate'] is not None:
            print(f"{r['way_num']:<6} {r['replace_mode']:<15} {r['hit_rate']:.2f}%{'':<6} {r['miss_count']:<8} {r['total']:<8} {r['avg_cycles']:.2f}{'':<5} {'PASS' if r['passed'] else 'FAIL'}")
        else:
            print(f"{r['way_num']:<6} {r['replace_mode']:<15} {'N/A':<12} {'N/A':<8} {'N/A':<8} {'N/A':<10} {'FAIL'}")
    print("-" * 80)

    # 保存为CSV
    with open('perf_results.csv', 'w') as f:
        f.write("Way,Strategy,HitRate,MissCount,TotalRequests,AvgCycles,Passed\n")
        for r in results:
            f.write(f"{r['way_num']},{r['replace_mode']},{r['hit_rate']},{r['miss_count']},{r['total']},{r['avg_cycles']},{r['passed']}\n")
    print("\nResults saved to perf_results.csv")

if __name__ == '__main__':
    main()
