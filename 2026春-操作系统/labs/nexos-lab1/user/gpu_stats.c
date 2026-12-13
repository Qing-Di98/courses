#include "user.h"
#include "fcntl.h"
#include "gpu.h"

int main(void)
{
    int fd = open("/gpu", O_RDWR);
    if (fd < 0)
    {
        printf("open /gpu failed\n");
        return 1;
    }
    struct gpu_stats st;
    if (ioctl(fd, GPU_IOC_GET_STATS, (uint64)&st) < 0)
    {
        printf("ioctl GPU_IOC_GET_STATS failed\n");
        close(fd);
        return 1;
    }

    printf("gpu matmul_ops: %llu", st.matmul_ops);

    close(fd);
    return 0;
}