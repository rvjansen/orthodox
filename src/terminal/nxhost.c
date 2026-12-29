/* Run Classic macros outside the editor VM. fd 3 is the editor socket. */
#include "nxwire.h"
#include "crexxsaa.h"

static int dispatch(const crexxsaa_address_request *req,
                    crexxsaa_address_response *response, void *data) {
    FILE *channel = data;
    fprintf(channel, "C%s%c", req->command, 0);
    fflush(channel);
    for (;;) {
        char *reply = record(channel);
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
    FILE *channel = fdopen(3,"r+");
    crexxsaa_context *ctx = NULL;
    int rc = 0;
    if (argc != 4 || !channel || crexxsaa_create(TOOLS,TOOLS "/library.rxbin",&ctx)) return 1;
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
