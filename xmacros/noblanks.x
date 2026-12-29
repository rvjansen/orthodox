/***************************************************************************/
/*                                                                         */
/* Remove all blank lines from the current file.  Requires version 1.48 of */
/* the editor or later.                                                    */
/*                                                                         */
/* Written by B. Thompson, October 7, 1994                                 */
/*                                                                         */
/***************************************************************************/

'extract /size/'
do row = size.1 to 1 by -1
  'cursor' row 1
  'extract /curline/'
  if strip(curline.1) = '' then 'delete 1'
end
'cursor 1 1'
exit
