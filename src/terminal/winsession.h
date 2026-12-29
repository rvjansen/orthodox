// Win32 equivalent of the POSIX socket pair. Only child pipe ends inherit.
#include "winpipes.h"
#include <io.h>
#include <fcntl.h>
#include <stdarg.h>
typedef struct { HANDLE process, output; FILE *input; } Session;
static Session sessions[8];
static int depth;

static int launch(char **argv) {
    if (depth==8) return 0;
    HANDLE output=NULL,input=NULL;
    HANDLE child=pipe_child(argv,&input,&output);
    if (child) {
        int fd = _open_osfhandle((intptr_t)input,_O_WRONLY|_O_BINARY);
        FILE *io = fd<0 ? NULL : _fdopen(fd,"wb");
        if (io) {
            sessions[depth++] = (Session){child,output,io};
            return 1;
        }
        if (fd>=0) { _close(fd); input=NULL; }
        TerminateProcess(child,1);
        CloseHandle(child);
    }
    if (output) CloseHandle(output);
    if (input) CloseHandle(input);
    return 0;
}

static void reap(int stop) {
    Session s = sessions[--depth];
    fclose(s.input);
    CloseHandle(s.output);
    if (stop || WaitForSingleObject(s.process,3000)!=WAIT_OBJECT_0)
        TerminateProcess(s.process,1);
    CloseHandle(s.process);
}

static void send_macro(const char *format, ...) {
    va_list args;
    va_start(args,format);
    vfprintf(sessions[depth-1].input,format,args);
    va_end(args);
}

static char *receive_record(void) {
    Session *s = sessions+depth-1;
    fflush(s->input);
    ULONGLONG deadline = GetTickCount64()+30000;
    size_t length=0;
    char *data=NULL;
    // The host waits for a reply after every record.
    while (GetTickCount64()<deadline) {
        DWORD available, n;
        if (!PeekNamedPipe(s->output,NULL,0,NULL,&available,NULL)) break;
        if (!available) { Sleep(1); continue; }
        char *next = realloc(data,length+available);
        if (!next) break;
        data = next;
        if (!ReadFile(s->output,data+length,available,&n,NULL) || !n) break;
        length += n;
        if (data[length-1]==0) {
            if (*data!='C') reap(0);
            return data;
        }
    }
    free(data);
    reap(1);
    return strdup("EMacro failed or timed out");
}
