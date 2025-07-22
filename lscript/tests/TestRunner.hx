package lscript.tests;

using lscript.ExprTools;

class TestRunner
{
  public static function main():Void
  {
    var parser:Parser = new Parser();
    var a = 0...5;
    var expr:Expr = parser.parse('');
    trace(expr.toString());
  }
}
