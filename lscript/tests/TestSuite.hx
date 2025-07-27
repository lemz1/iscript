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
    assertPass("
    class Hello extends my.god.Object<T> implements Hi implements Lol {
      public var a(default, set):Float = 5;

      function print<Lol:Int & Float, MyGod:Lol>(hello, world) @:privateAccess trace(hello, world);
    }

    enum Lol {
      E1;
      E2();
      E3(a:Float);
      E4(a:Float, b:String);
      E5(?a:Float, b:String, ?c:Int<A>);
    }
    ");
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
