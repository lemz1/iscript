package iscript;

import iscript.ScriptedClass;
import haxe.ds.GenericStack;

@:allow(iscript.Compiler)
class Context
{
  var stack:Stack;
  var proxies:GenericStack<ScriptedClass>;
  var scriptedClassDecls:Map<String, ScriptedClassDecl>;

  var curProxy(get, never):Null<ScriptedClass>;

  public function new()
  {
    this.stack = new Stack();
    this.proxies = new GenericStack<ScriptedClass>();
    this.scriptedClassDecls = new Map<String, ScriptedClassDecl>();
  }

  public function createInstance(path:String):ScriptedClass
  {
    return scriptedClassDecls.get(path).createInstance(this);
  }

  function get_curProxy():Null<ScriptedClass>
  {
    return proxies.first();
  }
}
