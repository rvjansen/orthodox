/* Both editors start an isolated VM. Swift passes its socket on stdin. */
#include "nxwire.h"
#include "crexxsaa.h"
#include <fcntl.h>
#ifdef _WIN32
#include <io.h>
#else
#include <unistd.h>
#endif

static FILE *replies;

static int dispatch(const crexxsaa_address_request *req,
                    crexxsaa_address_response *response, void *data) {
    FILE *channel = data;
    fprintf(channel, "C%s%c", req->command, 0);
    fflush(channel);
    for (;;) {
        char *reply = record(replies);
        if (!reply) exit(1);
        if (*reply == 'R') {
            response->rc = atoi(reply+1);
            free(reply);
            return 0;
        }
        char *value = strchr(reply,'=');
        if (*reply != 'V' || !value) exit(1);
        *value++ = 0;
        if (req->context && crexxsaa_address_variable_set(req->context,reply+1,value,strlen(value))) exit(1);
        free(reply);
    }
}

int main(int argc, char **argv) {
#ifdef _WIN32
    // Reserve the binary pipes for ADDRESS X, keeping SAY out of the protocol.
    FILE *channel = _fdopen(_dup(1),"wb");
    replies = _fdopen(_dup(0),"rb");
    if (!replies || !channel || !freopen("NUL","r",stdin) || !freopen("NUL","w",stdout)) return 1;
    _setmode(_fileno(channel),_O_BINARY);
    _setmode(_fileno(replies),_O_BINARY);
    const char *tools = getenv("NX2_TOOLS");
    char library[4096];
    if (!tools || snprintf(library,sizeof library,"%s/library.rxbin",tools)>=sizeof library) return 1;
#else
    const char *tools = TOOLS, *library = TOOLS "/library.rxbin";
    FILE *channel;
    if (argc == 5 && !strcmp(argv[4],"--stdio")) {
        channel = fdopen(dup(STDOUT_FILENO),"w");
        replies = fdopen(dup(STDIN_FILENO),"r");
        if (!channel || !replies || !freopen("/dev/null","r",stdin) ||
            !freopen("/dev/null","w",stdout)) return 1;
        fcntl(fileno(channel),F_SETFD,FD_CLOEXEC);
        fcntl(fileno(replies),F_SETFD,FD_CLOEXEC);
        argc--;
    } else {
        int channel_fd = 3;
        if (argc == 5 && !strcmp(argv[4],"--stdin-socket")) {
            channel_fd = dup(STDIN_FILENO);
            if (channel_fd < 0 || !freopen("/dev/null","r",stdin)) return 1;
            argc--;
        }
        fcntl(channel_fd,F_SETFD,FD_CLOEXEC);
        channel = fdopen(channel_fd,"r+");
        replies = channel;
    }
#endif
    crexxsaa_context *ctx = NULL;
    int rc = 0;
    if (argc != 4 || !channel || crexxsaa_create(tools,library,&ctx)) return 1;
    if (crexxsaa_register_address_environment(ctx,"X",dispatch,channel) ||
        crexxsaa_set_address_environment(ctx,"X") ||
        crexxsaa_run_rxbin(ctx,argv[1],2,(const char **)(argv+2),&rc))
        fprintf(channel,"E%s%c",crexxsaa_last_error(ctx),0);
    else if (rc) fprintf(channel,"EMacro exited with RC %d%c",rc,0);
    else {
        /* Show a pending list on successful exit. There is no live variable pool. */
        crexxsaa_address_request pending = {"X","WINWAIT",NULL};
        crexxsaa_address_response response = {0};
        dispatch(&pending,&response,channel);
        fprintf(channel,"D%c",0);
    }
    fclose(channel);
    crexxsaa_destroy(ctx);
    return 0;
}
