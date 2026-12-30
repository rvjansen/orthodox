#pragma once
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
// UTF-8 results are borrowed until the next call on this thread. Display
// rows are one-based. Empty means unhandled; V mask, R reset, D replacement and reset, T replacement retaining visibility,
// C visible selection, L literal find, E error. A '-' run occupies one shadow row.
const char *line_filter(const char *request, const char *text, const char *mask, int row, int last);
// Macro cursors and marks always use physical record numbers.
const char *line_filter_macro(const char *request, const char *text, const char *mask, int row, int last);
// HEX is a distinct preview mode. Overwrite one digit at a one-based display position.
const char *hex_edit(const char *text, int row, int column, int digit);
// TS/TF/SPLITJ. In/out zero-based cursor in scalars or UTF-16. T text, E error, empty unhandled.
const char *text_flow(const char *request, const char *text, int *point, int utf16);
const char *line_preview(const char *text, const char *mask);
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
