package iscript;

import iscript.ScriptedClass;

@:allow(iscript.Compiler)
class Context
{
  var stack:Stack;

  var scriptedClassDecls:Map<String, ScriptedClassDecl>;

  public function new()
  {
    this.stack = new Stack();
    this.scriptedClassDecls = new Map<String, ScriptedClassDecl>();
  }

  public function createInstance(path:String):ScriptedClass
  {
    return scriptedClassDecls.get(path).createInstance(this);
  }
}
