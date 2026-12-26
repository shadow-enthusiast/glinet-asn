/* Test only, preloaded into the firmware's RPC program (glc).
   clang -shared -fPIC -nostdlib -o online.so online.c */

/* The firmware's "is the router online" check needs a live router. */
int get_net_status(void) { return 1; }

/* glc asks for 4096 bytes in a smaller buffer at the end of a page. The kernel writes what there is,
   qemu-user checks all 4096 bytes first and fails with EFAULT. So read standard input byte by byte. */
long syscall(long n, ...);
#ifdef __mips__
#define SYS_READ 4003
#else
#define SYS_READ 63
#endif
long read(int fd, void *buf, unsigned long n)
{
	unsigned long got = 0;
	long r = 0;
	if (fd != 0 || n != 4096)
		return syscall(SYS_READ, (long)fd, buf, n);
	while (got < n && (r = syscall(SYS_READ, 0L, (char *)buf + got, 1L)) == 1)
		got++;
	return got ? (long)got : r;
}
