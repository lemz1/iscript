package iscript.tools;

import iscript.Expr;

using iscript.Tools;

class MetadataTools
{
  public static function has(meta:Metadata, name:String):Bool
  {
    for (m in meta)
      if (m.name == name) return true;
    return false;
  }

  public static function get(meta:Metadata, name:String):Null<MetadataEntry>
  {
    for (m in meta)
      if (m.name == name) return m;
    return null;
  }
}
