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
    for (key => action in variables)
      this.variables.set(key, action != null ? action(this, context) : null);
  }

  public function get(field:String):Dynamic
  {
    return variables.get(field) ?? functions.get(field)?.bind(this);
  }

  public function set(field:String, value:Dynamic):Dynamic
  {
    variables.set(field, value);
    return value;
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

  public function getStatic(field:String):Dynamic
  {
    return staticVariables.get(field) ?? staticFunctions.get(field);
  }

  public function setStatic(field:String, value:Dynamic):Dynamic
  {
    staticVariables.set(field, value);
    return value;
  }
}
