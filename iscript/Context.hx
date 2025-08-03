package iscript;

@:allow(iscript.Compiler)
class Context
{
  var stack:Stack;

  var functions:Map<String, Map<String, Context->Dynamic>>;

  public function new()
  {
    this.stack = new Stack();
    this.functions = new Map<String, Map<String, Context->Dynamic>>();
  }
}
