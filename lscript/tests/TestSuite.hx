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
    assertPass("a[0](12, 5)(0, 2)[10].may.lol[1]().cool()[0];");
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
      Assert.fail(e.details());
    }
    catch (e:ParserError)
    {
      Assert.fail(e.details());
    }
  }
}
