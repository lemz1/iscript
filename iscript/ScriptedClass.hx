package iscript;

class ScriptedClass
{
  public var pack(default, null):Array<String>;
  public var name(default, null):String;

  var functions:Map<String, Context->Dynamic>;

  public function new(pack:Array<String>, name:String)
  {
    this.pack = pack;
    this.name = name;
    this.functions = new Map<String, Context->Dynamic>();
  }
}
