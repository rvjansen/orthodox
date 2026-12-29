#ifndef NX_WINPROCESS_H
#define NX_WINPROCESS_H
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// CreateProcess takes a single command line. Quote for the Windows C runtime,
// including empty arguments, embedded quotes and final backslashes.
static HANDLE start_child(char *const args[], STARTUPINFOA *startup, const char *cwd) {
    char *command = malloc(32768);
    if (!command) return NULL;
    size_t used = 0;
    for (int i=0; args[i]; i++) {
        const char *p = args[i];
        if (used+2*strlen(p)+4 > 32767) { free(command); return NULL; }
        if (i) command[used++] = ' ';
        command[used++] = '"';
        while (*p) {
            size_t slashes = strspn(p,"\\");
            p += slashes;
            if (!*p || *p=='"') slashes *= 2;
            if (*p=='"') slashes++;
            memset(command+used,'\\',slashes);
            used += slashes;
            if (*p) command[used++] = *p++;
        }
        command[used++] = '"';
    }
    command[used] = 0;
    PROCESS_INFORMATION process;
    BOOL ok = CreateProcessA(args[0],command,NULL,NULL,
        (startup->dwFlags & STARTF_USESTDHANDLES)!=0,0,NULL,cwd,startup,&process);
    free(command);
    if (!ok) return NULL;
    CloseHandle(process.hThread);
    return process.hProcess;
}

static int wait_child(HANDLE child) {
    if (!child) return 1;
    DWORD status = 1;
    WaitForSingleObject(child,INFINITE);
    GetExitCodeProcess(child,&status);
    CloseHandle(child);
    return (int)status;
}
#endif
