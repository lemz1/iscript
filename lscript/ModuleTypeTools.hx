package lscript;

import lscript.Expr;

using lscript.Tools;

class ModuleTypeTools
{
  static final TAB:String = '  ';

  public static function toString(type:ModuleTypeDef):String
  {
    switch (type)
    {
      case MTPackage(pack):
        return 'package${pack.length > 0 ? ' ${pack.join('.')}' : ''};';

      case MTImport(path, star, name):
        return 'import ${path.join('.')}${star ? '.*' : ''}${name != null ? ' as ${name}' : ''}';

      case MTClass(type1):
        return
          'class ${type1.name}${type1.params.length > 0 ? '<${[for (p in type1.params) '${p.name}${p.constraints.length > 0 ? ':${[for (c in p.constraints) c.type.toString()].join(' & ')}' : ''}'].join(', ')}>' : ''}${type1.superClass != null ? ' extends ${type1.superClass.toString()}' : ''}${type1.interfaces.length > 0 ? ' implements ${[for (i in type1.interfaces) i.toString()].join(' implements ')}' : ''} {\n${applyTab([for (f in type1.members.concat(type1.statics)) '${fieldToString(f)};'].join('\n\n'))}\n}';

      case MTEnum(type1):
        return
          'enum ${type1.name}${type1.params.length > 0 ? '<${[for (p in type1.params) p.type.toString()].join(', ')}>' : ''} {\n${applyTab([for (f in type1.fields) '${f.name}${f.args.length > 0 ? '(${[for (a in f.args) '${a.opt ? '?' : ''}${a.name}:${a.type.type.toString()}'].join(', ')})' : ''};'].join('\n'))}\n}';

      case MTTypedef(name, params, type1):
        return 'typedef ${name}${params.length > 0 ? '<${[for (p in params) p.type.toString()].join(', ')}>' : ''} = ${type1.type.toString()}';
    }
  }

  static function fieldToString(field:ClassField):String
  {
    switch (field.type)
    {
      case CFVar(get, set, type, expr):
        return
          '${field.access.length > 0 ? '${[for (a in field.access) accessToString(a)].join(' ')} ' : ''}${!field.access.contains(AFinal) ? 'var ' : ''}${field.name}${(get != 'default' || set != 'default') ? '(${get}, ${set})' : ''}${type != null ? ':${type.type.toString()}' : ''}${expr != null ? ' = ${expr.expr.toString()}' : ''}';

      case CFFunction(args, expr, params, ret):
        return
          '${field.access.length > 0 ? '${[for (a in field.access) accessToString(a)].join(' ')} ' : ''}function ${field.name}${params.length > 0 ? '<${[for (p in params) '${p.name}${p.constraints.length > 0 ? ':${[for (c in p.constraints) c.type.toString()].join(' & ')}' : ''}'].join(', ')}>' : ''}(${[for (a in args) '${a.opt ? '?' : ''}${a.name}${a.type != null ? ':${a.type.type.toString()}' : ''}${a.expr != null ? ' = ${a.expr.expr.toString()}' : ''}'].join(', ')})${ret != null ? ':${ret.type.toString()}' : ''} ${expr.expr.toString()}';
    }
  }

  static function accessToString(access:Access):String
  {
    switch (access)
    {
      case APublic:
        return 'public';

      case APrivate:
        return 'private';

      case AStatic:
        return 'static';

      case AExtern:
        return 'extern';

      case AInline:
        return 'inline';

      case AMacro:
        return 'macro';

      case ADynamic:
        return 'dynamic';

      case AOverride:
        return 'override';

      case AFinal:
        return 'final';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
