# <center>HW5 基础部分：NexOS 作为云端 AIOS 的系统分析</center>

<div style="text-align: justify;">

## 一、场景与核心问题

&emsp;&emsp;本文选择云端 AIOS 作为主分析场景，假设 NexOS 面向大模型推理服务优化的云侧节点运行：512 GB 内存、100 TB 以上存储、8 张 NVIDIA H200 显卡（每张 141 GB HBM3e，总显存约 1128 GB）。

&emsp;&emsp;以 Llama 3.3 70B 为例，按每个参数 2 Bytes 估算，模型权重约 140 GB。对于总显存逾 1 TB 的节点，模型权重可作为常驻共享资源——多个请求共用同一份已加载权重，无需为每个请求重新加载。

&emsp;&emsp;云端场景的真正压力不在模型本身能否装入系统，而在于多用户并发导致的 KV cache 动态增长。Llama 3.3 70B 具有 80 层 Transformer、8 组 KV 注意力头和 128 维头维度，每 token 的 KV cache 约 320 KiB（80 × 2 × 8 × 128 × 2 Bytes）。单个 32K 上下文请求约需 10 GiB，128K 上下文约需 40 GiB；当系统同时服务数十个用户且经历多轮对话时，KV cache 总量可突破数百 GiB，成为制约并发能力的首要瓶颈。此外，每个请求还伴随状态记录、推理日志和输出缓冲区等运行时数据。

&emsp;&emsp;因此，云端 AIOS 的核心问题是：在模型权重常驻共享的前提下，如何高效、公平、安全地管理并发请求的队列调度、KV cache 分配、运行时状态追踪和持久化存储？

## 二、NexOS 的优先优化目标

&emsp;&emsp;NexOS 最应优先优化的是多用户并发下的资源隔离与吞吐效率。四个具体目标之间存在层次关系：吞吐量是根本目的，资源隔离和缓存复用为吞吐量提供手段，故障恢复为系统稳定性提供底线保障。

&emsp;&emsp;第一个优化目标是吞吐量。云服务的单位经济性取决于单位硬件同时服务的用户数：在资源总量给定约束下，单位时间完成的请求越多，单请求平均成本越低。提高吞吐量要求系统同时具备两类能力——在请求到达时做出合理的准入和调度决策，在请求执行中尽可能复用已有计算结果以减少重复消耗。

&emsp;&emsp;第二个优化目标是资源隔离。多租户环境中，不同请求在生成长度和资源需求上可能相差数个数量级。若无约束，就会出现"吵闹邻居"问题：一个超长请求大量占用 KV cache，导致其他请求被无限推迟。系统需在租户或请求粒度上实施配额管理，包括并发数上限、单请求 KV cache 上限和速率限制。

&emsp;&emsp;第三个优化目标是缓存复用。跨请求的语义重叠普遍存在：多个用户可能共享相同系统提示词、同一份长文档上下文，或发起仅在末尾 token 上有差异的采样分支。复用这些共享前缀的 KV cache 可避免重复计算和存储，将节省的显存用于服务更多请求。实现这一目标需两个前提：细粒度 KV cache 块化管理使前缀可拆分共享，引用计数机制追踪共享状态以判断回收时机。

&emsp;&emsp;第四个优化目标是故障恢复。worker 可能因推理库错误或资源耗尽异常退出，模型文件可能被误修改，个别请求可能陷入超长执行。系统需具备限制故障影响范围的能力——单 worker 崩溃不应丢失所有已入队请求，单请求超时不应阻塞同队列其他请求，且在条件允许时应将受影响请求恢复至可重试状态。

## 三、现有实验机制如何支撑该目标

&emsp;&emsp;前四次实验为 NexOS 贡献了关键机制原型，本节分析它们如何共同构成支撑上述目标的技术基础。

### 3.1 AI Service：请求生命周期管理的基础框架

&emsp;&emsp;Lab2 的异步 AI service 是 NexOS 最核心的 AIOS 基础设施，包含八个请求槽位（AI_NREQ = 8）和一个循环队列，通过自旋锁 aisvc.lock 保护共享状态。该架构提供了五个方面的基础能力。

&emsp;&emsp;第一，请求入队与状态机构成可追溯性基础。ai_service_enqueue_tokens() 将请求包装为内核管理对象，经历 AIREQ_NEW → AIREQ_READY → AIREQ_RUNNING → AIREQ_DONE / AIREQ_FAILED 的完整转换。这一状态机可直接扩展为"已入队 → 已调度 → 正在执行 → 已完成 / 已失败 / 已超时 / 已拒绝"的生命周期模型，为每个请求提供端到端的可审计轨迹。

&emsp;&emsp;第二，Worker-Consumer 模式为多 worker 调度提供了架构雏形。ai_service_worker_register() 注册唯一 worker（同调用者幂等），ai_service_worker_get() 在队列空时通过 sleep(&aisvc.qcount, &aisvc.lock) 阻塞等待，ai_service_worker_complete() 回写结果。此架构可自然扩展为多 worker 池：每个 worker 绑定一个 GPU，统一调度器根据负载和优先级分配请求。

&emsp;&emsp;第三，所有权检查为多租户隔离提供了基本语义。ai_find_req_locked(reqid, owner_pid) 同时校验请求标识和调用者 PID，ai_service_query() 和 ai_service_wait() 均通过此函数实施访问控制。这一设计确立了一条重要原则：知晓 reqid 不等于拥有访问权限，调用者身份必须与提交者一致。

&emsp;&emsp;第四，阻塞与唤醒机制支撑了高效的同步原语。两处等待使用不同通道以区分条件：worker 在队列空时睡眠于 &aisvc.qcount，入队者完成入队后唤醒；前台进程在请求未完成时睡眠于请求对象地址 req，worker 仅唤醒等待该特定请求的进程，避免了"惊群"问题。

&emsp;&emsp;第五，一次性消费语义确保资源确定性回收。ai_service_wait() 成功取走结果后调用 ai_req_reset() 将槽位置为 AIREQ_UNUSED，防止重复消费和槽位泄漏。ai_service_proc_exit() 在 worker 退出时遍历所有繁忙请求，统一标记 AIREQ_FAILED 并唤醒等待者、清空队列。这种批量清理模式虽简单，但保证系统不因 worker 单点故障而永久阻塞，为故障恢复提供了正确语义基础。

### 3.2 内存管理：模型共享与 KV Cache 按需分配的技术原型

&emsp;&emsp;Lab3 的 Lazy Allocation 和 Copy-on-Write 机制为云端 AIOS 的两大内存需求提供了直接技术基础。

&emsp;&emsp;COW 机制与模型权重共享存在清晰对应。在 COW_ALLOC 编译开关控制下，uvmcopy() 将父进程可写页以只读映射到子进程页表并设置 PTE_COW 标记，同时调用 kaddref() 增加引用计数；仅在写入共享页时，usertrap() 的 STORE_PAGE_FAULT 路径交由 cow_handle_fault() 执行页面复制。这一机制可直接类比模型权重共享：多个 worker 共享同一份权重物理页，无需各自独立加载。kalloc() 将引用计数初始化为 1，kfree() 在计数大于 1 时仅递减而不释放物理页，可用于判断旧版本模型何时安全卸载。

&emsp;&emsp;Lazy Allocation 与 KV cache 按需分配存在深刻相似性。LAZY_ALLOC 开启时，sys_sbrk() 对正向增长仅更新 p->sz 字段而不调用 uvmalloc()；物理页延迟至首次访问触发 page fault 后，经 usertrap() 和 proc_handle_page_fault() 最终由 user_lazy_alloc() 分配。copyout() 和 copyin() 均集成 lazy_alloc_walkaddr() 实现透明按需分配。smolprobe 演示程序展示：预留 2880 个虚拟页，短推理仅触发 179 个物理页映射，节省约 93% 物理内存。在云端 AIOS 中，系统可声明最大上下文长度但不预分配全部 KV cache 空间，仅在 decode 推进到某位置需写入 K/V 时才分配物理块。

&emsp;&emsp;此外，Lab3 的 page fault 三分支分流——COW fault 交由 cow_handle_fault() 处理，lazy fault 交由 proc_handle_page_fault() 处理，其余非法访问直接终止进程——构建了"检测异常 → 分类处理 → 透明恢复"的通用模式，可直接推广至 KV cache 缺页处理场景。

### 3.3 文件系统：模型管理、日志与持久化的基础

&emsp;&emsp;Lab4 的 FAT16 文件系统及关键词属性系统，在以下四个方面具备向云端场景迁移的潜力。

&emsp;&emsp;第一，模型文件存储与读取。FAT16 通过簇链表组织数据，以 FAT16_CLUSTER_EOC（0xfff8）标识链尾、FAT16_CLUSTER_FREE（0x0000）标识空闲簇。fat16fs_readi() 遍历簇链逐簇读取，fat16fs_writei() 支持跨簇写入和动态扩展。云端模型文件动辄数十 GB，簇链机制天然支持非连续大文件。模型文件作为只读共享资源，多个 worker 可并发读取同一模型无需数据副本。

&emsp;&emsp;第二，关键词属性系统为模型版本标记提供轻量方案。fat16fs_set_keywords() 在标准目录项前插入关键词伪目录项（属性 FAT16_ATTR_KW = 0x0f，类型标识高四位 FAT16_KW_TYPE = 0x90），query_file() 通过全盘扫描匹配关键词。在云端场景中，可将模型版本、用途标签和部署环境以关键词持久化存储，AI service 通过查询定位模型文件，无需外部配置或命名约定。

&emsp;&emsp;第三，文件系统日志为请求级故障恢复提供持久化基础。NexOS 原生超级块中 nlog 和 logstart 字段支撑 write-ahead logging 策略：先将操作写入日志区并标记日志头有效，再更新数据块；崩溃后通过重放日志保证一致性。将此迁移至 AI service：每个请求入队时将提交者身份、输入摘要和执行阶段写入持久化日志，worker 崩溃后可通过日志重放恢复未完成请求。

&emsp;&emsp;第四，错误传播链路已初步建立。底层文件系统函数（如 fat16fs_readi()）在文件缺失或损坏时返回错误码，AI service 将请求标记为 AIREQ_FAILED 并通过 ai_service_wait() 返回给提交者。这种自底向上的传播模式使上层无需直接与存储层交互，为诊断和监控体系提供了信息通道。

## 四、当前 NexOS 的不足与待改进方向

&emsp;&emsp;尽管前四次实验提供了关键原型，但距离生产级云端 AIOS 仍有明显差距，以下从五个维度分析。

&emsp;&emsp;在请求调度层面，当前仅支持单 worker 和 FIFO 队列。云端需要多 worker 并发调度——每个 worker 绑定一个 GPU，统一调度器根据负载、资源预估和优先级分配请求；短查询优先调度以降低延迟，长生成在资源预算内排队。此外缺乏超时机制：ai_service_worker_get() 和 ai_service_wait() 均使用无超时参数的 sleep()，若请求异常循环则 worker 永久阻塞，后续请求无法服务。

&emsp;&emsp;在 KV cache 管理层面，这是当前最显著的空白。AI service 不追踪请求 KV cache 消耗、不施加使用上限、不具备显存不足时的驱逐能力。Lab3 的 Lazy Allocation 提供了按需分配思想，但尚未与 AI service 打通——推理过程中的 KV cache 完全由底层 LLM runtime 自行管理。跨请求前缀复用完全缺失，共享相同提示词前缀的请求仍需各自计算和存储完整 KV cache。

&emsp;&emsp;在多租户隔离层面，ai_find_req_locked() 仅提供基于 PID 的粗粒度检查。云端需要更细粒度的配额管理：每租户并发数上限、总 KV cache 配额、优先级等级和速率限制。当前单个用户连续提交即可耗尽全部八个槽位，其他用户完全无法使用服务。

&emsp;&emsp;在故障恢复层面，ai_service_proc_exit() 的批量失败策略虽保证系统不永久阻塞，但所有已入队请求状态全部丢失，无任何持久化日志或检查点。Lab4 的日志机制尚未与 AI service 集成，请求状态完全局限于内存。

&emsp;&emsp;在模型生命周期管理层面，文件系统可存储模型并通过关键词标记，但缺乏系统级模型注册、版本切换和热更新。更换模型版本需手动替换文件并重启 worker，这意味着生产环境中的服务中断。

## 五、小结

&emsp;&emsp;在云端 AIOS 场景中，NexOS 的核心问题是：在模型权重常驻共享的前提下，高效、公平、安全地管理并发请求的调度、KV cache 分配、状态追踪和持久化存储。

&emsp;&emsp;当前实验成果提供了三个方面的基础。Lab2 的异步 AI service 建立了请求生命周期管理、所有权隔离和一次性消费的完整框架：八个槽位和循环队列构成资源池化单元，生产者-消费者架构提供提交与执行分离的调度模型，ai_find_req_locked() 的双重校验确立多租户访问控制语义，sleep/wakeup 提供可扩展同步原语，ai_req_reset() 和 ai_service_proc_exit() 共同构成资源确定性回收基础。Lab3 的 Lazy Allocation 验证了延迟资源分配的有效性——smolprobe 以 93% 的物理内存节省为 KV cache 按需分配提供实验证据；COW 则通过 PTE_COW 标记、引用计数和 page fault 驱动写时复制实现了零拷贝页面共享，为模型权重多 worker 共享提供了可迁移方案。Lab4 的文件系统通过簇链机制、关键词伪目录项和 write-ahead logging 为模型存储、版本标记和持久化日志提供了底层支撑。

&emsp;&emsp;未来改进方向可概括为三个递进层次。第一层是调度能力升级：将单 worker 扩展为多 worker 池，引入优先级和超时控制。第二层是资源感知建立：在 AI service 中引入 KV cache 感知管理层，利用 Lazy Allocation 按需分配、借鉴 COW 引用计数实现前缀复用。第三层是可靠性强化：将文件系统日志与 AI service 生命周期集成，实现请求状态持久化和崩溃恢复，同时建立模型热切换机制。三个层次的共同目标是推动 NexOS 从"能够运行一个 AI 请求"演进至"能够可靠、高效、公平地同时运行大量 AI 请求"的生产级阶段。

</div>
