#include "types.h"
#include "riscv.h"
#include "memlayout.h"
#include "defs.h"
#include "proc.h"
#include "param.h"

// 内核页表（所有硬件线程共享）。
pagetable_t kernel_pagetable;

extern char etext[]; // kernel.ld 提供此符号（内核代码段结束地址）。
extern char trampoline[]; // kernel.ld 提供此符号（蹦床页起始地址）。

// 前向声明（避免 -Werror=implicit-function-declaration）。
pte_t *walk(pagetable_t pagetable, uint64 va, int alloc);
int mappages(pagetable_t pagetable, uint64 va, uint64 size, uint64 pa, int perm);
uint64 uvmdealloc(pagetable_t pagetable, uint64 oldsz, uint64 newsz);

static void kvmmap(pagetable_t kpgtbl, uint64 va, uint64 pa, uint64 sz, int perm) {
    // va/pa/size 必须对齐到页面大小，这是 mappages() 的前置条件。
    if ((va % PGSIZE) || (pa % PGSIZE) || (sz % PGSIZE)) {
        panic("kvmmap: not aligned");
    }
    if (mappages(kpgtbl, va, sz, pa, perm) != 0) {
        panic("kvmmap: mappages");
    }
}

static pagetable_t kvmmake(void) {
    pagetable_t kpgtbl = (pagetable_t)kalloc();
    if (kpgtbl == 0) {
        panic("kvmmake: kalloc");
    }
    memset(kpgtbl, 0, PGSIZE);

    // 外设 MMIO 区域映射。
    kvmmap(kpgtbl, UART0, UART0, PGSIZE, PTE_R | PTE_W);
    kvmmap(kpgtbl, PLIC, PLIC, 0x4000000, PTE_R | PTE_W);
    kvmmap(kpgtbl, VIRTIO0, VIRTIO0, PGSIZE, PTE_R | PTE_W);

    // 内核代码段：可读可执行 (R-X)。
    kvmmap(kpgtbl, KERNBASE, KERNBASE, (uint64)etext - KERNBASE, PTE_R | PTE_X);
    // 内核数据段和可用物理内存：可读可写 (R-W)。
    kvmmap(kpgtbl, (uint64)etext, (uint64)etext, PHYSTOP - (uint64)etext, PTE_R | PTE_W);

    kvmmap(kpgtbl, TRAMPOLINE, (uint64)trampoline, PGSIZE, PTE_R | PTE_X);

    return kpgtbl;
}

void kvminit(void) {
    kernel_pagetable = kvmmake();
}

void kvminithart(void) {
    // 等待之前对页表内存的写入全部完成。
    sfence_vma();

    w_satp(MAKE_SATP(kernel_pagetable));

    // 刷新 TLB 中的旧表项。
    sfence_vma();
}

// 返回页表 pagetable 中对应虚拟地址 va 的 PTE 地址。
// 如果 alloc != 0，则为缺失的中间级页表页分配物理内存。
pte_t *walk(pagetable_t pagetable, uint64 va, int alloc) {
    if (va >= MAXVA) {
        panic("walk");
    }

    for (int level = 2; level > 0; level--) {
        pte_t *pte = &pagetable[PX(level, va)];
        if (*pte & PTE_V) {
            // 进入下一级页表。
            pagetable = (pagetable_t)PTE2PA(*pte);
        } else {
            if (!alloc) {
                return 0;
            }
            pagetable_t newpt = (pagetable_t)kalloc();
            if (newpt == 0) {
                return 0;
            }
            memset(newpt, 0, PGSIZE);
            *pte = PA2PTE(newpt) | PTE_V;
            pagetable = newpt;
        }
    }
    return &pagetable[PX(0, va)];
}

// 查找虚拟地址对应的物理地址。
// 若未映射则返回 0。
// 仅可用于查找用户页。
uint64 walkaddr(pagetable_t pagetable, uint64 va) {
    if (va >= MAXVA) {
        return 0;
    }
    pte_t *pte = walk(pagetable, va, 0);
    if (pte == 0) {
        return 0;
    }
    if ((*pte & PTE_V) == 0) {
        return 0;
    }
    if ((*pte & PTE_U) == 0) {
        return 0;
    }
    return PTE2PA(*pte);
}

static int should_lazy_alloc(struct proc *p, pagetable_t pagetable, uint64 va) {
    if (va >= p->sz) {
        return 0;
    }
    if (va >= TRAPFRAME) {
        return 0;
    }
    pte_t *pte = walk(pagetable, va, 0);
    if (pte != 0 && (*pte & PTE_V)) {
        return 0;
    }
    return 1;
}

int user_lazy_alloc(struct proc *p, pagetable_t pagetable, uint64 va) {
    uint64 page = PGROUNDDOWN(va);
    if (!should_lazy_alloc(p, pagetable, page)) {
        return -1;
    }
    void *mem = kalloc();
    if (mem == 0) {
        return -1;
    }
    memset(mem, 0, PGSIZE);
    if (mappages(pagetable, page, PGSIZE, (uint64)mem, PTE_R | PTE_W | PTE_U) != 0) {
        kfree(mem);
        return -1;
    }
    return 0;
}


extern int lazy_alloc_enabled;
static uint64 lazy_alloc_walkaddr(pagetable_t pagetable, uint64 va, int write) {
    (void) write;
    uint64 pa = walkaddr(pagetable, va);
    if (pa != 0) {
        return pa;
    }
    if (lazy_alloc_enabled) {
        struct proc *p = myproc();
        if (p != 0 && p->pagetable == pagetable) {
            if (user_lazy_alloc(p, pagetable, va) == 0) {
                return walkaddr(pagetable, va);
            }
        }
    }
    return 0;
}

// 为从 va 开始的虚拟地址区间创建 PTE，映射到从 pa 开始的物理地址。
// va 和 size 必须对齐到页面大小。
// 成功返回 0；如果 walk() 无法分配所需的页表页则返回 -1。
int mappages(pagetable_t pagetable, uint64 va, uint64 size, uint64 pa, int perm) {
    if ((va % PGSIZE) != 0) {
        panic("mappages: va not aligned");
    }
    if ((size % PGSIZE) != 0) {
        panic("mappages: size not aligned");
    }
    if (size == 0) {
        panic("mappages: size");
    }

    uint64 a = va;
    uint64 last = va + size - PGSIZE;
    for (;;) {
        pte_t *pte = walk(pagetable, a, 1);
        if (pte == 0) {
            return -1;
        }
        // 检查 PTE 是否已有效映射（不允许重复映射）。
        if (*pte & PTE_V) {
            panic("mappages: remap");
        }
        *pte = PA2PTE(pa) | perm | PTE_V;
        if (a == last) {
            break;
        }
        a += PGSIZE;
        pa += PGSIZE;
    }
    return 0;
}

// 创建一个空的用户页表。
// 内存不足时返回 0。
pagetable_t uvmcreate(void) {
    pagetable_t pagetable = (pagetable_t)kalloc();
    if (pagetable == 0) {
        return 0;
    }
    memset(pagetable, 0, PGSIZE);
    return pagetable;
}

// 从 va 开始取消映射 npages 个页面。va 必须对齐到页面大小。
// 如果映射不存在也没关系（不会报错）。
// 可选地释放对应的物理内存。
void uvmunmap(pagetable_t pagetable, uint64 va, uint64 npages, int do_free) {
    if ((va % PGSIZE) != 0) {
        panic("uvmunmap: not aligned");
    }

    for (uint64 a = va; a < va + npages * PGSIZE; a += PGSIZE) {
        pte_t *pte = walk(pagetable, a, 0);
        if (pte == 0) {
            continue;
        }
        if ((*pte & PTE_V) == 0) {
            continue;
        }
        if (do_free) {
            uint64 pa = PTE2PA(*pte);
            kfree((void *)pa);
        }
        *pte = 0;
    }
}

// 分配 PTE 和物理内存，将进程从 oldsz 扩展到 newsz。
// oldsz 和 newsz 不需要对齐到页面大小。成功返回新大小，出错返回 0。
uint64 uvmalloc(pagetable_t pagetable, uint64 oldsz, uint64 newsz, int xperm) {
    if (newsz < oldsz) {
        return oldsz;
    }

    uint64 a = PGROUNDUP(oldsz);
    for (; a < newsz; a += PGSIZE) {
        void *mem = kalloc();
        if (mem == 0) {
            uvmdealloc(pagetable, a, oldsz);
            return 0;
        }
        memset(mem, 0, PGSIZE);
        if (mappages(pagetable, a, PGSIZE, (uint64)mem, PTE_R | PTE_U | xperm) != 0) {
            kfree(mem);
            uvmdealloc(pagetable, a, oldsz);
            return 0;
        }
    }
    return newsz;
}

// 释放用户页，将进程大小从 oldsz 缩减到 newsz。
// 返回新的进程大小。
uint64 uvmdealloc(pagetable_t pagetable, uint64 oldsz, uint64 newsz) {
    if (newsz >= oldsz) {
        return oldsz;
    }
    if (PGROUNDUP(newsz) < PGROUNDUP(oldsz)) {
        uint64 npages = (PGROUNDUP(oldsz) - PGROUNDUP(newsz)) / PGSIZE;
        uvmunmap(pagetable, PGROUNDUP(newsz), npages, 1);
    }
    return newsz;
}

int uvmmapped_pages(pagetable_t pagetable, uint64 sz) {
    int n = 0;

    for (uint64 va = 0; va < sz; va += PGSIZE) {
        pte_t *pte = walk(pagetable, va, 0);
        if (pte != 0 && (*pte & PTE_V) && (*pte & PTE_U)) {
            n++;
        }
    }

    return n;
}

// 递归释放页表页。
// 调用前必须已清除所有叶子映射。
static void freewalk(pagetable_t pagetable) {
    for (int i = 0; i < 512; i++) {
        pte_t pte = pagetable[i];
        if ((pte & PTE_V) && (pte & (PTE_R | PTE_W | PTE_X)) == 0) {
            // 此 PTE 指向下一级页表。
            uint64 child = PTE2PA(pte);
            freewalk((pagetable_t)child);
            pagetable[i] = 0;
        } else if (pte & PTE_V) {
            panic("freewalk: leaf");
        }
    }
    kfree((void *)pagetable);
}

// 先释放用户内存页，再释放页表页本身。
void uvmfree(pagetable_t pagetable, uint64 sz) {
    if (sz > 0) {
        uvmunmap(pagetable, 0, PGROUNDUP(sz) / PGSIZE, 1);
    }
    freewalk(pagetable);
}

// 将父进程页表中的内存复制到子进程页表。
// 启用 COW 时：以只读方式共享物理页并标记 PTE_COW。
// 未启用 COW 时：完整复制页表和物理内存（原始行为）。
// 成功返回 0，失败返回 -1（并释放已分配的页面）。
int uvmcopy(pagetable_t old, pagetable_t new, uint64 sz) {
    for (uint64 i = 0; i < sz; i += PGSIZE) {
        pte_t *pte = walk(old, i, 0);
        if (pte == 0) {
            continue;
        }
        if ((*pte & PTE_V) == 0) {
            continue;
        }

        uint64 pa = PTE2PA(*pte);
        uint flags = (uint)PTE_FLAGS(*pte);

// 启用 COW_ALLOC 时，fork 应避免不必要的物理页复制。
#if COW_ALLOC
        if (flags & PTE_W) {
            if (mappages(new, i, PGSIZE, pa, (flags & ~PTE_W) | PTE_COW) != 0) {
                goto err;
            }
            *pte = (*pte & ~PTE_W) | PTE_COW;
        } else {
            if (mappages(new, i, PGSIZE, pa, flags) != 0) {
                goto err;
            }
        }
        kaddref((void *)pa);
#else
        // 立即复制：分配新页面并复制数据。
        void *mem = kalloc();
        if (mem == 0) {
            goto err;
        }
        memmove(mem, (void *)pa, PGSIZE);
        if (mappages(new, i, PGSIZE, (uint64)mem, flags) != 0) {
            kfree(mem);
            goto err;
        }
#endif
    }
    return 0;

err:
    uvmunmap(new, 0, PGROUNDUP(sz) / PGSIZE, 1);
    return -1;
}

int uvmcopyrange(pagetable_t old, pagetable_t new, uint64 start, uint64 len) {
    if ((start % PGSIZE) != 0 || (len % PGSIZE) != 0) {
        panic("uvmcopyrange: not aligned");
    }

    for (uint64 i = 0; i < len; i += PGSIZE) {
        uint64 va = start + i;
        pte_t *pte = walk(old, va, 0);
        if (pte == 0 || (*pte & PTE_V) == 0) {
            continue;
        }

        uint64 pa = PTE2PA(*pte);
        uint flags = (uint)PTE_FLAGS(*pte);
        void *mem = kalloc();
        if (mem == 0) {
            goto err;
        }
        memmove(mem, (void *)pa, PGSIZE);
        if (mappages(new, va, PGSIZE, (uint64)mem, flags) != 0) {
            kfree(mem);
            goto err;
        }
    }
    return 0;

err:
    uvmunmap(new, start, len / PGSIZE, 1);
    return -1;
}

// 清除 va 处 PTE 的用户可访问位。
// 用于在用户栈下方创建保护页。
void uvmclear(pagetable_t pagetable, uint64 va) {
    pte_t *pte = walk(pagetable, va, 0);
    if (pte == 0) {
        panic("uvmclear");
    }
    *pte &= ~PTE_U;
}

// 处理写时复制（COW）缺页异常：分配新页面，复制旧数据，更新 PTE。
// 成功返回 0，失败返回 -1。
// usertrap（Store Page Fault）和 copyout 都会调用此函数。
#if COW_ALLOC
// [COW] 处理写缺页异常：当本进程是唯一所有者时恢复其写权限，
// 否则将数据复制到私有页中。
int cow_handle_fault(pagetable_t pagetable, uint64 va) {
    uint64 page = PGROUNDDOWN(va);
    if (page >= MAXVA) {
        return -1;
    }
    pte_t *pte = walk(pagetable, page, 0);
    if (pte == 0) {
        return -1;
    }
    if ((*pte & PTE_V) == 0 || (*pte & PTE_U) == 0 || (*pte & PTE_COW) == 0) {
        return -1;
    }

    uint64 pa = PTE2PA(*pte);
    if (kgetref((void *)pa) == 1) {
        *pte = (*pte & ~PTE_COW) | PTE_W;
        return 0;
    }

    void *mem = kalloc();
    if (mem == 0) {
        return -1;
    }
    memmove(mem, (void *)pa, PGSIZE);

    pte_t old = *pte;
    *pte = 0;
    uint64 newflags = (PTE_FLAGS(old) & ~PTE_COW) | PTE_W;
    if (mappages(pagetable, page, PGSIZE, (uint64)mem, newflags) != 0) {
        kfree(mem);
        *pte = old;
        return -1;
    }
    kfree((void *)pa);
    return 0;
}
#endif

// 从内核空间复制数据到用户空间。
// 将 len 字节从 src 复制到指定页表中虚拟地址 dstva 处。
// 成功返回 0，出错返回 -1。
int copyout(pagetable_t pagetable, uint64 dstva, char *src, uint64 len) {
    while (len > 0) {
        uint64 va0 = PGROUNDDOWN(dstva);
        if (va0 >= MAXVA) {
            return -1;
        }
        uint64 pa0 = lazy_alloc_walkaddr(pagetable, va0, 1);
        if (pa0 == 0) {
            return -1;
        }
        pte_t *pte = walk(pagetable, va0, 0);
        if (pte == 0) {
            return -1;
        }
#if COW_ALLOC
        if (*pte & PTE_COW) {
            if (cow_handle_fault(pagetable, va0) != 0) {
                return -1;
            }
            pa0 = walkaddr(pagetable, va0);
            if (pa0 == 0) {
                return -1;
            }
        }
#endif
        if ((*pte & PTE_W) == 0) {
            return -1;
        }

        uint64 n = PGSIZE - (dstva - va0);
        if (n > len) {
            n = len;
        }
        memmove((void *)(pa0 + (dstva - va0)), src, (uint)n);

        len -= n;
        src += n;
        dstva = va0 + PGSIZE;
    }
    return 0;
}

// 从用户空间复制数据到内核空间。
// 将 len 字节从指定页表中虚拟地址 srcva 处复制到 dst。
// 成功返回 0，出错返回 -1。
int copyin(pagetable_t pagetable, char *dst, uint64 srcva, uint64 len) {
    while (len > 0) {
        uint64 va0 = PGROUNDDOWN(srcva);
        uint64 pa0 = lazy_alloc_walkaddr(pagetable, va0, 0);
        if (pa0 == 0) {
            return -1;
        }

        uint64 n = PGSIZE - (srcva - va0);
        if (n > len) {
            n = len;
        }
        memmove(dst, (void *)(pa0 + (srcva - va0)), (uint)n);

        len -= n;
        dst += n;
        srcva = va0 + PGSIZE;
    }
    return 0;
}

// 从用户空间复制一个以 null 结尾的字符串到内核空间。
// 从指定页表中虚拟地址 srcva 处复制字节到 dst，
// 遇到 '\0' 或达到 max 字节时停止。
// 成功返回 0，出错返回 -1。
int copyinstr(pagetable_t pagetable, char *dst, uint64 srcva, uint64 max) {
    int got_null = 0;

    while (got_null == 0 && max > 0) {
        uint64 va0 = PGROUNDDOWN(srcva);
        uint64 pa0 = lazy_alloc_walkaddr(pagetable, va0, 0);
        if (pa0 == 0) {
            return -1;
        }

        uint64 n = PGSIZE - (srcva - va0);
        if (n > max) {
            n = max;
        }

        char *p = (char *)(pa0 + (srcva - va0));
        while (n > 0) {
            if (*p == '\0') {
                *dst = '\0';
                got_null = 1;
                break;
            }
            *dst = *p;
            dst++;
            p++;
            n--;
            max--;
        }

        srcva = va0 + PGSIZE;
    }

    return got_null ? 0 : -1;
}
