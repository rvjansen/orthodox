/******************************************************************/
/* Convert metres to feet and inches                              */
/* Toby Thurston - 23 Oct 1997  who is 1.88m or 6' 2" tall        */
/******************************************************************/
arg m
in = 100 * m / 2.54
ft = in % 12
in = format(in // 12,,0)
'cursor data'
'keyin' ft"'" in'" '
exit
