package iscript;

import iscript.Compiler;

class ScriptedClass
{
  var pack:Array<String>;
  var name:String;

  var functions:Map<String, ScriptedAction>;
  var variables:Map<String, Dynamic>;

  public function new(pack:Array<String>, name:String, functions:Map<String, ScriptedAction>, variables:Map<String, Dynamic>)
  {
    this.pack = pack;
    this.name = name;
    this.functions = functions;
    this.variables = variables;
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

  // function arguments have to be pushed to the stack before calling this
  public function call(context:Context, field:String):Dynamic
  {
    return functions.get(field)(context);
  }
}

@:allow(iscript.Compiler)
class ScriptedClassInfo
{
  var pack:Array<String>;
  var name:String;

  var memberFunctions:Map<String, ScriptedAction>;
  var memberVariables:Map<String, Null<ScriptedAction>>;

  var staticFunctions:Map<String, ScriptedAction>;
  var staticVariables:Map<String, Null<ScriptedAction>>;

  public function new(pack:Array<String>, name:String)
  {
    this.pack = pack;
    this.name = name;
    this.memberFunctions = new Map<String, ScriptedAction>();
    this.memberVariables = new Map<String, Null<ScriptedAction>>();
    this.staticFunctions = new Map<String, ScriptedAction>();
    this.staticVariables = new Map<String, Null<ScriptedAction>>();
  }

  public function createInstance(context:Context):ScriptedClass
  {
    var variables:Map<String, Dynamic> = new Map<String, Dynamic>();
    for (k => a in memberVariables)
      variables.set(k, a(context));
    return new ScriptedClass(pack, name, memberFunctions.copy(), memberVariables);
  }
}
