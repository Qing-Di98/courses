`timescale 1ns / 1ps

module mul_comb_tb();

    reg  [7:0]  a, b;
    wire [15:0] res;
    integer     seed;
    integer     test_count;

    // 实例化乘法器
    mul_comb mul_inst (
        .a(a),
        .b(b),
        .res(res)
    );

    // 测试序列
    initial begin
        seed = 2024;
        test_count = 0;

        $display("\n=== 单周期树形乘法器测试 ===\n");

        // ===== 测试 1：边界值 =====
        $display("--- 边界值测试 ---");
        
        // 0 × 0
        a = 0; b = 0;
        #1;
        test_count = test_count + 1;
        if (res == 0) begin
            $display("[PASS] 测试 %d: 0 × 0 = %d", test_count, res);
        end else begin
            $display("[FAIL] 测试 %d: 0 × 0 = %d (期望: 0)", test_count, res);
        end

        // 255 × 1
        a = 255; b = 1;
        #1;
        test_count = test_count + 1;
        if (res == 255) begin
            $display("[PASS] 测试 %d: 255 × 1 = %d", test_count, res);
        end else begin
            $display("[FAIL] 测试 %d: 255 × 1 = %d (期望: 255)", test_count, res);
        end

        // 255 × 255
        a = 255; b = 255;
        #1;
        test_count = test_count + 1;
        if (res == 65025) begin
            $display("[PASS] 测试 %d: 255 × 255 = %d", test_count, res);
        end else begin
            $display("[FAIL] 测试 %d: 255 × 255 = %d (期望: 65025)", test_count, res);
        end

        // 128 × 128
        a = 128; b = 128;
        #1;
        test_count = test_count + 1;
        if (res == 16384) begin
            $display("[PASS] 测试 %d: 128 × 128 = %d", test_count, res);
        end else begin
            $display("[FAIL] 测试 %d: 128 × 128 = %d (期望: 16384)", test_count, res);
        end

        // ===== 测试 2：随机测试 =====
        $display("\n--- 随机测试 ---");

        repeat (6) begin
            a = {$random(seed)} % 256;
            b = {$random(seed + 1)} % 256;
            #1;
            test_count = test_count + 1;
            if (res == a * b) begin
                $display("[PASS] 测试 %d: %d × %d = %d", test_count, a, b, res);
            end else begin
                $display("[FAIL] 测试 %d: %d × %d = %d (期望: %d)", test_count, a, b, res, a * b);
            end
        end

        $display("\n=== 所有测试完成，共 %d 个测试用例 ===\n", test_count);
        $finish;
    end

endmodule
