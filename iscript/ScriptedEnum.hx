package iscript;

@:allow(iscript.Compiler)
class ScriptedEnum
{
  var pack:Array<String>;
  var name:String;

  var constr:String;
  var values:Array<Dynamic>;

  public function new(pack:Array<String>, name:String, constr:String, values:Array<Dynamic>)
  {
    this.pack = pack;
    this.name = name;
    this.constr = constr;
    this.values = values;
  }

  public function toString():String
  {
    return 'iscript.ScriptedEnum(${pack.join('.')}${pack.length > 0 ? '.' : ''}${name}.${constr}${values.length > 0 ? '(${values.join(', ')})' : ''})';
  }
}
