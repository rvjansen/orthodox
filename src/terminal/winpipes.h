#pragma once
#include "winprocess.h"
static HANDLE pipe_child(char **argv,HANDLE *writer,HANDLE *reader) {
    SECURITY_ATTRIBUTES sa = {sizeof sa,NULL,TRUE};
    STARTUPINFOA si = {sizeof si};
    si.dwFlags = STARTF_USESTDHANDLES;
    HANDLE output=NULL, input=NULL, child=NULL;
    if (!CreatePipe(&si.hStdInput,&input,&sa,0) ||
        !SetHandleInformation(input,HANDLE_FLAG_INHERIT,0) ||
        !CreatePipe(&output,&si.hStdOutput,&sa,0) ||
        !SetHandleInformation(output,HANDLE_FLAG_INHERIT,0)) goto cleanup;
    si.hStdError = CreateFileA("NUL",GENERIC_WRITE,FILE_SHARE_WRITE,&sa,OPEN_EXISTING,0,NULL);
    if (si.hStdError!=INVALID_HANDLE_VALUE) child = start_child(argv,&si,NULL);
cleanup:
    if (si.hStdInput) CloseHandle(si.hStdInput);
    if (si.hStdOutput) CloseHandle(si.hStdOutput);
    if (si.hStdError && si.hStdError!=INVALID_HANDLE_VALUE) CloseHandle(si.hStdError);
    if (child) {
        *writer=input;
        *reader=output;
    } else {
        if (input) CloseHandle(input);
        if (output) CloseHandle(output);
    }
    return child;
}
