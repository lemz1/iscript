package iscript;

import iscript.Compiler;

class ScriptedClass
{
  var pack:Array<String>;
  var name:String;

  var functions:Map<String, ClassInstanceScriptedAction>;
  var variables:Map<String, Dynamic>;

  public function new(context:Context, pack:Array<String>, name:String, functions:Map<String, ClassInstanceScriptedAction>,
      variables:Map<String, Null<ClassInstanceScriptedAction>>)
  {
    this.pack = pack;
    this.name = name;
    this.functions = functions;

    this.variables = new Map<String, Dynamic>();
    for (k => a in variables)
      this.variables.set(k, a != null ? a(this, context) : null);
  }

  public function get(context:Context, field:String):Dynamic
  {
    return variables.get(field);
  }

  public function set(context:Context, field:String, value:Dynamic):Dynamic
  {
    variables.set(field, value);
    return value;
  }

  public function getFunction(context:Context, field:String):Null<ScriptedAction>
  {
    return functions.get(field)?.bind(this);
  }

  // function arguments have to be pushed to the stack before calling this
  public function call(context:Context, field:String):Dynamic
  {
    return functions.get(field)(this, context);
  }
}

@:allow(iscript.Compiler)
class ScriptedClassInfo
{
  var pack:Array<String>;
  var name:String;

  var memberFunctions:Map<String, ClassInstanceScriptedAction>;
  var memberVariables:Map<String, Null<ClassInstanceScriptedAction>>;

  var staticFunctions:Map<String, ScriptedAction>;
  var staticVariables:Map<String, Dynamic>;

  public function new(pack:Array<String>, name:String)
  {
    this.pack = pack;
    this.name = name;
    this.memberFunctions = new Map<String, ClassInstanceScriptedAction>();
    this.memberVariables = new Map<String, Null<ClassInstanceScriptedAction>>();
    this.staticFunctions = new Map<String, ScriptedAction>();
    this.staticVariables = new Map<String, Dynamic>();
  }

  public function createInstance(context:Context):ScriptedClass
  {
    return new ScriptedClass(context, pack, name, memberFunctions, memberVariables);
  }
}
