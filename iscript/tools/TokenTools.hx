package iscript.tools;

import iscript.Expr;

using iscript.Tools;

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
      case TKDoubleQuote:
        return '"';
      case TKSingleQuote:
        return '\'';
      case TKComma:
        return ',';
      case TKDot:
        return '.';
      case TKColon:
        return ':';
      case TKSemicolon:
        return ';';
      case TKDollar:
        return '$';
      case TKQuestion:
        return '?';
      case TKQuestionDot:
        return '?.';
      case TKArrow:
        return '->';
      case TKEqualsArrow:
        return '=>';
      case TKInt(value):
        return '${value}';
      case TKFloat(value):
        return '${value}';
      case TKString(value):
        return value;
      case TKIdent(name):
        return name;
      case TKOp(op):
        return op;
      case TKMeta(name):
        return '@${name}';
    }
  }
}
