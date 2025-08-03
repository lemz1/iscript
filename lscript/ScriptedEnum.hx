package lscript;

class ScriptedEnum
{
  public var pack(default, null):Array<String>;
  public var name(default, null):String;

  public function new(pack:Array<String>, name:String)
  {
    this.pack = pack;
    this.name = name;
  }
}
