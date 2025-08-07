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
      public function add(a:Float, b:Float):Float 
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
        var testCase:ScriptedAction = (context:Context) -> {
          var oldBaseIndex:Int = context.stack.baseIndex;
          var oldLength:Int = context.stack.length;
          context.stack.push(5);
          context.stack.push(15);
          var result:Dynamic = scriptedClass.get('add')(context);
          context.stack.restore(oldBaseIndex, oldLength);
          return result;
        }
        trace(testCase(context));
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
