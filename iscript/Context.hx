package iscript;

import iscript.ScriptedClass;
import haxe.ds.GenericStack;

@:allow(iscript.Compiler)
class Context
{
  var stack:Stack;
  var proxies:GenericStack<ScriptedClass>;
  var scriptedClassInfos:Map<String, ScriptedClassInfo>;

  var returnOut:Bool;
  var breakLoop:Bool;
  var continueLoop:Bool;
  var curProxy(get, never):Null<ScriptedClass>;

  public function new()
  {
    this.stack = new Stack();
    this.proxies = new GenericStack<ScriptedClass>();
    this.scriptedClassInfos = new Map<String, ScriptedClassInfo>();
    this.returnOut = false;
    this.breakLoop = false;
    this.continueLoop = false;
  }

  public function createInstance(path:String, args:Array<Dynamic>):ScriptedClass
  {
    return scriptedClassInfos.get(path).createInstance(this, args);
  }

  function get_curProxy():Null<ScriptedClass>
  {
    return proxies.first();
  }
}
