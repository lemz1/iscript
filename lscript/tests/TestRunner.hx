package lscript.tests;

class TestRunner
{
  public static function main():Void
  {
    var parser:Parser = new Parser();
    var expr:Expr = parser.parse('var a:{@:optional var cool:String;}');
    trace(expr);
  }
}
