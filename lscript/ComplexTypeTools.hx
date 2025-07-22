package lscript;

import lscript.Expr;

using lscript.Tools;

class ComplexTypeTools
{
  inline static final TAB:String = '  ';

  public static function toString(type:ComplexType):String
  {
    switch (type.type)
    {
      case TPath(path):
        return path.toString();

      case TFunction(args, ret):
        return '(${[for (arg in args) arg.toString()].join(', ')}) -> ${ret.toString()}';

      case TAnonymous(fields):
        return '{\n${applyTab([for (field in fields) '${field.meta.has(':optional') ? '?' : ''}${field.name}:${field.type.toString()}'].join(',\n'))}\n}';

      case TParent(type):
        return '(${type.toString()})';

      case TOptional(type):
        return '?${type.toString()}';

      case TNamed(name, type):
        return '${name}:${type.toString()}';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
