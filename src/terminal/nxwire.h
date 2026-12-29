/* Private socket protocol. Each record is a tag and NUL-terminated UTF-8.
   C command, V variable, R return code, E failure, D done. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static char *record(FILE *stream) {
#ifdef _WIN32
    size_t size=256, used=0;
    char *data=malloc(size);
    if (!data) return NULL;
    int c;
    while ((c=fgetc(stream))!=EOF) {
        if (used==size) {
            char *next=realloc(data,size*=2);
            if (!next) break;
            data=next;
        }
        data[used++]=(char)c;
        if (!c) return data;
    }
    free(data);
    return NULL;
#else
    char *data = NULL;
    size_t size = 0;
    ssize_t n = getdelim(&data, &size, 0, stream);
    if (n < 2 || data[n-1]) { free(data); return NULL; }
    return data;
#endif
}
