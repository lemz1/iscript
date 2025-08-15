package iscript.tests;

import iscript.Compiler.ScriptedAction;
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
      public function new()
      {

      }

      public function add(a:Float, b:Float):Float
      {
        trace(a + b);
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
        var scriptedClass:ScriptedClass = context.createInstance('script.Math', []);
        var testCase:ScriptedAction = (context:Context) -> {
          var func:Dynamic = scriptedClass.get(context, 'add');
          var result:Dynamic = Reflect.callMethod(context.curProxy, func, [5, 15]);
          return result;
        }
        testCase(context);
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
