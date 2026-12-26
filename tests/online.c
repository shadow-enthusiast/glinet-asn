/* Test only: the firmware's "is the router online" check needs a live router.
   gcc -shared -fPIC -nostdlib -o online.so online.c */
int get_net_status(void) { return 1; }
