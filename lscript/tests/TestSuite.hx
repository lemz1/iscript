package lscript.tests;

import lscript.Expr;
import lscript.Parser;
import lscript.Lexer;
import utest.Test;
import utest.Assert;

using lscript.Tools;

class TestSuite extends Test
{
  public function test():Void
  {
    assertPass('var a = [1, 2, 3, 4, 5, 6][5];');
  }

  function assertPass(code:String):Void
  {
    try
    {
      var parser:Parser = new Parser();
      var expr:Expr = parser.parse(code);
      trace(expr.expr.toString());
      Assert.pass();
    }
    catch (e:LexerError)
    {
      Assert.fail(e.toString());
    }
    catch (e:ParserError)
    {
      trace(e.details());
      Assert.fail(e.toString());
    }
  }
}
