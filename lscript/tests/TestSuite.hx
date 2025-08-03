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
    package script;

    class Math 
    {
      public function fun(a:Float, b:Float):Float 
      {
        return a + b;
      }
    }
    ");
  }

  function assertPass(code:String):Void
  {
    try
    {
      var parser:Parser = new Parser();
      var module:Module = parser.parse(code);
      var compiler:Compiler = new Compiler();
      var context:Context = compiler.compile([module]);
      @:privateAccess {
        var lol = (c:Context) -> {
          var oldBaseIndex:Int = c.stack.baseIndex;
          var oldLength:Int = c.stack.length;
          var fun = c.functions.get('script.Math').get('fun');
          c.stack.push(5);
          c.stack.push(15);
          var r:Dynamic = fun(c);
          c.stack.restore(oldBaseIndex, oldLength);
          return r;
        }
        trace(lol(context));
      }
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
