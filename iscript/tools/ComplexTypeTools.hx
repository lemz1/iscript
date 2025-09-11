package iscript.tools;

import iscript.Expr;

using iscript.Tools;

class ComplexTypeTools
{
  inline static final TAB:String = '  ';

  public static function toString(type:ComplexTypeDef):String
  {
    switch (type)
    {
      case CTPath(path):
        return path.toString();

      case CTFunction(args, ret):
        return '(${[for (arg in args) arg.type.toString()].join(', ')}) -> ${ret.type.toString()}';

      case CTAnonymous(fields):
        return '{\n${applyTab([for (field in fields) '${field.meta.has(':optional') ? '?' : ''}${field.name}:${field.type.type.toString()}'].join(',\n'))}\n}';

      case CTParent(type1):
        return '(${type1.type.toString()})';

      case CTOptional(type1):
        return '?${type1.type.toString()}';

      case CTNamed(name, type1):
        return '${name}:${type1.type.toString()}';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
