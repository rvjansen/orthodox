/***************************************************************************/
/*                                                                         */
/* XPROFILE.E - Sample profile for configuring the X2 Editor so it looks   */
/* and behaves as closely as possible to the default EOS2 configuration.   */
/* This is not a perfect mapping since not all EOS2 functions are          */
/* reproduced in X2.                                                       */
/*                                                                         */
/* If you have Rexx available, you may wish to set key f6 to "Macro boxes" */
/* to get drawing capabilities.  Boxes.x is available through xmacros.zip. */
/*                                                                         */
/* This profile may be run standalone or as overrides to the default       */
/* profile, depending on whether syntax assistance is required:            */
/*                                                                         */
/*   xprofile xprofile.e               - No syntax assistance              */
/*   xprofile xprofile.def xprofile.e  - Syntax assistance                 */
/*                                                                         */
/***************************************************************************/

key a-b     = Mark Block Extend
key a-l     = Mark Line Extend
key a-1     = Openfile
key a-f10   = Previous_File
key c-del   = EraseEOL
key c-enter = Cursor +1 0
key enter   = Input
key f2      = Save
key f4      = File
key f5      = Nop
key f6      = Nop
key f7      = Rename
key f8      = "CmdText EDIT "
key f10     = Next_File
key pgdn    = Forward
key pgup    = Backward

PFLine   = "F1=Help  2=Save  3=Quit  4=File                  7=Name  8=Edit  9=Undo  10=Next"
s-PFLine = "F1=Scrl  2=Scrl->  3=Scrl  4=Scrl  5=CenterLine         "
c-PFLine = "                           3=UpperMark  4=LowerMark                             "
a-PFLine = "                                                                         10=Prev"

colour alt_keywords    = Light Grey on Blue
colour browse_data     = Light Grey on Blue
colour command         = Light Grey on Brown
colour command_stack   = Light Grey on Brown
colour comment         = Light Grey on Blue
colour data            = Light Grey on Blue
colour filename        = Light Grey on Black
colour pfline          = Cyan on Black
colour highlight       = Light Grey on Blue
colour keywords        = Light Grey on Blue
colour mark            = Blue on Light Grey
colour message         = Light Red on Black
colour mod_filename    = Red on Black
colour quotes          = Light Grey on Blue
colour shadow_cursor   = Black on Brown
colour status          = Light Grey on Black
colour tofeof          = Light Grey on Blue

extension          = *
comment_formatting = NONE
alt_highlight_kw   = _RESET
highlight_keyword  = _RESET
