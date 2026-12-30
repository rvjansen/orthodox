/* Native entry point shared by the two names of the Level B editor. */
#include "jit/rxvm_jit_auto.h"
#include <mach-o/dyld.h>
#include <sys/utsname.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern const rxvm_forge_package_v1 rxforge_pkg_nx2b, rxforge_pkg_library;

static void finish_terminal(void) {
    fputs("\033[?2004l\033[0m", stdout);
    fflush(stdout);
}

int main(int argc, char **argv) {
    char exe[PATH_MAX], bin[PATH_MAX], path[PATH_MAX];
    uint32_t size = sizeof exe;
    if (_NSGetExecutablePath(exe, &size) || !realpath(exe, bin)) return 1;
    *strrchr(bin, '/') = 0;
    setenv("NX2_BIN", bin, 1);
    if (snprintf(path, sizeof path, "%s/..", bin) >= sizeof path ||
        !realpath(path, exe)) return 1;
    setenv("NEPMHOME", exe, 0);

    if (argc > 1 && !strcmp(argv[1], "--help")) {
        snprintf(path, sizeof path, "%s/src/terminal/help.txt", exe);
        FILE *help = fopen(path, "r");
        if (!help) { perror(path); return 1; }
        int c;
        while ((c = getc(help)) != EOF) putchar(c);
        fclose(help);
        return 0;
    }
    if (!isatty(STDIN_FILENO) || !isatty(STDOUT_FILENO)) {
        fprintf(stderr, "%s needs an interactive terminal\n", argv[0]);
        return 1;
    }
    int first = 1;
    if (argc > 1 && (!strcmp(argv[1], "--profile") || !strcmp(argv[1], "/P"))) {
        if (argc < 3) { fputs("Expected profile filename\n", stderr); return 2; }
        setenv("NX2_PROFILE", argv[2], 1);
        first = 3;
    } else if (argc > 1 && !strcmp(argv[1], "--no-profile")) {
        setenv("NX2_PROFILE", "", 1);
        first = 2;
    } else if (argc > 1 && !strcmp(argv[1], "--")) first = 2;
    const char *home = getenv("HOME");
    if (!getenv("NX2_PROFILE") && home &&
        snprintf(path, sizeof path, "%s/.nx2.pro", home) < sizeof path &&
        access(path, R_OK) == 0) setenv("NX2_PROFILE", path, 1);

    struct utsname os;
    if (uname(&os) == 0) {
        setenv("NX2_OS_NAME", os.sysname, 1);
        setenv("NX2_OS_RELEASE", os.release, 1);
    }
    setenv("ESCDELAY", "35", 0);
    /* Keep filenames beginning with -- out of the Forge option parser. */
    char **args = calloc(argc + 2, sizeof *args);
    if (!args) return 1;
    args[0] = argv[0];
    args[1] = "--";
    memcpy(args + 2, argv + first, (argc - first) * sizeof *args);
    atexit(finish_terminal);
    fputs("\033[?2004h", stdout);
    fflush(stdout);
    const rxvm_forge_package_v1 *packages[] = {&rxforge_pkg_nx2b, &rxforge_pkg_library};
    int rc = rxvm_forge_entry_main(argc - first + 2, args, 2, packages);
    free(args);
    return rc;
}
