/***************************************************************************/
/*                                                                         */
/* Compute a mathematical expression using the Interpret function, and     */
/* display the result as a message.  Useful as a quick calculator.         */
/*                                                                         */
/* Written by B. Thompson, November 4, 1993                                */
/*                                                                         */
/***************************************************************************/

  Parse Arg expression

  Interpret 'result =' expression
  'MSG' expression 'is' result

Exit
