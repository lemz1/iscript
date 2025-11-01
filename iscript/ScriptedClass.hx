package iscript;

import iscript.Compiler;

@:allow(iscript.Compiler)
@:allow(iscript.ScriptedClassInfo)
class ScriptedClass
{
  var pack:Array<String>;
  var name:String;

  var functions:Map<String, ScriptedInstanceFunction>;
  var variables:Map<String, Dynamic>;

  var superClass:Null<Dynamic>;

  public function new(context:Context, args:Array<Dynamic>, pack:Array<String>, name:String, functions:Map<String, ScriptedInstanceFunction>,
      variables:Map<String, Null<ScriptedAction>>)
  {
    this.pack = pack;
    this.name = name;
    this.functions = functions;
    this.superClass = null;

    this.variables = new Map<String, Dynamic>();
    for (key => action in variables)
      this.variables.set(key, action != null ? action(context) : null);

    functions.get('new')(this, context, args);
  }

  public function get(context:Context, field:String):Null<Dynamic>
  {
    var member:Null<Dynamic> = variables.get(field);
    if (member != null) return member;

    var fun:Null<ScriptedInstanceFunction> = functions.get(field);
    if (fun != null) return Reflect.makeVarArgs(fun.bind(this, context));

    if (superClass != null) return Std.isOfType(superClass, ScriptedClass) ? superClass.get(context, field) : Reflect.getProperty(superClass, field);

    return null;
  }

  public function set(field:String, value:Dynamic):Dynamic
  {
    if (variables.exists(field)) variables.set(field, value);
    else if (superClass != null) Std.isOfType(superClass, ScriptedClass) ? superClass.set(field, value) : Reflect.setProperty(superClass, field, value);
    return value;
  }

  public function toString():String
  {
    return 'iscript.ScriptedClass(${pack.join('.')}${pack.length > 0 ? '.' : ''}${name})';
  }
}

@:allow(iscript.Compiler)
class ScriptedClassInfo
{
  var pack:Array<String>;
  var name:String;

  var memberFunctions:Map<String, ScriptedInstanceFunction>;
  var memberVariables:Map<String, Null<ScriptedAction>>;

  var staticFunctions:Map<String, ScriptedFunction>;
  var staticVariables:Map<String, Dynamic>;

  public function new(pack:Array<String>, name:String)
  {
    this.pack = pack;
    this.name = name;
    this.memberFunctions = new Map<String, ScriptedInstanceFunction>();
    this.memberVariables = new Map<String, Null<ScriptedAction>>();
    this.staticFunctions = new Map<String, ScriptedFunction>();
    this.staticVariables = new Map<String, Dynamic>();
  }

  public function createInstance(context:Context, args:Array<Dynamic>):Dynamic
  {
    var scriptedClass = new ScriptedClass(context, args, pack, name, memberFunctions, memberVariables);
    return (scriptedClass.superClass != null
      && Type.getClass(scriptedClass.superClass) != ScriptedClass) ? scriptedClass.superClass : scriptedClass;
  }

  public function getStatic(context:Context, field:String):Dynamic
  {
    return staticVariables.get(field) ?? Reflect.makeVarArgs(staticFunctions.get(field).bind(context));
  }

  public function setStatic(field:String, value:Dynamic):Dynamic
  {
    staticVariables.set(field, value);
    return value;
  }
}
