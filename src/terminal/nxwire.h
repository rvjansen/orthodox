/* Private socket protocol. Each record is a tag and NUL-terminated UTF-8.
   C command, V variable, R return code, E failure, D done. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static char *record(FILE *stream) {
    char *data = NULL;
    size_t size = 0;
    ssize_t n = getdelim(&data, &size, 0, stream);
    if (n < 2 || data[n-1]) { free(data); return NULL; }
    return data;
}
