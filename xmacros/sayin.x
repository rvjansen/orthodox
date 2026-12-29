/***************************************************************************/
/*                                                                         */
/* SAYIN.X                                                                 */
/*                                                                         */
/* Compute a mathematical expression using the Interpret function, and     */
/* insert the result into the current file.                                */
/*                                                                         */
/* Written by Blair Thompson, June 8, 1996                                 */
/*                                                                         */
/***************************************************************************/

  Parse Arg expression

  Interpret 'result =' expression
  'CURSOR DATA'
  'KEYIN' result
Exit
