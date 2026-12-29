#pragma once
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct KeywordSet KeywordSet;
typedef struct { size_t start, length; int bg, fg; } ColourSpan;
// The set owns the returned spans until the next scan. Pass an empty name for untitled.
KeywordSet *keywords_open(const char *root, const char *name);
// LPEX scans use original palette indices and flag underlined tokens in bg.
enum { LPEX_UNDERLINE = -2 };
KeywordSet *keywords_open_lpex(const char *root, const char *name);
// 0 EPM, 1 parsing, 2 parsed, -1 unavailable (EPM fallback)
int keywords_status(KeywordSet *set);
void keywords_close(KeywordSet *set);
const char *keywords_mode(const KeywordSet *set);
const ColourSpan *keywords_scan(KeywordSet *set, const char *text, size_t bytes,
                                int utf16, size_t *count);
#ifdef __cplusplus
}
#endif
