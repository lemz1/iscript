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
    class Class 
    {
      public static final PI:Float = 3.1415926;

      public static function max<T:Arithmetic>(a:T, b:T):T 
      {
        return a > b ? a : b;  
      }

      public static function min<T:Arithmetic>(a:T, b:T):T 
      {
        return a < b ? a : b;  
      }
    }

    enum Enum 
    {
      F1;
      F2();
      F3(a:Float);
      F4(?a:Float);
      F5(?a:Float, b:Int);
    }
    ");
  }

  function assertPass(code:String):Void
  {
    try
    {
      var parser:Parser = new Parser();
      var types:Array<ModuleType> = parser.parse(code);
      var output:String = [for (t in types) t.type.toString()].join('\n\n');
      trace(output);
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
