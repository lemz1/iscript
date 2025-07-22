package lscript;

import lscript.Expr;

using lscript.Tools;

class MetadataTools
{
  public static function has(meta:Array<Metadata>, name:String):Bool
  {
    for (m in meta)
      if (m.name == name) return true;
    return false;
  }

  public static function get(meta:Array<Metadata>, name:String):Null<Metadata>
  {
    for (m in meta)
      if (m.name == name) return m;
    return null;
  }
}
