package iscript.tools;

import iscript.Expr;

using iscript.Tools;

class TypePathTools
{
  public static function toString(path:TypePath):String
  {
    return '${path.pack.concat([path.name]).join('.')}${path.params.length > 0 ? '<${[for (param in path.params) param.type.toString()].join(', ')}>' : ''}';
  }
}
