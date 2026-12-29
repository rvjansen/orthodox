/***************************************************************************/
/*                                                                         */
/* Join current to previous if at beginning of line                        */
/* key backspc = macro back                                                */
/*                                                                         */
/* Written by B. Thompson, August 11, 1999                                 */
/*                                                                         */
/***************************************************************************/

  'extract /cursor/'
  If cursor.2 = 1
    Then Do
      'up 1'
      'cursor eol stay'
      'join'
    End                                                           /* End do*/
    Else 'backspace'
Exit
