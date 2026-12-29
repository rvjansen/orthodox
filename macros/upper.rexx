/* Uppercase the selection or current line */
options levelb
import rxfnsb
source = x2c(linein())
say c2x(translate(source))
