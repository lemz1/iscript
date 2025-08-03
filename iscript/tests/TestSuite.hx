package iscript.tests;

import iscript.Expr;
import iscript.Parser;
import iscript.Lexer;
import utest.Test;
import utest.Assert;

using iscript.Tools;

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
        var scriptedClass:ScriptedClass = context.createInstance('script.Math');
        var lol = (c:Context) -> {
          var oldBaseIndex:Int = c.stack.baseIndex;
          var oldLength:Int = c.stack.length;
          c.stack.push(5);
          c.stack.push(15);
          var r:Dynamic = scriptedClass.call(c, 'fun');
          c.stack.restore(oldBaseIndex, oldLength);
          return r;
        }
        var start = haxe.Timer.stamp();
        for (_ in 0...10000)
          lol(context);
        var end = haxe.Timer.stamp();
        trace(end - start);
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
