package lscript;

import lscript.Expr;

using lscript.Tools;

class ExprTools
{
  inline static final TAB:String = '  ';

  public static function toString(expr:Expr):String
  {
    switch (expr.expr)
    {
      case EConst(constant):
        switch (constant)
        {
          case CNull:
            return 'null';

          case CBool(value):
            return value ? 'true' : 'false';

          case CInt(value):
            return '${value}';

          case CFloat(value):
            return '${value}';

          case CString(value):
            return '"${value}"';
        }

      case EPath(path):
        return path.toString();

      case EIdent(name):
        return name;

      case EField(expr1, field):
        return '${expr1.toString()}.${field}';

      case EVars(vars):
        return
          'var ${[for (var1 in vars) '${var1.name}${var1.type != null ? ':${var1.type.toString()}' : ''}${var1.expr != null ?  ' = ${var1.expr.toString()}' : ''}'].join(', ')}';

      case EBinop(op, expr1, expr2):
        return '${expr1.toString()} ${op} ${expr2.toString()}';

      case EUnop(op, postFix, expr1):
        return '${postFix ? '' : op}${expr1.toString()}${postFix ? op : ''}';

      case EParent(expr1):
        return '(${expr1.toString()})';

      case EArray(expr1, expr2):
        return '${expr1.toString()}[${expr2.toString()}]';

      case EArrayDecl(exprs):
        return '[${[for (expr1 in exprs) expr1.toString()].join(', ')}]';

      case EObjectDecl(fields):
        return '{${fields.length > 0 ? '\n${applyTab([for (field in fields) '${field.name}: ${field.expr.toString()}'].join(',\n'))}\n' : ''}}';

      case ECall(expr1, args):
        return '${expr1.toString()}(${[for (arg in args) arg.toString()].join(', ')})';

      case ENew(path, args):
        return 'new ${path.toString()}(${[for (arg in args) arg.toString()].join(', ')})';

      case EFunction(args, expr1, name, ret):
        return 'function${name != null ? ' ${name}' : ''}(${[for (arg in args) arg.toString()]})${ret != null ? ':${ret.toString()}' : ''} ${expr1.toString()}';

      case EBlock(exprs):
        return '{${exprs.length > 0 ? '\n${applyTab([for (expr1 in exprs) '${expr1.toString()};'].join('\n'))}\n' : ''}}';

      case EFor(name, it, expr1):
        return 'for (${name} in ${it.toString()}) ${expr1.toString()}';

      case EIf(cond, expr1, expr2):
        return 'if (${cond.toString()}) ${expr1.toString()}${expr2 != null ? ' else ${expr2.toString()}' : ''}';

      case EWhile(cond, expr1, doWhile):
        return '${doWhile ? 'do ${expr1.toString()} while (${cond.toString()})' : 'while (${cond.toString()}) ${expr1.toString()}'}';

      case ESwitch(expr1, cases, defaultExpr):
        return
          'switch (${expr1.toString()}) {\n${applyTab([for (case1 in cases) 'case ${[for (value in case1.values) value.toString()].join(' | ')}:\n${case1.expr.toString()}'].join('\n'))}${defaultExpr != null ? applyTab('${cases.length > 0 ? '\n' : ''}default:\n${defaultExpr.toString()}') : ''}\n}';

      case ETry(expr1, name, ecatch):
        return 'try ${expr1.toString()} catch (${name}) ${ecatch.toString()}';

      case EThrow(expr1):
        return 'throw ${expr1.toString()}';

      case EReturn(expr1):
        return 'return${expr1 != null ? ' ${expr1.toString()}' : ''}';

      case EBreak:
        return 'break';

      case EContinue:
        return 'continue';

      case ETernary(cond, eif, eelse):
        return '${cond.toString()} ? ${eif.toString()} : ${eelse.toString()}';

      case ECheckType(expr1, type):
        return '${expr1.toString()} : ${type.toString()}';

      case EMeta(name, args, expr1):
        return '@${name}${args.length > 0 ? '(${[for (arg in args) arg.toString()].join(', ')})' : ''}\n${expr1.toString()}';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
