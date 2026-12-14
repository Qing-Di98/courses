/*
N路组相联Cache模块
- 支持参数化N路组相联（WAY_NUM = 1, 2, 4, 8, 16）
- 支持多种替换策略：LRU（树形伪LRU）、FIFO、Random（伪随机）
- 采用写回（Write-back）+ 写分配（Write-allocate）策略
- Cache行数：INDEX_WIDTH位索引 -> 2^INDEX_WIDTH组
- 块大小：LINE_OFFSET_WIDTH位偏移 -> 2^LINE_OFFSET_WIDTH字/行

任务1：二路组相联Cache（WAY_NUM=2, REPLACE_MODE=0 LRU）
任务2：多样化替换策略（REPLACE_MODE: 0=LRU, 1=FIFO, 2=Random）
任务3：参数化N路组相联（WAY_NUM支持2,4,8,16）

32位地址划分：
  |  Tag (25bit)  |  Index (3bit)  |  Word Offset (2bit)  |  Byte Offset (2bit)  |

替换策略说明：
  LRU(0): 树形伪LRU，N-1个树节点，每个节点1bit指示LRU方向
  FIFO(1): 每组一个计数器指向下一个被替换的路
  Random(2): 16位LFSR生成伪随机数用于路选择
*/
module cache #(
    parameter INDEX_WIDTH       = 3,    // Cache索引位宽 2^3=8组
    parameter LINE_OFFSET_WIDTH = 2,    // 行偏移位宽，决定了一行的宽度 2^2=4字
    parameter SPACE_OFFSET      = 2,    // 一个地址空间占1个字节，因此一个字需要4个地址空间
    parameter WAY_NUM           = 1,    // Cache N路组相联(N=1的时候是直接映射)
    parameter REPLACE_MODE      = 0     // 替换策略: 0=LRU, 1=FIFO, 2=Random
)(
    input                     clk,
    input                     rstn,
    /* CPU接口 */
    input [31:0]              addr,   // CPU地址
    input                     r_req,  // CPU读请求
    input                     w_req,  // CPU写请求
    input [31:0]              w_data,  // CPU写数据
    output [31:0]             r_data,  // CPU读数据
    output reg                miss,   // 缓存未命中
    /* 内存接口 */
    output reg                     mem_r,  // 内存读请求
    output reg                     mem_w,  // 内存写请求
    output reg [31:0]              mem_addr,  // 内存地址
    output reg [127:0] mem_w_data,  // 内存写数据 一次写一行
    input      [127:0] mem_r_data,  // 内存读数据 一次读一行
    input                          mem_ready  // 内存就绪信号
);

    // =========================================================================
    // Cache参数定义
    // =========================================================================
    localparam LINE_WIDTH = 32 << LINE_OFFSET_WIDTH;
    localparam TAG_WIDTH  = 32 - INDEX_WIDTH - LINE_OFFSET_WIDTH - SPACE_OFFSET;
    localparam SET_NUM    = 1 << INDEX_WIDTH;

    // 路索引位宽
    localparam WAY_WIDTH  = (WAY_NUM <= 1) ? 1 : $clog2(WAY_NUM);
    // PLRU树节点数
    localparam PLRU_NODES = (WAY_NUM <= 1) ? 1 : (WAY_NUM - 1);

    // =========================================================================
    // Cache相关寄存器
    // =========================================================================
    reg [31:0]           addr_buf;    // 请求地址缓存
    reg [31:0]           w_data_buf;  // 写数据缓存
    reg                  op_buf;      // 读写操作缓存 0:读 1:写
    reg [LINE_WIDTH-1:0] ret_buf;     // 返回数据缓存

    // =========================================================================
    // 地址解码
    // =========================================================================
    wire [INDEX_WIDTH-1:0]        r_index;
    wire [INDEX_WIDTH-1:0]        w_index;
    wire [TAG_WIDTH-1:0]          tag;
    wire [LINE_OFFSET_WIDTH-1:0]  word_offset;

    assign r_index     = addr[INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET - 1 : LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign w_index     = addr_buf[INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET - 1 : LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign tag         = addr_buf[31 : INDEX_WIDTH+LINE_OFFSET_WIDTH+SPACE_OFFSET];
    assign word_offset = addr_buf[LINE_OFFSET_WIDTH+SPACE_OFFSET-1 : SPACE_OFFSET];

    // =========================================================================
    // 每路信号定义
    // =========================================================================
    wire [WAY_NUM-1:0]           way_valid;
    wire [WAY_NUM-1:0]           way_dirty;
    wire [WAY_NUM*TAG_WIDTH-1:0] way_tag_flat;
    wire [WAY_NUM*LINE_WIDTH-1:0] way_r_line_flat;
    wire [WAY_NUM-1:0]           hit_vec;

    wire hit;
    assign hit = |hit_vec;

    // =========================================================================
    // 路选择信号
    // =========================================================================
    reg  [WAY_WIDTH-1:0] access_way;   // 当前操作的目标路
    reg  [WAY_WIDTH-1:0] victim_way;   // 替换牺牲路

    // 每路写使能
    wire [WAY_NUM-1:0] tag_we_vec;
    wire [WAY_NUM-1:0] data_we_vec;
    wire [WAY_NUM-1:0] w_valid_vec;
    wire [WAY_NUM-1:0] w_dirty_vec;

    // 每路写数据线
    wire [LINE_WIDTH-1:0] w_line_per_way [0:WAY_NUM-1];

    // =========================================================================
    // Generate: 为每一路创建tag_bram和data_bram实例
    // =========================================================================
    genvar g;
    generate
        for (g = 0; g < WAY_NUM; g = g + 1) begin : gen_ways

            // Tag BRAM: valid(1bit) + dirty(1bit) + tag
            bram #(
                .ADDR_WIDTH(INDEX_WIDTH),
                .DATA_WIDTH(TAG_WIDTH + 2)
            ) tag_bram_inst (
                .clk  (clk),
                .raddr(r_index),
                .waddr(w_index),
                .din  ({w_valid_vec[g], w_dirty_vec[g], tag}),
                .we   (tag_we_vec[g]),
                .dout ({way_valid[g], way_dirty[g],
                        way_tag_flat[(g+1)*TAG_WIDTH-1 -: TAG_WIDTH]})
            );

            // Data BRAM: 一行数据
            bram #(
                .ADDR_WIDTH(INDEX_WIDTH),
                .DATA_WIDTH(LINE_WIDTH)
            ) data_bram_inst (
                .clk  (clk),
                .raddr(r_index),
                .waddr(w_index),
                .din  (w_line_per_way[g]),
                .we   (data_we_vec[g]),
                .dout (way_r_line_flat[(g+1)*LINE_WIDTH-1 -: LINE_WIDTH])
            );

            // 命中检测
            assign hit_vec[g] = way_valid[g] &&
                (way_tag_flat[(g+1)*TAG_WIDTH-1 -: TAG_WIDTH] == tag);
        end
    endgenerate

    // =========================================================================
    // 替换策略状态
    // =========================================================================

    // -- PLRU树: 每组WAY_NUM-1个bit节点 --
    reg [PLRU_NODES-1:0] plru_tree [0:SET_NUM-1];

    // -- FIFO指针: 每组一个计数器 --
    reg [WAY_WIDTH-1:0] fifo_next [0:SET_NUM-1];

    // -- LFSR: 16位伪随机 --
    reg [15:0] lfsr;

    // =========================================================================
    // PLRU: 查找LRU路 (组合逻辑function)
    // 树形伪LRU算法：从根节点出发，根据每层bit方向找到LRU叶节点
    // =========================================================================
    function [WAY_WIDTH-1:0] plru_get_lru;
        input [INDEX_WIDTH-1:0] set_idx;
        integer level;
        reg [31:0] node;
        begin
            if (WAY_NUM <= 1) begin
                plru_get_lru = 0;
            end else begin
                node = 1;
                for (level = 0; level < WAY_WIDTH; level = level + 1) begin
                    if (plru_tree[set_idx][node-1] == 1'b0)
                        node = node * 2;          // 走左子树
                    else
                        node = node * 2 + 1;      // 走右子树
                end
                plru_get_lru = node - WAY_NUM;
            end
        end
    endfunction

    // =========================================================================
    // PLRU: 更新树 (时序逻辑task)
    // 从被访问路的叶节点向上遍历到根节点，将路径上每个父节点指向远离该路的方向
    // =========================================================================
    task plru_update;
        input [INDEX_WIDTH-1:0] set_idx;
        input [WAY_WIDTH-1:0]   way_idx;
        integer level;
        reg [31:0] node;
        begin
            if (WAY_NUM > 1) begin
                node = WAY_NUM + way_idx;
                for (level = 0; level < WAY_WIDTH; level = level + 1) begin
                    // node[0]=1表示node是左孩子(奇数), 父节点应指向右(=1)
                    // node[0]=0表示node是右孩子(偶数), 父节点应指向左(=0)
                    plru_tree[set_idx][(node/2)-1] <= ~(node[0]);
                    node = node / 2;
                end
            end
        end
    endtask

    // =========================================================================
    // 替换策略: 选择牺牲路
    // =========================================================================
    wire [WAY_WIDTH-1:0] replace_way_comb;
    reg  [WAY_WIDTH-1:0] replace_tmp;
    integer              ri;

    always @(*) begin
        replace_tmp = {WAY_WIDTH{1'b0}};
        case (REPLACE_MODE)
            0: replace_tmp = plru_get_lru(w_index);         // LRU
            1: replace_tmp = fifo_next[w_index];            // FIFO
            2: replace_tmp = lfsr[WAY_WIDTH-1:0];           // Random
            default: replace_tmp = {WAY_WIDTH{1'b0}};
        endcase
    end
    assign replace_way_comb = replace_tmp;

    // =========================================================================
    // 命中路优先编码器
    // =========================================================================
    wire [WAY_WIDTH-1:0] hit_way_comb;
    reg  [WAY_WIDTH-1:0] hit_tmp;
    integer              hi;

    always @(*) begin
        hit_tmp = {WAY_WIDTH{1'b0}};
        for (hi = WAY_NUM-1; hi >= 0; hi = hi - 1) begin
            if (hit_vec[hi])
                hit_tmp = hi[WAY_WIDTH-1:0];
        end
    end
    assign hit_way_comb = hit_tmp;

    // =========================================================================
    // 写数据掩码与移位
    // =========================================================================
    wire [LINE_WIDTH-1:0] w_line_mask;
    wire [LINE_WIDTH-1:0] w_data_line;
    assign w_line_mask = {{(LINE_WIDTH-32){1'b0}}, {32{1'b1}}} << (word_offset * 32);
    assign w_data_line = {{(LINE_WIDTH-32){1'b0}}, w_data_buf} << (word_offset * 32);

    // =========================================================================
    // 每路写数据生成
    // =========================================================================
    generate
        for (g = 0; g < WAY_NUM; g = g + 1) begin : gen_w_line
            wire [LINE_WIDTH-1:0] r_line_way;
            assign r_line_way = way_r_line_flat[(g+1)*LINE_WIDTH-1 -: LINE_WIDTH];
            assign w_line_per_way[g] =
                (refill && op_buf)              ? (ret_buf & ~w_line_mask) | w_data_line :
                refill                           ? ret_buf :
                (hit && op_buf && hit_vec[g])    ? (r_line_way & ~w_line_mask) | w_data_line :
                                                   r_line_way;
        end
    endgenerate

    // =========================================================================
    // 读数据选择
    // =========================================================================
    reg  [31:0] cache_data;
    reg  [31:0] mem_data;
    reg         data_from_mem;

    // 计算read_way对应的数据线起始位（read_way是组合逻辑）
    wire [LINE_WIDTH-1:0] access_r_line;
    assign access_r_line = way_r_line_flat[read_way*LINE_WIDTH +: LINE_WIDTH];

    always @(*) begin
        case (word_offset)
            2'd0: cache_data = access_r_line[31:0];
            2'd1: cache_data = access_r_line[63:32];
            2'd2: cache_data = access_r_line[95:64];
            2'd3: cache_data = access_r_line[127:96];
            default: cache_data = 32'd0;
        endcase

        case (word_offset)
            2'd0: mem_data = ret_buf[31:0];
            2'd1: mem_data = ret_buf[63:32];
            2'd2: mem_data = ret_buf[95:64];
            2'd3: mem_data = ret_buf[127:96];
            default: mem_data = 32'd0;
        endcase
    end

    assign r_data = data_from_mem ? mem_data : (hit ? cache_data : 32'd0);

    // =========================================================================
    // 脏块地址计算（使用当前替换路的组合逻辑）
    // =========================================================================
    wire [TAG_WIDTH-1:0] replace_tag;
    wire [31:0]          current_dirty_addr;
    wire [LINE_WIDTH-1:0] replace_r_line;
    assign replace_tag        = way_tag_flat[replace_way_comb*TAG_WIDTH +: TAG_WIDTH];
    assign current_dirty_addr = {replace_tag, w_index, {(LINE_OFFSET_WIDTH+SPACE_OFFSET){1'b0}}};
    assign replace_r_line     = way_r_line_flat[replace_way_comb*LINE_WIDTH +: LINE_WIDTH];

    // 写回地址/数据寄存器（在READ/WRITE状态捕获，供W_DIRTY状态使用）
    reg [31:0]          dirty_mem_addr_buf;
    reg [LINE_WIDTH-1:0] dirty_mem_data_buf;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            dirty_mem_addr_buf <= 0;
            dirty_mem_data_buf <= 0;
        end else begin
            if (CS == READ || CS == WRITE) begin
                dirty_mem_addr_buf <= current_dirty_addr;
                dirty_mem_data_buf <= replace_r_line;
            end
        end
    end

    // =========================================================================
    // 状态机定义
    // =========================================================================
    localparam
        IDLE    = 3'd0,
        READ    = 3'd1,
        MISS    = 3'd2,
        WRITE   = 3'd3,
        W_DIRTY = 3'd4;

    reg [2:0] CS, NS;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) CS <= IDLE;
        else       CS <= NS;
    end

    // =========================================================================
    // 控制信号
    // =========================================================================
    reg addr_buf_we;
    reg ret_buf_we;
    reg data_we;
    reg tag_we;
    reg refill;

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
            if (CS == MISS && mem_ready) begin
                refill <= 1;
            end
            if (CS == IDLE) begin
                refill <= 0;
            end
        end
    end

    // victim_way: 缺失时锁存替换路
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            victim_way <= 0;
        end else begin
            if ((CS == READ || CS == WRITE) && miss) begin
                victim_way <= replace_way_comb;
            end
        end
    end

    // access_way: 命中时=命中路, refill时=victim_way
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            access_way <= 0;
        end else begin
            if ((CS == READ || CS == WRITE) && hit) begin
                access_way <= hit_way_comb;
            end else if (refill && CS == IDLE) begin
                access_way <= victim_way;
            end
        end
    end

    // write_way: 组合逻辑，用于立即选择写目标路
    // (access_way是寄存器，延迟一个周期；write_way在当前周期就绪)
    wire [WAY_WIDTH-1:0] write_way;
    assign write_way = (CS == IDLE && refill)          ? victim_way :
                       ((CS == READ || CS == WRITE) && hit) ? hit_way_comb :
                       access_way;

    // 读数据选择也使用write_way（refill/hit时），否则使用access_way
    wire [WAY_WIDTH-1:0] read_way;
    assign read_way = (CS == IDLE && refill) ? victim_way :
                      (hit && (CS == READ || CS == WRITE)) ? hit_way_comb :
                      access_way;

    // =========================================================================
    // PLRU/FIFO/LFSR 状态更新
    // =========================================================================
    integer rsu;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            for (rsu = 0; rsu < SET_NUM; rsu = rsu + 1) begin
                plru_tree[rsu] <= 0;
                fifo_next[rsu] <= 0;
            end
            lfsr <= 16'hACE1;
        end else begin
            // LFSR始终运行
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};

            // 命中时更新替换状态
            if ((CS == READ || CS == WRITE) && hit) begin
                case (REPLACE_MODE)
                    0: plru_update(w_index, hit_way_comb);    // LRU: 标记为最近使用
                    1: ;  // FIFO: 命中时不更新
                    2: ;  // Random: 不需要更新
                endcase
            end

            // refill时更新替换状态
            if (CS == IDLE && refill) begin
                case (REPLACE_MODE)
                    0: plru_update(w_index, victim_way);       // LRU: 标记为MRU
                    1: fifo_next[w_index] <= (victim_way >= WAY_NUM-1) ?
                           {WAY_WIDTH{1'b0}} : (victim_way + 1'b1);  // FIFO: 指针+1
                    2: ;  // Random: 不需要更新
                endcase
            end
        end
    end

    // =========================================================================
    // 状态机下一状态逻辑
    // 注意：使用replace_way_comb（组合逻辑）而非victim_way（寄存器）
    // 因为状态转换需要当前周期的替换路信息，而victim_way在下个时钟沿才更新
    // =========================================================================
    always @(*) begin
        case (CS)
            IDLE: begin
                if (r_req)            NS = READ;
                else if (w_req)       NS = WRITE;
                else                  NS = IDLE;
            end
            READ: begin
                if (miss && !way_dirty[replace_way_comb])     NS = MISS;
                else if (miss && way_dirty[replace_way_comb])  NS = W_DIRTY;
                else if (r_req)                                NS = READ;
                else if (w_req)                                NS = WRITE;
                else                                           NS = IDLE;
            end
            MISS: begin
                if (mem_ready) NS = IDLE;
                else           NS = MISS;
            end
            WRITE: begin
                if (miss && !way_dirty[replace_way_comb])     NS = MISS;
                else if (miss && way_dirty[replace_way_comb])  NS = W_DIRTY;
                else if (r_req)                                NS = READ;
                else if (w_req)                                NS = WRITE;
                else                                           NS = IDLE;
            end
            W_DIRTY: begin
                if (mem_ready) NS = MISS;
                else           NS = W_DIRTY;
            end
            default: NS = IDLE;
        endcase
    end

    // =========================================================================
    // 每路写使能（使用组合逻辑write_way，确保当前周期即可写入正确路）
    // =========================================================================
    generate
        for (g = 0; g < WAY_NUM; g = g + 1) begin : gen_we
            assign tag_we_vec[g]  = tag_we && (write_way == g[WAY_WIDTH-1:0]);
            assign data_we_vec[g] = data_we && (write_way == g[WAY_WIDTH-1:0]);
            assign w_valid_vec[g] = w_valid_val;
            assign w_dirty_vec[g] = w_dirty_val;
        end
    endgenerate

    // =========================================================================
    // 全局写控制值
    // =========================================================================
    reg w_valid_val;
    reg w_dirty_val;

    // =========================================================================
    // 状态机控制信号
    // =========================================================================
    always @(*) begin
        // 默认值
        addr_buf_we   = 1'b0;
        ret_buf_we    = 1'b0;
        data_we       = 1'b0;
        tag_we        = 1'b0;
        w_valid_val   = 1'b0;
        w_dirty_val   = 1'b0;
        data_from_mem = 1'b0;
        miss          = 1'b0;
        mem_r         = 1'b0;
        mem_w         = 1'b0;
        mem_addr      = 32'b0;
        mem_w_data    = 128'd0;

        case (CS)
            IDLE: begin
                addr_buf_we = 1'b1;
                miss = 1'b0;
                if (refill) begin
                    data_from_mem = 1'b1;
                    w_valid_val   = 1'b1;
                    w_dirty_val   = 1'b0;
                    data_we       = 1'b1;
                    tag_we        = 1'b1;
                    if (op_buf) begin
                        w_dirty_val = 1'b1;  // 写缺失refill设置脏位
                    end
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
                    if (way_dirty[replace_way_comb]) begin
                        mem_w      = 1'b1;
                        mem_addr   = current_dirty_addr;
                        mem_w_data = replace_r_line;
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
                    w_valid_val = 1'b1;
                    w_dirty_val = 1'b1;
                    data_we = 1'b1;
                    tag_we  = 1'b1;
                end else begin
                    miss = 1'b1;
                    addr_buf_we = 1'b0;
                    if (way_dirty[replace_way_comb]) begin
                        mem_w      = 1'b1;
                        mem_addr   = current_dirty_addr;
                        mem_w_data = replace_r_line;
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
