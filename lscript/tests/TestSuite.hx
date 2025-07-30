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
      public static final PI:Float = 3.1415926;

      public static function max(a:Float, b:Float):Float 
      {
        return a > b ? a : b;  
      }

      public static function min(a:Float, b:Float):Float 
      {
        return a < b ? a : b;  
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
      var interpreter:Interpreter = compiler.compile([module]);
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
