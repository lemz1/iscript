package lscript;

import lscript.Expr;

using lscript.Tools;

class ComplexTypeTools
{
  inline static final TAB:String = '  ';

  public static function toString(type:ComplexTypeDef):String
  {
    switch (type)
    {
      case TPath(path):
        return path.toString();

      case TFunction(args, ret):
        return '(${[for (arg in args) arg.type.toString()].join(', ')}) -> ${ret.type.toString()}';

      case TAnonymous(fields):
        return '{\n${applyTab([for (field in fields) '${field.meta.has(':optional') ? '?' : ''}${field.name}:${field.type.type.toString()}'].join(',\n'))}\n}';

      case TParent(type1):
        return '(${type1.type.toString()})';

      case TOptional(type1):
        return '?${type1.type.toString()}';

      case TNamed(name, type1):
        return '${name}:${type1.type.toString()}';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
