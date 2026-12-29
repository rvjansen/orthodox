/******************************************************************/
/* Copy down -- fill a block mark with the top line of the mark   */
/* Toby Thurston - 28 Aug 1997                                    */
/******************************************************************/
'extract /mark/'                       /* get the mark (if any)   */
select                                 /* check mark is ok        */
  when mark.0 = 0 then "msg Nothing marked! Mark a block with the text to copy at the top"
  when mark.6 = 0 then "msg Mark exists off screen in" mark.1
  when mark.4 = 0 then "msg I need a block mark not a line mark."
  when mark.2 = mark.3 then "msg Extend the mark down..."
otherwise                              /* mark is ok now          */
  'extract /cursor/'                   /* remember where we were  */
  'extract /line' mark.2'/'            /* get the line            */
  s = substr(line.1,mark.4,mark.5-mark.4+1)  /* get the substring */
  do row = mark.2 + 1 to mark.3
    'cursor' row 1
    'extract /curline/'
    'replace' overlay(s,curline.1,mark.4)
  end
  'cursor' cursor.1 cursor.2
end
exit
