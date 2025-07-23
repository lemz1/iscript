package lscript;

import lscript.Expr;

using StringTools;

class Lexer
{
  var pos:Int;
  var source:String;
  var origin:String;
  var curChar:Int;

  /**
   * @param source The source code to tokenize.
   * @param origin  The origin for error reporting, defaults to 'LScript'.
   * @throws String if source is null or empty. 
   */
  public function new(source:String, origin:String = 'LScript')
  {
    if (source == null) throw "Source cannot be null";

    this.pos = 0;
    this.source = source;
    this.origin = origin;
    this.curChar = source.fastCodeAt(pos);
  }

  /**
   * Returns the next token from the source code.
   * @throws LexerError if an invalid token is encountered.
   * @return The next token.
   */
  public function nextToken():Token
  {
    if (isEof()) return make(TKEof, pos);

    while ((curChar >= '\t'.code && curChar <= '\r'.code) || (curChar == ' '.code))
    {
      nextChar();
      if (isEof()) return make(TKEof, pos);
    }

    final startPos:Int = pos;

    switch (curChar)
    {
      case '('.code:
        nextChar();
        return make(TKPOpen, startPos);

      case ')'.code:
        nextChar();
        return make(TKPClosed, startPos);

      case '['.code:
        nextChar();
        return make(TKBkOpen, startPos);

      case ']'.code:
        nextChar();
        return make(TKBkClosed, startPos);

      case '{'.code:
        nextChar();
        return make(TKBrOpen, startPos);

      case '}'.code:
        nextChar();
        return make(TKBrClosed, startPos);

      case ','.code:
        nextChar();
        return make(TKComma, startPos);

      // this is handled when checking for numeric literals
      // case '.'.code:
      //   nextChar();
      //   return TKDot;

      case ':'.code:
        nextChar();
        return make(TKColon, startPos);

      case ';'.code:
        nextChar();
        return make(TKSemicolon, startPos);

      case '?'.code:
        nextChar();
        if (curChar == '?'.code)
        {
          nextChar();
          if (curChar == '='.code)
          {
            nextChar();
            return make(TKOp('??='), startPos);
          }
          else
          {
            return make(TKOp('??'), startPos);
          }
        }
        else if (curChar == '.'.code)
        {
          nextChar();
          return make(TKQuestionDot, startPos);
        }
        else
        {
          return make(TKQuestion, startPos);
        }

      case '@'.code:
        nextChar();

        if ((curChar >= 'a'.code && curChar <= 'z'.code)
          || (curChar >= 'A'.code && curChar <= 'Z'.code)
          || (curChar >= '0'.code && curChar <= '9'.code)
          || curChar == '_'.code
          || curChar == ':'.code) nextChar();

        while ((curChar >= 'a'.code && curChar <= 'z'.code)
          || (curChar >= 'A'.code && curChar <= 'Z'.code)
          || (curChar >= '0'.code && curChar <= '9'.code)
          || curChar == '_'.code)
          nextChar();

        return make(TKMeta(source.substring(startPos, pos)), startPos);

      // Numeric literals
      case c if ((c >= '0'.code && c <= '9'.code) || (c == '.'.code)):
        final firstChar:Int = curChar;
        var isFloat:Bool = firstChar == '.'.code;
        var isHex:Bool = false;
        nextChar();

        if (firstChar == '.'.code && (curChar < '0'.code || curChar > '9'.code))
        {
          if (curChar == '.'.code)
          {
            nextChar();
            if (curChar == '.'.code)
            {
              nextChar();
              return make(TKOp('...'), startPos);
            }
            else
            {
              error('Invalid operator: "${source.substring(startPos, pos)}"', startPos, pos);
            }
          }
          return make(TKDot, startPos);
        }

        if (firstChar == '0'.code && (curChar == 'x'.code || curChar == 'X'.code))
        {
          isHex = true;
          nextChar();
        }

        while (curChar >= '0'.code && curChar <= '9'.code)
        {
          if (isHex && (startPos - pos) >= 10) error('Invalid hexadecimal number: Cannot have more than 8 digits', startPos, pos);
          nextChar();
        }

        if (curChar == '.'.code)
        {
          if (isHex) error('Invalid hexadecimal number: Cannot have a decimal point in a hexadecimal literal', startPos, pos);
          isFloat = true;
          nextChar();

          if (curChar == '.'.code)
          {
            pos--;
            return make(TKInt(source.substring(startPos, pos)), startPos);
          }

          if (curChar != 'e'.code && curChar != 'E'.code)
          {
            if ((curChar >= 'a'.code && curChar <= 'z'.code)
              || (curChar >= 'A'.code && curChar <= 'Z'.code)
              || curChar == '_'.code) error('Invalid decimal notation: Expected a digit after decimal point but got "${String.fromCharCode(curChar)}"',
                startPos, pos);

            while (curChar >= '0'.code && curChar <= '9'.code)
            {
              nextChar();
            }
          }
        }

        if (curChar == 'e'.code || curChar == 'E'.code)
        {
          isFloat = true;
          nextChar();

          if (curChar == '+'.code || curChar == '-'.code)
          {
            nextChar();
          }

          if (curChar < '0'.code || curChar > '9'.code)
            error('Invalid scientific notation: Expected a digit after exponent but got "${String.fromCharCode(curChar)}"', startPos, pos);

          while (curChar >= '0'.code && curChar <= '9'.code)
          {
            nextChar();
          }
        }

        if (isFloat) return make(TKFloat(source.substring(startPos, pos)), startPos);
        else
          return make(TKInt(source.substring(startPos, pos)), startPos);

      // String literals
      case '"'.code | '\''.code:
        var quoteChar:Int = curChar;
        var isFormatted:Bool = curChar == '\''.code;
        nextChar();

        var isEscaped:Bool = false;
        while (curChar != quoteChar || isEscaped)
        {
          if (curChar == '\\'.code && !isEscaped) isEscaped = true;
          else
            isEscaped = false;
          nextChar();
        }
        nextChar();

        return make(TKString(source.substring(startPos + 1, pos - 1), isFormatted), startPos);

      // Identifiers
      case c if ((c >= 'a'.code && c <= 'z'.code) || (c >= 'A'.code && c <= 'Z'.code) || c == '_'.code):
        nextChar();

        while ((curChar >= 'a'.code && curChar <= 'z'.code)
          || (curChar >= 'A'.code && curChar <= 'Z'.code)
          || (curChar >= '0'.code && curChar <= '9'.code)
          || curChar == '_'.code)
          nextChar();

        var ident:String = source.substring(startPos, pos);
        if (ident == 'is') return make(TKOp(ident), startPos);
        else
          return make(TKIdent(ident), startPos);

      // Operators
      case c
        if (c == '+'.code || c == '-'.code || c == '*'.code || c == '/'.code || c == '%'.code || c == '='.code || c == '>'.code || c == '<'.code
          || c == '&'.code || c == '|'.code || c == '^'.code):
        final firstChar:Int = curChar;
        nextChar();

        if (firstChar == '-'.code && curChar == '>'.code)
        {
          nextChar();
          return make(TKArrow, startPos);
        }

        if (firstChar == '='.code && curChar == '>'.code)
        {
          nextChar();
          return make(TKEqualsArrow, startPos);
        }

        if (curChar == '='.code
          || (firstChar == '+'.code && curChar == '+'.code)
          || (firstChar == '-'.code && curChar == '-'.code)
          || (firstChar == '>'.code && curChar == '>'.code)
          || (firstChar == '<'.code && curChar == '<'.code)
          || (firstChar == '&'.code && curChar == '&'.code)
          || (firstChar == '|'.code && curChar == '|'.code))
        {
          var secondChar:Int = curChar;
          nextChar();

          if ((secondChar == '<'.code && curChar == '='.code)
            || (secondChar == '>'.code && curChar == '='.code)
            || (secondChar == '>'.code && curChar == '>'.code))
          {
            var thirdChar:Int = curChar;
            nextChar();
            if (thirdChar == '>'.code && curChar == '='.code) nextChar();
          }
        }

        return make(TKOp(source.substring(startPos, pos)), startPos);

      case c if (c == '!'.code || c == '~'.code):
        nextChar();
        return make(TKOp(String.fromCharCode(c)), startPos);
    }
    throw 'Should not reach here: $curChar';
  }

  function nextChar():Int
  {
    if (isEof()) throw 'End of file reached at position $pos';
    pos++;
    return curChar = source.fastCodeAt(pos) ?? 0;
  }

  function isEof():Bool
  {
    return curChar == 0 || source.length == 0;
  }

  function isSpace():Bool
  {
    return (curChar >= '\t'.code && curChar <= '\r'.code) || (curChar == ' '.code);
  }

  function make(token:TokenDef, min:Int):Token
  {
    return {
      token: token,
      pos:
        {
          min: min,
          max: token == TKEof ? pos : pos - 1,
          origin: origin
        }
    };
  }

  function error(message:String, startPos:Int, endPos:Int):LexerError
  {
    throw new LexerError(message,
      {
        min: startPos,
        max: endPos,
        origin: origin
      }, source);
  }
}

class LexerError extends haxe.Exception
{
  var pos:Position;
  var source:String;

  public function new(message:String, pos:Position, source:String)
  {
    super(message);
    this.pos = pos;
    this.source = source;
  }

  override public function toString():String
  {
    var squigglyOffset:Int = 0;
    var minLine:Int = 1;
    var maxLine:Int = 1;
    var lineStart:Int = 0;

    for (i in 0...source.length)
    {
      if (source.charAt(i) == '\n')
      {
        if (i < pos.min)
        {
          minLine++;
          lineStart = i + 1;
        }
        if (i < pos.max) maxLine++;
      }
      if (i < pos.min) squigglyOffset++;
    }

    if (minLine != maxLine) return '${pos.origin}:${minLine}: lines ${minLine}-${maxLine} : ${message}';

    final minChar:Int = pos.min - lineStart + 1;
    final maxChar:Int = pos.max - lineStart + 1;
    final squigglyLine:String = ''.rpad(' ', squigglyOffset) + '~';
    return '${pos.origin}:${minLine}: characters ${minChar}-${maxChar} : ${message}\n${source.split('\n')[minLine - 1]}\n${squigglyLine}';
  }
}
