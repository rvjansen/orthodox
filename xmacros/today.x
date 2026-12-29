/***************************************************************************/
/*                                                                         */
/* X2 macro to put today's date into the file using mm/dd/yy format        */
/* Respect INSERT mode.                                                    */
/*                                                                         */
/* Written by Wing F. Yuen                              WFY316 at PKMFGVM1 */
/*                                                                07/26/95 */
/************************************************************************* */

c = 'COMMAND'
c 'EXTRACT /INSERT/'
c 'EXTRACT /CURLINE/'
c 'EXTRACT /CURSOR/'

arg fmt
if fmt = '' then fmt = 'U'
if length(fmt) <> 1 | pos(fmt,'BDEMNOSUW') = 0 then do
  'msg Use a DATE() code: B D E M N O S U W'
  exit
end
today = date(fmt)
if INSERT.1 = 1 then curline.1 = insert(today, curline.1, cursor.2-1)
                else curline.1 = overlay(today, curline.1, cursor.2)
c 'REPLACE' curline.1                               /* replace with new one*/
c 'CURSOR' cursor.1 cursor.2

Exit
