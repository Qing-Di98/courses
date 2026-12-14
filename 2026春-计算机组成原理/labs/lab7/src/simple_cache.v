/*
N路组相连Cache (基于直接映射Cache改造)
- 支持 1, 2, 4, 8, 16 路组相连
- 支持 LRU, FIFO, 伪随机 三种替换策略
- 采用写回写分配策略
- Tag和Data均使用BRAM并行访问实现

参数说明:
  INDEX_WIDTH       - Cache索引位宽，决定组数 2^INDEX_WIDTH
  LINE_OFFSET_WIDTH - 行偏移位宽，决定一行有多少字 2^LINE_OFFSET_WIDTH
  SPACE_OFFSET      - 字节偏移，固定为2 (字对齐)
  WAY_NUM           - N路组相连的N (1/2/4/8/16), 默认1=直接映射
  REPLACE_MODE      - 替换策略: 0=LRU, 1=FIFO, 2=伪随机 (默认0)
*/
module cache #(
    parameter INDEX_WIDTH       = 3,    // Cache索引位宽 2^3=8行
    parameter LINE_OFFSET_WIDTH = 2,    // 行偏移位宽，决定了一行的宽度 2^2=4字
    parameter SPACE_OFFSET      = 2,    // 一个地址空间占1个字节，因此一个字需要4个地址空间，由于假设为整字读取，处理地址的时候可以默认后两位为0
    parameter WAY_NUM           = 1,    // Cache N路组相联(N=1的时候是直接映射)
    parameter REPLACE_MODE      = 0     // 0: LRU  1: FIFO  2: 伪随机
)(
    input                     clk,
    input                     rstn,
    /* CPU接口 */
    input [31:0]              addr,      // CPU地址
    input                     r_req,     // CPU读请求
    input                     w_req,     // CPU写请求
    input [31:0]              w_data,    // CPU写数据
    output [31:0]             r_data,    // CPU读数据
    output reg                miss,      // 缓存未命中
    /* 内存接口 */
    output reg                     mem_r,      // 内存读请求
    output reg                     mem_w,      // 内存写请求
    output reg [31:0]              mem_addr,   // 内存地址
    output reg [127:0]             mem_w_data, // 内存写数据 一次写一行
    input      [127:0]             mem_r_data, // 内存读数据 一次读一行
    input                          mem_ready   // 内存就绪信号
);

    // Cache参数
    localparam
        LINE_WIDTH  = 32 << LINE_OFFSET_WIDTH,
        TAG_WIDTH   = 32 - INDEX_WIDTH - LINE_OFFSET_WIDTH - SPACE_OFFSET,
        SET_NUM     = 1 << INDEX_WIDTH;

    // 路选择位宽
    localparam WAY_SEL_WIDTH = (WAY_NUM <= 1)  ? 1 :
                               (WAY_NUM <= 2)  ? 1 :
                               (WAY_NUM <= 4)  ? 2 :
                               (WAY_NUM <= 8)  ? 3 : 4;

    // Cache相关寄存器
    reg [31:0]           addr_buf;      // 请求地址缓存-用于保留CPU请求地址
    reg [31:0]           w_data_buf;    // 写数据缓存
    reg                  op_buf;        // 读写操作缓存 0:读 1:写
    reg [LINE_WIDTH-1:0] ret_buf;       // 返回数据缓存-用于保留内存返回数据

    // Cache导线
    wire [INDEX_WIDTH-1:0]       r_index;      // 索引读地址
    wire [INDEX_WIDTH-1:0]       w_index;      // 索引写地址
    wire [TAG_WIDTH-1:0]         tag;          // CPU请求地址中分离的TAG
    wire [LINE_OFFSET_WIDTH-1:0] word_offset;  // 字偏移


    // 每路Tag/Data BRAM输出 (使用unpacked arrays)
    wire [TAG_WIDTH-1:0]  r_tag   [0:WAY_NUM-1];
    wire                  valid   [0:WAY_NUM-1];
    wire                  dirty   [0:WAY_NUM-1];
    wire [LINE_WIDTH-1:0] r_line  [0:WAY_NUM-1];

    // 每路命中信号
    reg [WAY_NUM-1:0] way_hit;
    wire              hit;
    // 命中的路编号
    reg [WAY_SEL_WIDTH-1:0] hit_way_idx;
    // 需要替换的路编号 (victim way)
    reg [WAY_SEL_WIDTH-1:0] victim_way;
    // 每路Tag/Data BRAM写控制
    reg [WAY_NUM-1:0]   tag_we;
    reg [WAY_NUM-1:0]   w_valid_reg;
    reg [WAY_NUM-1:0]   w_dirty_reg;
    reg [WAY_NUM-1:0]   data_we;

    // 从victim/hit way选择的输出
    reg [TAG_WIDTH-1:0]  victim_tag_sel;
    reg [LINE_WIDTH-1:0] victim_line_sel;
    reg [LINE_WIDTH-1:0] hit_line_sel;
    wire [31:0]          dirty_mem_addr;

    // Cache控制信号
    reg addr_buf_we;
    reg ret_buf_we;
    reg data_from_mem;
    reg refill;

    // 替换策略状态

    // LRU matrix: lru_mat[set][i*WAY_NUM + j] = 1 表示 way i 比 way j 更近被访问
    // 对N路需要WAY_NUM*WAY_NUM比特, 对角线始终为0
    reg [WAY_NUM*WAY_NUM-1:0] lru_mat [0:SET_NUM-1];
    // FIFO: 每组的队首指针
    reg [WAY_SEL_WIDTH-1:0] fifo_next [0:SET_NUM-1];
    // 伪随机: 使用计数器
    reg [WAY_SEL_WIDTH-1:0] rand_cnt;

    // 辅助整数
    integer idx_i, idx_j, idx_k;

    // any_invalid: 是否存在无效路 (valid=0)
    reg any_invalid;
    always @(*) begin
        any_invalid = 1'b0;
        for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
            if (!valid[idx_i])
                any_invalid = 1'b1;
        end
    end

    // 状态机信号
    localparam
        IDLE      = 3'd0,
        READ      = 3'd1,
        MISS      = 3'd2,
        WRITE     = 3'd3,
        W_DIRTY   = 3'd4;
    reg [2:0] CS;
    reg [2:0] NS;

    // 状态机
    always @(posedge clk or negedge rstn) begin
        if (!rstn)
            CS <= IDLE;
        else
            CS <= NS;
    end

    // 中间寄存器
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            addr_buf   <= 0;
            ret_buf    <= 0;
            w_data_buf <= 0;
            op_buf     <= 0;
            refill     <= 0;
        end else begin
            if (addr_buf_we) begin
                addr_buf   <= addr;
                w_data_buf <= w_data;
                op_buf     <= w_req;
            end
            if (ret_buf_we) begin
                ret_buf <= mem_r_data;
            end
            if (CS == MISS && mem_ready)
                refill <= 1;
            if (CS == IDLE)
                refill <= 0;
        end
    end

    // 地址解码
    assign r_index     = addr[INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET - 1 : LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign w_index     = addr_buf[INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET - 1 : LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign tag         = addr_buf[31 : INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign word_offset = addr_buf[LINE_OFFSET_WIDTH+SPACE_OFFSET - 1 : SPACE_OFFSET];

    // 从selected way提取tag和line 
    always @(*) begin
        victim_tag_sel  = r_tag[0];
        victim_line_sel = r_line[0];
        hit_line_sel    = r_line[0];
        for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
            if (victim_way == idx_i[WAY_SEL_WIDTH-1:0]) begin
                victim_tag_sel  = r_tag[idx_i];
                victim_line_sel = r_line[idx_i];
            end
            if (hit_way_idx == idx_i[WAY_SEL_WIDTH-1:0]) begin
                hit_line_sel = r_line[idx_i];
            end
        end
    end

    // 脏块地址计算
    assign dirty_mem_addr = {victim_tag_sel, w_index} << (LINE_OFFSET_WIDTH + SPACE_OFFSET);

    // 写回地址、数据寄存器
    reg [31:0]  dirty_mem_addr_buf;
    reg [127:0] dirty_mem_data_buf;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            dirty_mem_addr_buf <= 0;
            dirty_mem_data_buf <= 0;
        end else begin
            if (CS == READ || CS == WRITE) begin
                dirty_mem_addr_buf <= dirty_mem_addr;
                dirty_mem_data_buf <= victim_line_sel;
            end
        end
    end

    // Tag BRAMs - 每路一个
    genvar way_gen;
    generate
        for (way_gen = 0; way_gen < WAY_NUM; way_gen = way_gen + 1) begin : tag_bram_gen
            wire [TAG_WIDTH+1:0] tag_dout_w;
            bram #(
                .ADDR_WIDTH(INDEX_WIDTH),
                .DATA_WIDTH(TAG_WIDTH + 2)  // valid + dirty + tag
            ) tag_bram_inst (
                .clk(clk),
                .raddr(r_index),
                .waddr(w_index),
                .din({w_valid_reg[way_gen], w_dirty_reg[way_gen], tag}),
                .we(tag_we[way_gen]),
                .dout(tag_dout_w)
            );
            // 拆分中间wire到各个信号
            assign valid[way_gen]  = tag_dout_w[TAG_WIDTH+1];
            assign dirty[way_gen]  = tag_dout_w[TAG_WIDTH];
            assign r_tag[way_gen]  = tag_dout_w[TAG_WIDTH-1:0];
        end
    endgenerate

    // Data BRAMs - 每路一个
    generate
        for (way_gen = 0; way_gen < WAY_NUM; way_gen = way_gen + 1) begin : data_bram_gen
            bram #(
                .ADDR_WIDTH(INDEX_WIDTH),
                .DATA_WIDTH(LINE_WIDTH)
            ) data_bram_inst (
                .clk(clk),
                .raddr(r_index),
                .waddr(w_index),
                .din(w_line_gen[way_gen]),
                .we(data_we[way_gen]),
                .dout(r_line[way_gen])
            );
        end
    endgenerate

    // 命中检测
    always @(*) begin
        for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
            way_hit[idx_i] = valid[idx_i] && (r_tag[idx_i] == tag);
        end
    end
    // 路有效，tag和请求地址的tag匹配
    assign hit = |way_hit;

    // 找到命中的路编号 (取最后一个命中的)
    always @(*) begin
        hit_way_idx = 0;
        for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
            if (way_hit[idx_i])
                hit_way_idx = idx_i[WAY_SEL_WIDTH-1:0];
        end
    end

    // Victim选择逻辑
    // 优先选择无效路(valid=0), 否则根据替换策略
    always @(*) begin
        victim_way = 0;
        // 优先找无效路
        if (any_invalid) begin
            for (idx_i = WAY_NUM - 1; idx_i >= 0; idx_i = idx_i - 1) begin
                if (!valid[idx_i])
                    victim_way = idx_i[WAY_SEL_WIDTH-1:0];
            end
        end
        else if (REPLACE_MODE == 0) begin
            // LRU matrix: 找行全为0的路 (该路不比任何其他路更近被访问 = LRU)
            victim_way = 0;
            for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
                // 检查第idx_i行是否全0 (即way idx_i不比任何其他way更新)
                idx_k = 1;  // 先假设行全0
                for (idx_j = 0; idx_j < WAY_NUM; idx_j = idx_j + 1) begin
                    if (idx_i != idx_j && lru_mat[w_index][idx_i*WAY_NUM + idx_j])
                        idx_k = 0;  // 存在非零非对角线元素 → 不是LRU
                end
                if (idx_k)
                    victim_way = idx_i[WAY_SEL_WIDTH-1:0];
            end
        end
        else if (REPLACE_MODE == 1) begin
            // FIFO: 选队首指针指向的路
            victim_way = fifo_next[w_index];
        end
        else begin
            // 伪随机: 使用当前计数器值
            victim_way = rand_cnt;
            // 确保在合法范围内
            if (rand_cnt >= WAY_NUM[WAY_SEL_WIDTH-1:0])
                victim_way = 0;
        end
    end

    // 保存refill时的目标way
    reg [WAY_SEL_WIDTH-1:0] refill_way;
    always @(posedge clk or negedge rstn) begin
        if (!rstn)
            refill_way <= 0;
        else if (CS == READ || CS == WRITE)
            refill_way <= victim_way;
    end

    // 替换策略状态更新 (LRU / FIFO / Random)
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            // 初始化LRU matrix: way_i > way_j if i > j, 即更小编号的way更近被访问
            // lru_mat[set][i*WAY_NUM + j] = 1 when i > j (i更近被访问), 所以way0最旧
            for (idx_i = 0; idx_i < SET_NUM; idx_i = idx_i + 1) begin
                // LRU matrix初始化: 编号越大的way越"新"
                // matrix[a*N+b]=1 表示 way_a 比 way_b 更近被访问
                // 初始: way_{N-1} > way_{N-2} > ... > way_0 (way_0是LRU)
                for (idx_j = 0; idx_j < WAY_NUM; idx_j = idx_j + 1) begin
                    for (idx_k = 0; idx_k < WAY_NUM; idx_k = idx_k + 1) begin
                        lru_mat[idx_i][idx_k*WAY_NUM + idx_j] <= (idx_k > idx_j) ? 1'b1 : 1'b0;
                    end
                end
            end
            // 初始化FIFO指针
            for (idx_i = 0; idx_i < SET_NUM; idx_i = idx_i + 1) begin
                fifo_next[idx_i] <= 0;
            end
            // 初始化随机计数器
            rand_cnt <= 0;
        end
        else begin
            // 随机计数器每个周期更新
            if (WAY_NUM > 1) begin
                if (rand_cnt >= WAY_NUM[WAY_SEL_WIDTH-1:0] - 1)
                    rand_cnt <= 0;
                else
                    rand_cnt <= rand_cnt + 1;
            end

            if (REPLACE_MODE == 0) begin
                //  LRU matrix更新 
                if ((CS == READ || CS == WRITE) && hit) begin
                    // 访问hit_way_idx: 将其行全置1, 列全置0
                    for (idx_j = 0; idx_j < WAY_NUM; idx_j = idx_j + 1) begin
                        if (idx_j[WAY_SEL_WIDTH-1:0] != hit_way_idx) begin
                            lru_mat[w_index][hit_way_idx*WAY_NUM + idx_j] <= 1'b1;
                            lru_mat[w_index][idx_j*WAY_NUM + hit_way_idx] <= 1'b0;
                        end
                    end
                end
                else if (CS == IDLE && refill) begin
                    // refill: 新块(refill_way)变成最新
                    for (idx_j = 0; idx_j < WAY_NUM; idx_j = idx_j + 1) begin
                        if (idx_j[WAY_SEL_WIDTH-1:0] != refill_way) begin
                            lru_mat[w_index][refill_way*WAY_NUM + idx_j] <= 1'b1;
                            lru_mat[w_index][idx_j*WAY_NUM + refill_way] <= 1'b0;
                        end
                    end
                end
            end
            else if (REPLACE_MODE == 1) begin
                // ====== FIFO更新 ======
                // 仅在refill时移动指针
                if (CS == IDLE && refill) begin
                    if (fifo_next[w_index] >= WAY_NUM[WAY_SEL_WIDTH-1:0] - 1)
                        fifo_next[w_index] <= 0;
                    else
                        fifo_next[w_index] <= fifo_next[w_index] + 1;
                end
            end
            // 伪随机: 计数器已自动更新, 无需额外处理
        end
    end

    // 写入数据生成
    wire [LINE_WIDTH-1:0] w_line_mask;
    wire [LINE_WIDTH-1:0] w_data_shifted;

    // 创建写入掩码: word_offset位置为全1, 其余位置为全0
    // 在LINE_WIDTH宽度上下文中求值, 确保移位正确
    assign w_line_mask   = (32'hFFFFFFFF) << (word_offset * 32);
    assign w_data_shifted = w_data_buf << (word_offset * 32);

    // 每路写数据 
    wire [LINE_WIDTH-1:0] w_line_gen [0:WAY_NUM-1];
    generate
        for (way_gen = 0; way_gen < WAY_NUM; way_gen = way_gen + 1) begin : w_line_assign
            assign w_line_gen[way_gen] =
                (CS == IDLE && op_buf) ?
                    (ret_buf & ~w_line_mask) | w_data_shifted :   // 写缺失换入+合并写入
                (CS == IDLE) ?
                    ret_buf :                                      // 读缺失换入
                    (r_line[way_gen] & ~w_line_mask) | w_data_shifted; // 写命中
        end
    endgenerate

    // 选择输出数据，命中时从 Cache BRAM 取，缺失换入时从 ret_buf（内存返回数据）取
    reg [31:0] cache_word;
    reg [31:0] mem_word;

    always @(*) begin
        // 从选中的hit line中根据word_offset选择字
        case (word_offset)
            0: cache_word = hit_line_sel[31:0];
            1: cache_word = hit_line_sel[63:32];
            2: cache_word = hit_line_sel[95:64];
            3: cache_word = hit_line_sel[127:96];
            default: cache_word = 0;
        endcase

        // 从返回缓冲区中选择字
        case (word_offset)
            0: mem_word = ret_buf[31:0];
            1: mem_word = ret_buf[63:32];
            2: mem_word = ret_buf[95:64];
            3: mem_word = ret_buf[127:96];
            default: mem_word = 0;
        endcase
    end

    assign r_data = data_from_mem ? mem_word :
                    (hit ? cache_word : 0);

    // 状态机更新逻辑
    always @(*) begin
        case (CS)
            IDLE: begin
                if (r_req)
                    NS = READ;
                else if (w_req)
                    NS = WRITE;
                else
                    NS = IDLE;
            end
            READ: begin
                if (miss && !dirty[victim_way])
                    NS = MISS;
                else if (miss && dirty[victim_way])
                    NS = W_DIRTY;
                else if (r_req)
                    NS = READ;
                else if (w_req)
                    NS = WRITE;
                else
                    NS = IDLE;
            end
            MISS: begin
                if (mem_ready)
                    NS = IDLE;
                else
                    NS = MISS;
            end
            WRITE: begin
                if (miss && !dirty[victim_way])
                    NS = MISS;
                else if (miss && dirty[victim_way])
                    NS = W_DIRTY;
                else if (r_req)
                    NS = READ;
                else if (w_req)
                    NS = WRITE;
                else
                    NS = IDLE;
            end
            W_DIRTY: begin
                if (mem_ready)
                    NS = MISS;
                else
                    NS = W_DIRTY;
            end
            default: NS = IDLE;
        endcase
    end

    // 状态机控制信号
    always @(*) begin
        addr_buf_we   = 1'b0;
        ret_buf_we    = 1'b0;
        data_from_mem = 1'b0;
        miss          = 1'b0;
        mem_r         = 1'b0;
        mem_w         = 1'b0;
        mem_addr      = 32'b0;
        mem_w_data    = 128'b0;

        // Tag/Data写控制初始化
        for (idx_i = 0; idx_i < WAY_NUM; idx_i = idx_i + 1) begin
            tag_we[idx_i]      = 1'b0;
            w_valid_reg[idx_i] = 1'b0;
            w_dirty_reg[idx_i] = 1'b0;
            data_we[idx_i]     = 1'b0;
        end

        case (CS)
            IDLE: begin
                addr_buf_we = 1'b1;
                miss = 1'b0;
                ret_buf_we = 1'b0;
                if (refill) begin
                    data_from_mem = 1'b1;
                    // 填入refill_way
                    tag_we[refill_way]      = 1'b1;
                    w_valid_reg[refill_way] = 1'b1;
                    w_dirty_reg[refill_way] = op_buf;  // 写操作dirty=1
                    data_we[refill_way]     = 1'b1;  // 同时写入BRAM
                end
            end
            READ: begin
                data_from_mem = 1'b0;
                if (hit) begin
                    miss = 1'b0;
                    addr_buf_we = 1'b1;
                end else begin
                    miss = 1'b1;
                    addr_buf_we = 1'b0;
                    if (dirty[victim_way]) begin
                        mem_w = 1'b1;
                        mem_addr = dirty_mem_addr;
                        mem_w_data = victim_line_sel;
                    end
                end
            end
            MISS: begin
                miss = 1'b1;
                mem_r = 1'b1;
                mem_addr = addr_buf;
                if (mem_ready) begin
                    mem_r = 1'b0;
                    ret_buf_we = 1'b1;
                end
            end
            WRITE: begin
                data_from_mem = 1'b0;
                if (hit) begin
                    miss = 1'b0;
                    addr_buf_we = 1'b1;
                    tag_we[hit_way_idx]      = 1'b1;
                    w_valid_reg[hit_way_idx] = 1'b1;
                    w_dirty_reg[hit_way_idx] = 1'b1;
                    data_we[hit_way_idx]     = 1'b1;
                end else begin
                    miss = 1'b1;
                    addr_buf_we = 1'b0;
                    if (dirty[victim_way]) begin
                        mem_w = 1'b1;
                        mem_addr = dirty_mem_addr;
                        mem_w_data = victim_line_sel;
                    end
                end
            end
            W_DIRTY: begin
                miss = 1'b1;
                mem_w = 1'b1;
                mem_addr   = dirty_mem_addr_buf;
                mem_w_data = dirty_mem_data_buf;
                if (mem_ready) begin
                    mem_w = 1'b0;
                end
            end
            default: ;
        endcase
    end

endmodule
