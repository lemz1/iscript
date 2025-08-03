package iscript;

import iscript.Expr;

using iscript.Tools;
using StringTools;

class ExprTools
{
  inline static final TAB:String = '  ';

  public static function toString(expr:ExprDef):String
  {
    switch (expr)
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

      case EIdent(name):
        return name;

      case EField(expr1, field, isSafe):
        return '${expr1.expr.toString()}${isSafe ? '?.' : '.'}${field}';

      case EVars(vars):
        return
          'var ${[for (var1 in vars) '${var1.name}${var1.type != null ? ':${var1.type.type.toString()}' : ''}${var1.expr != null ?  ' = ${var1.expr.expr.toString()}' : ''}'].join(', ')}';

      case EBinop(op, expr1, expr2):
        return '${expr1.expr.toString()} ${op} ${expr2.expr.toString()}';

      case EUnop(op, postFix, expr1):
        return '${postFix ? '' : op}${expr1.expr.toString()}${postFix ? op : ''}';

      case EParent(expr1):
        return '(${expr1.expr.toString()})';

      case EArray(expr1, expr2):
        return '${expr1.expr.toString()}[${expr2.expr.toString()}]';

      case EArrayDecl(exprs):
        return '[${[for (expr1 in exprs) expr1.expr.toString()].join(', ')}]';

      case EObjectDecl(fields):
        return '{${fields.length > 0 ? '\n${applyTab([for (field in fields) '${field.name}: ${field.expr.expr.toString()}'].join(',\n'))}\n' : ''}}';

      case ECall(expr1, args):
        return '${expr1.expr.toString()}(${[for (arg in args) arg.expr.toString()].join(', ')})';

      case ENew(path, args):
        return 'new ${path.toString()}(${[for (arg in args) arg.expr.toString()].join(', ')})';

      case EFunction(args, expr1, name, ret):
        return
          'function${name != null ? ' ${name}' : ''}(${[for (arg in args) '${arg.opt ? '?' : ''}${arg.name}${arg.type != null ? ':${arg.type.type.toString()}' : ''}${arg.expr != null ? ' = ${arg.expr.expr.toString()}' : ''}'].join(', ')})${ret != null ? ':${ret.type.toString()}' : ''} ${expr1.expr.toString()}';

      case EBlock(exprs):
        return '{${exprs.length > 0 ? '\n${applyTab([for (expr1 in exprs) '${expr1.expr.toString()};'].join('\n'))}\n' : ''}}';

      case EFor(name, it, expr1):
        return 'for (${name} in ${it.expr.toString()}) ${expr1.expr.toString()}';

      case EIf(cond, expr1, expr2):
        return 'if (${cond.expr.toString()}) ${expr1.expr.toString()}${expr2 != null ? ' else ${expr2.expr.toString()}' : ''}';

      case EWhile(cond, expr1, doWhile):
        return '${doWhile ? 'do ${expr1.expr.toString()} while (${cond.expr.toString()})' : 'while (${cond.expr.toString()}) ${expr1.expr.toString()}'}';

      case ESwitch(expr1, cases, defaultExpr):
        return
          'switch (${expr1.expr.toString()}) {\n${applyTab([for (case1 in cases) 'case ${[for (value in case1.values) value.expr.toString()].join(' | ')}${case1.guard != null ? ' if (${case1.guard.expr.toString()})' : ''}:\n${case1.expr.expr.toString()}'].join('\n'))}${defaultExpr != null ? applyTab('${cases.length > 0 ? '\n' : ''}default:\n${defaultExpr.expr.toString()}') : ''}\n}';

      case ETry(expr1, catches):
        return
          'try ${expr1.expr.toString()} ${[for (c in catches) 'catch (${c.name}${c.type != null ? ':${c.type.type.toString()}' : ''}) ${c.expr.expr.toString()}'].join(' ')}';

      case EThrow(expr1):
        return 'throw ${expr1.expr.toString()}';

      case EReturn(expr1):
        return 'return${expr1 != null ? ' ${expr1.expr.toString()}' : ''}';

      case EBreak:
        return 'break';

      case EContinue:
        return 'continue';

      case ETernary(cond, eif, eelse):
        return '${cond.expr.toString()} ? ${eif.expr.toString()} : ${eelse.expr.toString()}';

      case ECheckType(expr1, type):
        return '${expr1.expr.toString()} : ${type.type.toString()}';

      case EMeta(name, args, expr1):
        return '@${name}${args.length > 0 ? '(${[for (arg in args) arg.expr.toString()].join(', ')})' : ''} ${expr1.expr.toString()}';
    }
  }

  static function applyTab(s:String):String
  {
    return [for (l in s.split('\n')) '${TAB}${l}'].join('\n');
  }
}
