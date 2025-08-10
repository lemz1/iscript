package iscript;

@:allow(iscript.Compiler)
class Stack
{
  public var length(get, never):Int;

  public var baseIndex:Int;

  var stack:Array<Dynamic>;

  public function new()
  {
    this.baseIndex = 0;
    this.stack = [];
  }

  public function get(index:Int):Dynamic
  {
    return stack[baseIndex + index];
  }

  public function set(index:Int, value:Dynamic):Dynamic
  {
    return stack[baseIndex + index] = value;
  }

  public function push(value:Dynamic):Void
  {
    stack.push(value);
  }

  public function pop():Dynamic
  {
    return stack.pop();
  }

  public function restore(oldBaseIndex:Int, oldLength:Int):Void
  {
    if (stack.length < oldLength) throw 'Old stack length cannot be bigger than current stack length';
    stack.resize(oldLength);
    baseIndex = oldBaseIndex;
  }

  public function get_length():Int
  {
    return stack.length;
  }
}
