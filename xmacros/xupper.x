/* Uppercase the current line through X2 editor commands. */
address X
'extract /curline/'
if rc <> 0 then exit rc
'replace' translate(curline.1)
exit rc
