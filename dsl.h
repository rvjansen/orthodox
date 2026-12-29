#pragma once
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef void (*TokenSink)(void *context, const char *role, size_t start, size_t length);
typedef struct Parser Parser;
Parser *parser_open(const char *compiler);
int parser_scan(Parser *parser, const char *text, TokenSink emit, void *context);
void parser_interrupt(Parser *parser);
void parser_close(Parser *parser);
#ifdef __cplusplus
}
#endif
