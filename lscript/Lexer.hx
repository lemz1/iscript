package lscript;

import lscript.Expr;

using StringTools;

class Lexer
{
  static final ESCAPE_SEQUENCES:Array<Int> = ['\\'.code, '\"'.code, '\''.code, 'n'.code, 'r'.code, 't'.code,];

  var pos:Int;
  var source:String;
  var origin:String;
  var curChar:Int;

  var inDoubleQuotes:Bool;

  var formattedStrings:Array<FormattedString>;
  var curFormattedString(get, never):Null<FormattedString>;

  function get_curFormattedString():Null<FormattedString>
  {
    return formattedStrings.length > 0 ? formattedStrings[formattedStrings.length - 1] : null;
  }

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
    this.inDoubleQuotes = false;
    this.formattedStrings = [];
  }

  /**
   * Returns the next token from the source code.
   * @throws LexerError if an invalid token is encountered.
   * @return The next token.
   */
  public function nextToken():Token
  {
    if (isEof()) return makeToken(TKEof, pos);

    if (curFormattedString == null)
    {
      while ((curChar >= '\t'.code && curChar <= '\r'.code) || (curChar == ' '.code))
      {
        nextChar();
        if (isEof()) return makeToken(TKEof, pos);
      }
    }

    var startPos:Int = pos;

    switch (curChar)
    {
      case c if (inDoubleQuotes && c != '"'.code):
        while (curChar != '"'.code)
          if (!escapeCharacter()) nextChar();
        return makeToken(TKString(source.substring(startPos, pos)), startPos);

      case c if (curFormattedString != null && !curFormattedString.inFormat && c != '\''.code):
        while (curChar != '\''.code)
        {
          if (escapeCharacter()) continue;

          if (curChar == '$'.code)
          {
            if (!curFormattedString.dollar)
            {
              curFormattedString.dollar = true;
              return makeToken(TKString(source.substring(startPos, pos)), startPos);
            }
            else
            {
              nextChar();
              if (curChar == '_'.code || (curChar >= 'a'.code && curChar <= 'z'.code) || (curChar >= 'A'.code && curChar <= 'Z'.code))
              {
                curFormattedString.inFormat = true;
                return makeToken(TKDollar, startPos);
              }
              else if (curChar == '{'.code)
              {
                curFormattedString.inFormat = true;
                curFormattedString.dollar = false;
                return makeToken(TKDollar, startPos);
              }
              else
              {
                curFormattedString.dollar = false;
                if (curChar == '\''.code)
                {
                  return makeToken(TKString('$'), startPos);
                }
                else
                {
                  if (curChar == '$'.code) startPos++;
                  nextChar();
                }
              }
            }
          }
          else
          {
            nextChar();
          }
        }
        return makeToken(TKString(source.substring(startPos, pos)), startPos);

      case '('.code:
        nextChar();
        return makeToken(TKPOpen, startPos);

      case ')'.code:
        nextChar();
        return makeToken(TKPClosed, startPos);

      case '['.code:
        nextChar();
        return makeToken(TKBkOpen, startPos);

      case ']'.code:
        nextChar();
        return makeToken(TKBkClosed, startPos);

      case '{'.code:
        if (curFormattedString != null) curFormattedString.braceCount++;
        nextChar();
        return makeToken(TKBrOpen, startPos);

      case '}'.code:
        if (curFormattedString != null)
        {
          curFormattedString.braceCount--;
          if (curFormattedString.braceCount == 0) curFormattedString.inFormat = false;
        }
        nextChar();
        return makeToken(TKBrClosed, startPos);

      case '"'.code:
        inDoubleQuotes = !inDoubleQuotes;
        nextChar();
        return makeToken(TKDoubleQuote, startPos);

      case '\''.code:
        if (curFormattedString == null || curFormattedString.inFormat)
        {
          formattedStrings.push({inFormat: false, dollar: false, braceCount: 0});
        }
        else
        {
          formattedStrings.pop();
        }
        nextChar();
        return makeToken(TKSingleQuote, startPos);

      case ','.code:
        nextChar();
        return makeToken(TKComma, startPos);

      // this is handled when checking for numeric literals
      // case '.'.code:
      //   nextChar();
      //   return TKDot;

      case ':'.code:
        nextChar();
        return makeToken(TKColon, startPos);

      case ';'.code:
        nextChar();
        return makeToken(TKSemicolon, startPos);

      case '$'.code:
        nextChar();
        return makeToken(TKDollar, startPos);

      case '?'.code:
        nextChar();
        if (curChar == '?'.code)
        {
          nextChar();
          if (curChar == '='.code)
          {
            nextChar();
            return makeToken(TKOp('??='), startPos);
          }
          else
          {
            return makeToken(TKOp('??'), startPos);
          }
        }
        else if (curChar == '.'.code)
        {
          nextChar();
          return makeToken(TKQuestionDot, startPos);
        }
        else
        {
          return makeToken(TKQuestion, startPos);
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

        return makeToken(TKMeta(source.substring(startPos + 1, pos)), startPos);

      // Numeric literals
      case c if ((c >= '0'.code && c <= '9'.code) || (c == '.'.code)):
        final firstChar:Int = curChar;
        var isFloat:Bool = firstChar == '.'.code;
        nextChar();

        if (firstChar == '.'.code && (curChar < '0'.code || curChar > '9'.code))
        {
          if (curChar == '.'.code)
          {
            nextChar();
            if (curChar == '.'.code)
            {
              nextChar();
              return makeToken(TKOp('...'), startPos);
            }
            else
            {
              error('Invalid operator: "${source.substring(startPos, pos)}"', startPos, pos);
            }
          }
          return makeToken(TKDot, startPos);
        }

        if (firstChar == '0'.code && (curChar == 'x'.code || curChar == 'X'.code))
        {
          nextChar();
          while ((curChar >= '0'.code && curChar <= '9'.code)
            || (curChar >= 'a'.code && curChar <= 'f'.code)
            || (curChar >= 'A'.code && curChar <= 'F'.code))
          {
            if ((pos - startPos) >= 10) error('Invalid hexadecimal integer: Cannot have more than 8 digits', startPos, pos);
            nextChar();
          }
          return makeToken(TKInt(source.substring(startPos, pos)), startPos);
        }

        while (curChar >= '0'.code && curChar <= '9'.code)
        {
          nextChar();
        }

        if (curChar == '.'.code)
        {
          isFloat = true;
          nextChar();

          if (curChar == '.'.code) // handle `...` operator
          {
            pos--;
            return makeToken(TKInt(source.substring(startPos, pos)), startPos);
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

        if (isFloat) return makeToken(TKFloat(source.substring(startPos, pos)), startPos);
        else
          return makeToken(TKInt(source.substring(startPos, pos)), startPos);

      // Identifiers
      case c if ((c >= 'a'.code && c <= 'z'.code) || (c >= 'A'.code && c <= 'Z'.code) || c == '_'.code):
        if (curFormattedString != null && curFormattedString.dollar)
        {
          curFormattedString.dollar = false;
          curFormattedString.inFormat = false;
        }
        nextChar();

        while ((curChar >= 'a'.code && curChar <= 'z'.code)
          || (curChar >= 'A'.code && curChar <= 'Z'.code)
          || (curChar >= '0'.code && curChar <= '9'.code)
          || curChar == '_'.code)
          nextChar();

        var ident:String = source.substring(startPos, pos);
        if (ident == 'is') return makeToken(TKOp(ident), startPos);
        else
          return makeToken(TKIdent(ident), startPos);

      // Operators
      case c
        if (c == '+'.code || c == '-'.code || c == '*'.code || c == '/'.code || c == '%'.code || c == '='.code || c == '>'.code || c == '<'.code
          || c == '&'.code || c == '|'.code || c == '^'.code):
        final firstChar:Int = curChar;
        nextChar();

        if (firstChar == '-'.code && curChar == '>'.code)
        {
          nextChar();
          return makeToken(TKArrow, startPos);
        }

        if (firstChar == '='.code && curChar == '>'.code)
        {
          nextChar();
          return makeToken(TKEqualsArrow, startPos);
        }

        if (firstChar == '/'.code && curChar == '/'.code)
        {
          nextChar();
          while (curChar != '\n'.code)
            nextChar();
          nextChar();
          return nextToken();
        }

        if (firstChar == '/'.code && curChar == '*'.code)
        {
          nextChar();
          while (true)
          {
            if (curChar == '*'.code)
            {
              nextChar();
              if (curChar == '/'.code)
              {
                nextChar();
                return nextToken();
              }
            }
            else
            {
              nextChar();
            }
          }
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

        return makeToken(TKOp(source.substring(startPos, pos)), startPos);

      case c if (c == '!'.code || c == '~'.code):
        nextChar();
        return makeToken(TKOp(String.fromCharCode(c)), startPos);

      default:
        throw 'Should not reach here: $curChar';
    }
  }

  function escapeCharacter():Bool
  {
    if (curChar == '\\'.code)
    {
      nextChar();
      if (curChar < '0'.code || curChar > '9'.code)
      {
        if (curChar == 'x'.code)
        {
          nextChar();
          for (i in 0...2)
          {
            if ((curChar >= '0'.code && curChar <= '9'.code)
              || (curChar >= 'a'.code || curChar <= 'f'.code)
              || (curChar >= 'A'.code || curChar <= 'F'.code)) nextChar();
            else
              error('Invalid escape sequence', pos - 2 - i, pos - 1);
          }
        }
        else if (curChar == 'u'.code)
        {
          nextChar();
          for (i in 0...4)
          {
            if (curChar >= '0'.code && curChar <= '9'.code) nextChar();
            else
              error('Invalid escape sequence', pos - 2 - i, pos - 1);
          }
        }
        else
        {
          if (!ESCAPE_SEQUENCES.contains(curChar)) error('Invalid escape sequence', pos - 1, pos);
          nextChar();
        }
      }
      else
      {
        error('Invalid escape sequence', pos - 2, pos);
      }
      return true;
    }
    return false;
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

  function makeToken(token:TokenDef, min:Int):Token
  {
    return {
      token: token,
      pos: makePos(min, token == TKEof ? pos : pos - 1)
    };
  }

  function makePos(min:Int, max:Int):Position
  {
    var line:Int = 0;
    for (i in 0...min + 1)
      if (source.charCodeAt(i) == '\n'.code) line++;
    return {
      min: min,
      max: max,
      line: line,
      origin: origin
    };
  }

  function error(message:String, min:Int, max:Int):LexerError
  {
    throw new LexerError(message, makePos(min, max), source);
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
      if (i < pos.min) squigglyOffset++;
      if (source.charAt(i) == '\n')
      {
        if (i < pos.min)
        {
          minLine++;
          squigglyOffset = 0;
          lineStart = i + 1;
        }
        if (i < pos.max) maxLine++;
      }
    }

    if (minLine != maxLine) return '${pos.origin}:${minLine}: lines ${minLine}-${maxLine} : ${message}';

    var minChar:Int = pos.min - lineStart + 1;
    var maxChar:Int = pos.max - lineStart + 1;
    var squigglyLength:Int = pos.max - pos.min;
    var squigglyLine:String = ''.rpad(' ', squigglyOffset).rpad('~', squigglyOffset + squigglyLength + 1);
    return '${pos.origin}:${minLine}: characters ${minChar}-${maxChar} : ${message}\n${source.split('\n')[minLine - 1]}\n${squigglyLine}';
  }
}

typedef FormattedString =
{
  inFormat:Bool,
  dollar:Bool,
  braceCount:Int,
};
