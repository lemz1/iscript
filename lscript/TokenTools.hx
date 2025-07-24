package lscript;

import lscript.Expr;

using lscript.Tools;

class TokenTools
{
  public static function toString(token:TokenDef):String
  {
    switch (token)
    {
      case TKEof:
        return 'End of File';
      case TKPOpen:
        return '(';
      case TKPClosed:
        return ')';
      case TKBkOpen:
        return '[';
      case TKBkClosed:
        return ']';
      case TKBrOpen:
        return '{';
      case TKBrClosed:
        return '}';
      case TKComma:
        return ',';
      case TKDot:
        return '.';
      case TKColon:
        return ':';
      case TKSemicolon:
        return ';';
      case TKQuestion:
        return '?';
      case TKQuestionDot:
        return '?.';
      case TKArrow:
        return '->';
      case TKEqualsArrow:
        return '=>';
      case TKInt(value):
        return value;
      case TKFloat(value):
        return value;
      case TKString(value, doubleQuotes):
        return '${doubleQuotes ? '"' : "'"}${value}${doubleQuotes ? '"' : "'"}';
      case TKIdent(name):
        return name;
      case TKOp(op):
        return op;
      case TKMeta(name):
        return '@${name}';
      case TKFormattedString(tokens):
        return [for (token in tokens) '"${token.token.toString()}"'].join('+ ');
    }
  }
}
