package iscript;

import iscript.Expr;
import iscript.ScriptedClass;

using iscript.Tools;
using StringTools;

class Compiler
{
  var modules:Array<Module>;
  var scriptedTypes:Map<String, ModuleType>;

  var moduleImports:Map<Module, ModuleImport>;

  var stack:Array<String>;
  var baseIndex:Int;
  var canAccessInstanceFields:Bool;

  var traceInfo:{className:String, methodName:String};

  public function new()
  {
    this.modules = [];
    this.scriptedTypes = new Map<String, ModuleType>();
    this.moduleImports = new Map<Module, ModuleImport>();
    this.stack = [];
    this.baseIndex = 0;
    this.canAccessInstanceFields = false;
    this.traceInfo = {className: '', methodName: ''};
  }

  public function compile(modules:Array<Module>):Context
  {
    this.modules = modules;
    scriptedTypes.clear();
    moduleImports.clear();
    stack = [];
    baseIndex = 0;
    canAccessInstanceFields = false;
    traceInfo = {className: '', methodName: ''};

    registerScriptedTypes();
    validateModules();
    validateScriptedTypes();
    var context:Context = compileScriptedTypes();

    return context;
  }

  function compileScriptedTypes():Context
  {
    var context:Context = new Context();

    for (module in modules)
    {
      for (type in module.types)
      {
        switch (type.type)
        {
          case MTClass(cls):
            traceInfo.className = getClassPath(cls);
            var classInfo:ScriptedClassInfo = new ScriptedClassInfo(cls.pack, cls.name);

            for (field in cls.members.concat(cls.statics))
            {
              traceInfo.methodName = field.name;

              switch (field.type)
              {
                case CFVar(get, set, type, expr):
                  stack = [];
                  baseIndex = 0;
                  canAccessInstanceFields = false;

                  var action:Null<ScriptedAction> = expr != null ? generateAction(module, cls, expr) : null;
                  var initializeAction:Null<ScriptedAction> = null;
                  if (action != null)
                  {
                    initializeAction = (context) -> {
                      var oldBaseIndex:Int = context.stack.baseIndex;
                      var oldLength:Int = context.stack.length;
                      context.stack.baseIndex = context.stack.length;
                      var result:Dynamic = action(context);
                      context.stack.restore(oldBaseIndex, oldLength);
                      return result;
                    }
                  }

                  if (field.access.contains(AStatic))
                  {
                    classInfo.staticVariables.set(field.name, initializeAction != null ? initializeAction(context) : null);
                  }
                  else
                  {
                    classInfo.memberVariables.set(field.name, initializeAction);
                  }

                case CFFunction(args, expr, params, ret):
                  stack = [for (arg in args) arg.name];
                  baseIndex = 0;
                  canAccessInstanceFields = !field.access.contains(AStatic);

                  var action = generateAction(module, cls, expr);
                  var defaultArgIndices:Array<Int> = [];
                  var defaultArgActions:Array<Null<ScriptedAction>> = [];
                  for (i => arg in args)
                  {
                    if (arg.expr != null) defaultArgIndices.push(i);
                    defaultArgActions.push(arg.expr != null ? generateAction(module, cls, arg.expr) : null);
                  }
                  if (field.access.contains(AStatic))
                  {
                    var staticFunction:ScriptedFunction = (context, args) -> {
                      var oldBaseIndex:Int = context.stack.baseIndex;
                      var oldLength:Int = context.stack.length;
                      context.stack.baseIndex = context.stack.length;
                      for (i in defaultArgIndices)
                        args[i] ??= defaultArgActions[i](context);
                      for (arg in args)
                        context.stack.push(arg);
                      var result:Dynamic = action(context);
                      context.stack.restore(oldBaseIndex, oldLength);
                      return result;
                    }

                    classInfo.staticFunctions.set(field.name, staticFunction);
                  }
                  else
                  {
                    var instanceFunction:ScriptedInstanceFunction = (cls, context, args) -> {
                      context.proxies.add(cls);
                      var oldBaseIndex:Int = context.stack.baseIndex;
                      var oldLength:Int = context.stack.length;
                      context.stack.baseIndex = context.stack.length;
                      for (i in defaultArgIndices)
                        args[i] ??= defaultArgActions[i](context);
                      for (arg in args)
                        context.stack.push(arg);
                      var result:Dynamic = action(context);
                      context.stack.restore(oldBaseIndex, oldLength);
                      context.proxies.pop();
                      return result;
                    }

                    classInfo.memberFunctions.set(field.name, instanceFunction);
                  }
              }
            }

            context.scriptedClassInfos.set(getClassPath(cls), classInfo);

          default:
        }
      }
    }

    return context;
  }

  function generateAction(module:Module, cls:ClassType, expr:Expr):ScriptedAction
  {
    switch (expr.expr)
    {
      case EConst(constant):
        switch (constant)
        {
          case CNull:
            return (_) -> null;

          case CBool(value):
            return (_) -> value;

          case CInt(value):
            return (_) -> value;

          case CFloat(value):
            return (_) -> value;

          case CString(value):
            return (_) -> value;
        }

      case EIdent(_):
        return getFieldAction(expr, module, cls);

      case EField(_, _, _):
        return getFieldAction(expr, module, cls);

      case EVars(vars):
        var actions:Array<ScriptedAction> = [];
        for (var1 in vars)
        {
          stack.push(var1.name);
          actions.push(var1.expr != null ? generateAction(module, cls, var1.expr) : (_) -> null);
        }
        return (context) -> {
          for (action in actions)
            context.stack.push(action(context));
          return null;
        };

      case EBinop(op, expr1, expr2):
        if (op.endsWith('=') && op != '==' && op != '!=' && op != '<=' && op != '>=')
        {
          var action2:ScriptedAction = generateAction(module, cls, expr2);

          switch (expr1.expr)
          {
            case EIdent(_) | EField(_, _, _):
              if (op == '=') return setFieldAction(expr1, action2, module, cls);

              var fieldAction:ScriptedAction = getFieldAction(expr1, module, cls);
              switch (op)
              {
                case '+=': return setFieldAction(expr1, (context) -> fieldAction(context) + action2(context), module, cls);
                case '-=': return setFieldAction(expr1, (context) -> fieldAction(context) - action2(context), module, cls);
                case '*=': return setFieldAction(expr1, (context) -> fieldAction(context) * action2(context), module, cls);
                case '/=': return setFieldAction(expr1, (context) -> fieldAction(context) / action2(context), module, cls);
                case '&=': return setFieldAction(expr1, (context) -> fieldAction(context) & action2(context), module, cls);
                case '|=': return setFieldAction(expr1, (context) -> fieldAction(context) | action2(context), module, cls);
                case '^=': return setFieldAction(expr1, (context) -> fieldAction(context) ^ action2(context), module, cls);
                case '%=': return setFieldAction(expr1, (context) -> fieldAction(context) % action2(context), module, cls);
                case '??=': return setFieldAction(expr1, (context) -> fieldAction(context) ?? action2(context), module, cls);
                case '>>=': return setFieldAction(expr1, (context) -> fieldAction(context) >> action2(context), module, cls);
                case '<<=': return setFieldAction(expr1, (context) -> fieldAction(context) << action2(context), module, cls);
                case '>>>=': return setFieldAction(expr1, (context) -> fieldAction(context) >>> action2(context), module, cls);
                default: throw 'Unknown binop: ${op}';
              }

            default:
              return error('Expected a variable or field', expr1.pos, module);
          }
        }
        else
        {
          var action1:ScriptedAction = generateAction(module, cls, expr1);
          var action2:ScriptedAction = generateAction(module, cls, expr2);

          switch (op)
          {
            case '+': return (context) -> action1(context) + action2(context);
            case '-': return (context) -> action1(context) - action2(context);
            case '*': return (context) -> action1(context) * action2(context);
            case '/': return (context) -> action1(context) / action2(context);
            case '<': return (context) -> action1(context) < action2(context);
            case '>': return (context) -> action1(context) > action2(context);
            case '&': return (context) -> action1(context) & action2(context);
            case '|': return (context) -> action1(context) | action2(context);
            case '^': return (context) -> action1(context) ^ action2(context);
            case '%': return (context) -> action1(context) % action2(context);
            case '>=': return (context) -> action1(context) >= action2(context);
            case '<=': return (context) -> action1(context) <= action2(context);
            case '==': return (context) -> action1(context) == action2(context);
            case '!=': return (context) -> action1(context) != action2(context);
            case '&&': return (context) -> action1(context) && action2(context);
            case '||': return (context) -> action1(context) || action2(context);
            case '??': return (context) -> action1(context) ?? action2(context);
            case '<<': return (context) -> action1(context) << action2(context);
            case '>>': return (context) -> action1(context) >> action2(context);
            case '>>>': return (context) -> action1(context) >>> action2(context);
            case '...': return (context) -> action1(context)...action2(context);
            case 'is': return (context) -> Std.isOfType(action1(context), action2(context));
            default: throw 'Unknown binop: "${op}"';
          }
        }

      case EUnop(op, postfix, expr1):
        if (op == '++' || op == '--')
        {
          switch (expr1.expr)
          {
            case EIdent(_) | EField(_, _, _):
              var fieldAction:ScriptedAction = getFieldAction(expr1, module, cls);

              var valueAction:Dynamic->Dynamic = switch (op)
              {
                case '++': (value) -> value + 1;
                case '--': (value) -> value - 1;
                default: throw 'Unknown unop: ${op}';
              }

              var fieldSetAction:ScriptedAction = setFieldAction(expr1, (context) -> valueAction(fieldAction(context)), module, cls);

              if (postfix)
              {
                return (context) -> {
                  var value:Dynamic = fieldAction(context);
                  fieldSetAction(context);
                  return value;
                }
              }
              else
              {
                return fieldSetAction;
              }

            default:
              return error('Expected a variable or field', expr1.pos, module);
          }
        }
        else
        {
          var action1:ScriptedAction = generateAction(module, cls, expr1);
          switch (op)
          {
            case '-': return (context) -> -action1(context);
            case '~': return (context) -> ~action1(context);
            case '!': return (context) -> !action1(context);
            default: throw 'Unknown unop: ${op}';
          }
        }

      case EParent(expr1):
        return generateAction(module, cls, expr1);

      case EArray(expr1, expr2):
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        var action2:ScriptedAction = generateAction(module, cls, expr2);
        return (context) -> action1(context)[action2(context)];

      case EArrayDecl(exprs):
        var actions:Array<ScriptedAction> = [for (expr1 in exprs) generateAction(module, cls, expr1)];
        return (context) -> [for (action in actions) action(context)];

      case EObjectDecl(fields):
        var names:Array<String> = [];
        var actions:Array<ScriptedAction> = [];
        for (field in fields)
        {
          names.push(field.name);
          actions.push(generateAction(module, cls, field.expr));
        }
        return (context) -> {
          var object:Dynamic = {};
          for (i in 0...actions.length)
            Reflect.setField(object, names[i], actions[i](context));
          return object;
        }

      case ECall(expr1, args):
        var actionArgs:Array<ScriptedAction> = [for (arg in args) generateAction(module, cls, arg)];
        switch (expr1.expr)
        {
          case EIdent('super'):
            if (!canAccessInstanceFields) return error('Cannot access super here', expr.pos, module);
            if (cls.superClass == null) return error('Class does not have a super class', expr.pos, module);
            var path:String = getPath(cls.superClass.pack, cls.superClass.name);
            var superType:ResolvedType = resolveType(path, module);
            switch (superType)
            {
              case RTNativeClass(superClass):
                var superClass:Class<Dynamic> = Type.resolveClass('${Type.getClassName(superClass)}_ScriptImpl_');
                return (context) -> {
                  var args:Array<Dynamic> = [context.curProxy, context];
                  args = args.concat([for (action in actionArgs) action(context)]);
                  context.curProxy.superClass = Type.createInstance(superClass, args);
                  return null;
                }

              case RTScriptedType(type):
                switch (type.type)
                {
                  case MTClass(_):
                    return (context) -> {
                      var args:Array<Dynamic> = [for (action in actionArgs) action(context)];
                      context.curProxy.superClass = context.scriptedClassInfos.get(path).createInstance(context, args);
                      return null;
                    }

                  case MTTypedef(_):
                    return error('TODO', expr.pos, module);

                  default:
                    throw 'Should not happen';
                }

              default:
                throw 'Should not happen';
            }

          default:
            var action1:ScriptedAction = generateAction(module, cls, expr1);
            return (context) -> {
              var args:Array<Dynamic> = [for (action in actionArgs) action(context)];
              var result:Dynamic = Reflect.callMethod(context.curProxy, action1(context), args);
              if (context.breakLoop) context.breakLoop = false;
              else if (context.returnOut) context.returnOut = false;
              else if (context.continueLoop) context.continueLoop = false;
              return result;
            }
        }

      case ENew(path, args):
        var resolvedClass:Class<Dynamic> = Type.resolveClass(getPath(path.pack, path.name));
        var actionArgs:Array<ScriptedAction> = [for (arg in args) generateAction(module, cls, arg)];
        return (context) -> {
          var oldLength:Int = context.stack.length;
          for (action in actionArgs)
            context.stack.push(action(context));
          var result:Dynamic = Type.createInstance(resolvedClass, context.stack.stack.slice(oldLength, context.stack.length));
          context.stack.restore(context.stack.baseIndex, oldLength);
          return result;
        }

      case EFunction(args, expr1, name, ret):
        var oldStackBaseIndex:Int = baseIndex;
        var oldStackLength:Int = stack.length;
        baseIndex = stack.length;
        var defaultArgIndices:Array<Int> = [];
        var defaultArgActions:Array<Null<ScriptedAction>> = [];
        for (i => arg in args)
        {
          if (arg.expr != null) defaultArgIndices.push(i);
          defaultArgActions.push(arg.expr != null ? generateAction(module, cls, arg.expr) : null);
        }
        for (arg in args)
          stack.push(arg.name);
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        stack.resize(oldStackLength);
        baseIndex = oldStackBaseIndex;
        var closure:ScriptedInstanceFunction = (cls, context, args) -> {
          context.proxies.add(cls);
          var oldBaseIndex:Int = context.stack.baseIndex;
          var oldLength:Int = context.stack.length;
          context.stack.baseIndex = context.stack.length;
          for (i in defaultArgIndices)
            args[i] ??= defaultArgActions[i](context);
          for (arg in args)
            context.stack.push(arg);
          var result:Dynamic = action1(context);
          context.stack.restore(oldBaseIndex, oldLength);
          context.proxies.pop();
          return result;
        }
        if (name != null)
        {
          stack.push(name);
          return (context) -> {
            var boundClosure:Dynamic = Reflect.makeVarArgs(closure.bind(context.curProxy, context));
            context.stack.push(boundClosure);
            return boundClosure;
          }
        }
        else
        {
          return (context) -> Reflect.makeVarArgs(closure.bind(context.curProxy, context));
        }

      case EBlock(exprs):
        if (exprs.length == 0) return (_) -> null;
        var oldStackLength:Int = stack.length;
        var actions:Array<ScriptedAction> = [];
        for (expr1 in exprs)
          actions.push(generateAction(module, cls, expr1));
        stack.resize(oldStackLength);
        return (context) -> {
          var oldBaseIndex:Int = context.stack.baseIndex;
          var oldLength:Int = context.stack.length;
          for (i in 0...actions.length - 1)
          {
            var result:Dynamic = actions[i](context);
            if (context.breakLoop || context.continueLoop || context.returnOut)
            {
              context.stack.restore(oldBaseIndex, oldLength);
              return context.returnOut ? result : null;
            }
          }
          var result:Dynamic = actions[actions.length - 1](context);
          context.stack.restore(oldBaseIndex, oldLength);
          return result;
        }

      case EFor(name, it, expr1):
        stack.push(name);
        var actionIt:ScriptedAction = generateAction(module, cls, it);
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        stack.pop();
        return (context) -> {
          context.stack.push(null);
          var iterator:Dynamic = actionIt(context);
          if (iterator.iterator != null) iterator = iterator.iterator();
          for (value in (iterator : Iterator<Dynamic>))
          {
            var oldLength:Int = context.stack.length;
            context.stack.set(context.stack.length - 1, value);
            action1(context);
            context.stack.restore(context.stack.baseIndex, oldLength);
            if (context.breakLoop)
            {
              context.breakLoop = false;
              break;
            }
            else if (context.returnOut)
            {
              context.returnOut = false;
              break;
            }
            else if (context.continueLoop)
            {
              context.continueLoop = false;
              continue;
            }
          }
          context.stack.pop();
          return null;
        }

      case EIf(cond, expr1, expr2):
        var actionCond:ScriptedAction = generateAction(module, cls, cond);
        var oldStackLength:Int = stack.length;
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        stack.resize(oldStackLength);
        if (expr2 != null)
        {
          var action2:Null<ScriptedAction> = generateAction(module, cls, expr2);
          stack.resize(oldStackLength);
          return (context) -> {
            var oldLength:Int = context.stack.length;
            var result:Dynamic = null;
            if (actionCond(context)) result = action1(context)
            else
              result = action2(context);
            context.stack.restore(context.stack.baseIndex, oldLength);
            return result;
          }
        }
        else
        {
          return (context) -> {
            var oldLength:Int = context.stack.length;
            var result:Dynamic = null;
            if (actionCond(context)) result = action1(context);
            context.stack.restore(context.stack.baseIndex, oldLength);
            return result;
          }
        }

      case EWhile(cond, expr1, doWhile):
        var actionCond:ScriptedAction = generateAction(module, cls, cond);
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        if (doWhile)
        {
          return (context) -> {
            do
            {
              var oldLength:Int = context.stack.length;
              action1(context);
              context.stack.restore(context.stack.baseIndex, oldLength);
              if (context.breakLoop)
              {
                context.breakLoop = false;
                return null;
              }
              else if (context.returnOut)
              {
                context.returnOut = false;
                return null;
              }
              else if (context.continueLoop)
              {
                context.continueLoop = false;
                continue;
              }
            }
            while (actionCond(context));
            return null;
          }
        }
        else
        {
          return (context) -> {
            while (actionCond(context))
            {
              var oldLength:Int = context.stack.length;
              action1(context);
              context.stack.restore(context.stack.baseIndex, oldLength);
              if (context.breakLoop)
              {
                context.breakLoop = false;
                return null;
              }
              else if (context.returnOut)
              {
                context.returnOut = false;
                return null;
              }
              else if (context.continueLoop)
              {
                context.continueLoop = false;
                continue;
              }
            }
            return null;
          }
        }

      case ESwitch(expr1, cases, defaultExpr):
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        var caseActions:Array<ScriptedAction> = [];
        var caseChecks:Array<Context->Dynamic->Bool> = [];
        var caseActions:Array<ScriptedAction> = [];
        for (case1 in cases)
        {
          for (value in case1.values)
          {
            switch (value.expr)
            {
              case EIdent(name):
                return error('TODO', value.pos, module);

              case EField(expr1, field, _):
                var constr:String = field;
                var path:Null<String> = getTypePath(expr1);
                if (path == null) return error('Expected a type path', expr1.pos, module);
                var type:ResolvedType = resolveType(path, module);

                var guardAction:ScriptedAction = case1.guard != null ? generateAction(module, cls, case1.guard) : (_) -> true;

                switch (type)
                {
                  case RTNativeEnum(enm):
                    caseChecks.push((context, value) -> {
                      if (Type.getEnumName(Type.getEnum(value)) != Type.getEnumName(enm)) return false;
                      if (Type.enumConstructor(value) != constr) return false;
                      return true;
                    });

                  case RTScriptedType(scriptedType):
                    switch (scriptedType.type)
                    {
                      case MTEnum(enm):
                        var pack:Array<String> = enm.pack;
                        var name:String = enm.name;
                        caseChecks.push((context, value:ScriptedEnum) -> {
                          if (value.pack.length != pack.length) return false;
                          for (i in 0...pack.length)
                            if (value.pack[i] != pack[i]) return false;
                          if (value.name != name) return false;
                          if (value.constr != constr) return false;
                          if (!guardAction(context)) return false;
                          return true;
                        });

                      default:
                        throw 'Should not happen';
                    }

                  default:
                    throw 'Should not happen';
                }

                caseActions.push(generateAction(module, cls, case1.expr));

              case ECall(expr1, args):
                var constr:String = switch (expr1.expr)
                {
                  case EIdent(name):
                    expr1 = null;
                    name;

                  case EField(expr2, field, _):
                    expr1 = expr2;
                    field;

                  default:
                    throw 'Should not happen';
                }
                var path:Null<String> = getTypePath(expr1);
                if (path == null) return error('Expected a type path', expr1.pos, module);
                var type:ResolvedType = resolveType(path, module);

                var oldStackLength:Int = stack.length;
                var enumChecks:Array<EnumCheck> = [];
                for (arg in args)
                {
                  switch (arg.expr)
                  {
                    case EIdent(name):
                      if (name == '_')
                      {
                        enumChecks.push(ECNone);
                      }
                      else
                      {
                        enumChecks.push(ECIdent);
                        stack.push(name);
                      }

                    default:
                      enumChecks.push(ECAction(generateAction(module, cls, arg)));
                  }
                }
                var guardAction:ScriptedAction = case1.guard != null ? generateAction(module, cls, case1.guard) : (_) -> true;
                caseActions.push(generateAction(module, cls, case1.expr));
                stack.resize(oldStackLength);

                switch (type)
                {
                  case RTNativeEnum(enm):
                    caseChecks.push((context, value) -> {
                      if (Type.getEnumName(Type.getEnum(value)) != Type.getEnumName(enm)) return false;
                      if (Type.enumConstructor(value) != constr) return false;
                      var params:Array<Dynamic> = Type.enumParameters(value);
                      if (params.length != enumChecks.length) return false;
                      for (i in 0...params.length)
                      {
                        switch (enumChecks[i])
                        {
                          case ECNone:

                          case ECIdent:
                            context.stack.push(params[i]);

                          case ECAction(action):
                            if (params[i] != action(context)) return false;
                        }
                      }
                      return true;
                    });

                  case RTScriptedType(scriptedType):
                    switch (scriptedType.type)
                    {
                      case MTEnum(enm):
                        var pack:Array<String> = enm.pack;
                        var name:String = enm.name;
                        caseChecks.push((context, value:ScriptedEnum) -> {
                          if (value.pack.length != pack.length) return false;
                          for (i in 0...pack.length)
                            if (value.pack[i] != pack[i]) return false;
                          if (value.name != name) return false;
                          if (value.constr != constr) return false;
                          if (value.values.length != enumChecks.length) return false;
                          for (i in 0...value.values.length)
                          {
                            switch (enumChecks[i])
                            {
                              case ECNone:

                              case ECIdent:
                                context.stack.push(value.values[i]);

                              case ECAction(action):
                                if (value.values[i] != action(context)) return false;
                            }
                          }
                          if (!guardAction(context)) return false;
                          return true;
                        });

                      default:
                        throw 'Should not happen';
                    }

                  default:
                    throw 'Should not happen';
                }

              default:
                throw 'Should not happen';
            }
          }
        }

        if (defaultExpr != null)
        {
          var defaultAction:ScriptedAction = generateAction(module, cls, defaultExpr);
          return (context) -> {
            var value:Dynamic = action1(context);
            for (i in 0...caseActions.length)
              if (caseChecks[i](context, value)) return caseActions[i](context);
            return defaultAction(context);
          }
        }
        else
        {
          return (context) -> {
            var value:Dynamic = action1(context);
            for (i in 0...caseActions.length)
              if (caseChecks[i](context, value)) return caseActions[i](context);
            return null;
          }
        }

      case ETry(expr1, name, catchExpr, type):
        var oldStackLength:Int = stack.length;
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        stack.resize(oldStackLength);
        stack.push(name);
        var actionCatch:ScriptedAction = generateAction(module, cls, catchExpr);
        stack.pop();
        return (context) -> {
          try
          {
            return action1(context);
          }
          catch (e:Dynamic)
          {
            context.stack.push(e);
            var result:Dynamic = actionCatch(context);
            context.stack.pop();
            return result;
          }
        }

      case EThrow(expr1):
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        return (context) -> throw action1(context);

      case EReturn(expr1):
        if (expr1 == null) return (context) -> {
          context.returnOut = true;
          return null;
        }
        var action:ScriptedAction = generateAction(module, cls, expr1);
        return (context) -> {
          var r = action(context);
          context.returnOut = true;
          return r;
        }

      case EBreak:
        return (context) -> {
          context.breakLoop = true;
          return null;
        }

      case EContinue:
        return (context) -> {
          context.continueLoop = true;
          return null;
        }

      case ETernary(cond, eif, eelse):
        var actionCond:ScriptedAction = generateAction(module, cls, cond);
        var actionEIf:ScriptedAction = generateAction(module, cls, eif);
        var actionEElse:ScriptedAction = generateAction(module, cls, eelse);
        return (context) -> actionCond(context) ? actionEIf(context) : actionEElse(context);

      case ECheckType(expr1, type):
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        return (context) -> action1(context);

      case EMeta(name, args, expr1):
        var action1:ScriptedAction = generateAction(module, cls, expr1);
        return (context) -> action1(context);
    }
  }

  function validateScriptedTypes():Void
  {
    for (module in modules)
    {
      for (type in module.types)
      {
        switch (type.type)
        {
          case MTImport(_, _, _):
            error('TODO', type.pos, module);

          case MTClass(cls):
            if (cls.superClass != null)
            {
              var path:String = getPath(cls.superClass.pack, cls.superClass.name);
              var superType:Null<ResolvedType> = resolveType(path, module);
              if (superType == null) error('Could not resolve super class ${path}', type.pos, module);
              switch (superType)
              {
                case RTNativeEnum(_):
                  error('Cannot extend enum', type.pos, module);

                case RTScriptedType(scriptedType):
                  switch (scriptedType.type)
                  {
                    case MTEnum(_):
                      error('Cannot extend enum', type.pos, module);

                    case MTTypedef(def):
                      error('TODO', type.pos, module);

                    default:
                  }

                default:
              }
            }

            for (intface in cls.interfaces)
            {
              var path:String = getPath(intface.pack, intface.name);
              if (resolveType(path, module) == null) error('Could not resolve interface ${path}', type.pos, module);
            }

          case MTTypedef(def):
            ensureTypeExists(def.type, module);

          default:
        }
      }
    }
  }

  function ensureTypeExists(type:ComplexType, module:Module):Void
  {
    switch (type.type)
    {
      case CTPath(path):
        if (resolveType(getPath(path.pack, path.name), module) == null) error('Could not resolve type ${type.type.toString()}', type.pos, module);

      case CTFunction(args, ret):
        for (arg in args)
          ensureTypeExists(arg, module);
        ensureTypeExists(ret, module);

      case CTAnonymous(fields):
        for (field in fields)
          ensureTypeExists(field.type, module);

      case CTParent(type1):
        ensureTypeExists(type1, module);

      case CTOptional(type1):
        ensureTypeExists(type1, module);

      case CTNamed(_, type1):
        ensureTypeExists(type1, module);
    }
  }

  function validateModules():Void
  {
    for (module in modules)
    {
      var imports:ModuleImport =
        {
          imports: new Map<String, String>(),
          starImports: []
        };
      var canHavePackage:Bool = true;
      var gotPackage:Bool = false;

      for (type in module.types)
      {
        switch (type.type)
        {
          case MTPackage(pack):
            if (!canHavePackage) error('Package must be at the top of the module', type.pos, module);
            if (gotPackage) error('Can only have one package in a module', type.pos, module);
            gotPackage = true;
            for (i in 0...pack.length)
              imports.starImports.push(pack.slice(0, i + 1).join('.'));

          case MTImport(path, star, name):
            if (star)
            {
              imports.starImports.push(path.join('.'));
              return;
            }
            var name:String = name ?? path[path.length - 1];
            if (imports.imports.exists(name)) error('Import with the name ${name} already exists', type.pos, module);
            if (scriptedTypes.exists(name)) error('A type with the name ${name} already exists', type.pos, module);
            var dottedPath:String = path.join('.');
            var resolvedType:Null<Dynamic> = resolveType(dottedPath, module);
            if (resolvedType == null) error('Could not resolve type ${dottedPath}', type.pos, module);
            imports.imports.set(name, dottedPath);

          default:
        }

        canHavePackage = false;
      }

      moduleImports.set(module, imports);
    }
  }

  function registerScriptedTypes():Void
  {
    for (module in modules)
    {
      for (type in module.types)
      {
        switch (type.type)
        {
          case MTClass(cls):
            var path:String = getClassPath(cls);
            if (resolveType(path, module) != null) error('Redefinition of type ${path}', type.pos, module);
            scriptedTypes.set(path, type);

          case MTEnum(enm):
            var path:String = getEnumPath(enm);
            if (resolveType(path, module) != null) error('Redefinition of type ${path}', type.pos, module);
            scriptedTypes.set(path, type);

          case MTTypedef(def):
            var path:String = getTypedefPath(def);
            if (resolveType(path, module) != null) error('Redefinition of type ${path}', type.pos, module);
            scriptedTypes.set(path, type);

          default:
        }
      }
    }
  }

  function resolveType(path:String, module:Module):Null<ResolvedType>
  {
    var type:Null<Enum<Dynamic>> = Type.resolveEnum(path);
    if (type != null) return RTNativeEnum(type);
    var type:Null<Class<Dynamic>> = Type.resolveClass(path) ?? MacroData.abstracts.get(path);
    if (type != null) return RTNativeClass(type);
    var type:Null<ModuleType> = scriptedTypes.get(path);
    if (type != null) return RTScriptedType(type);

    if (path.split('.').length == 1)
    {
      var importedPath:Null<String> = moduleImports.get(module).imports.get(path);
      if (importedPath != null)
      {
        var type:Null<Enum<Dynamic>> = Type.resolveEnum(importedPath);
        if (type != null) return RTNativeEnum(type);
        var type:Null<Class<Dynamic>> = Type.resolveClass(importedPath) ?? MacroData.abstracts.get(importedPath);
        if (type != null) return RTNativeClass(type);
        var type:Null<ModuleType> = scriptedTypes.get(importedPath);
        if (type != null) return RTScriptedType(type);
      }

      for (starPack in moduleImports.get(module).starImports)
      {
        var starPath:String = '${starPack}.${path}';
        var type:Null<Enum<Dynamic>> = Type.resolveEnum(starPath);
        if (type != null) return RTNativeEnum(type);
        var type:Null<Class<Dynamic>> = Type.resolveClass(starPath) ?? MacroData.abstracts.get(starPath);
        if (type != null) return RTNativeClass(type);
        var type:Null<ModuleType> = scriptedTypes.get(starPath);
        if (type != null) return RTScriptedType(type);
      }
    }

    return null;
  }

  function getTypePath(expr:Expr):Null<String>
  {
    var pack:Array<String> = [];
    while (expr != null)
    {
      switch (expr.expr)
      {
        case EIdent(name):
          pack.insert(0, name);
          expr = null;

        case EField(expr1, field, _):
          pack.insert(0, field);
          expr = expr1;

        default:
          return null;
      }
    }
    var name:String = pack.pop();
    return getPath(pack, name);
  }

  function getFieldAction(expr:Expr, module:Module, cls:ClassType):ScriptedAction
  {
    switch (expr.expr)
    {
      case EIdent(name):
        switch (name)
        {
          case 'this':
            if (!canAccessInstanceFields) return error('Cannot access this here', expr.pos, module);
            return (context) -> context.curProxy;

          case 'super':
            if (!canAccessInstanceFields) return error('Cannot access super here', expr.pos, module);
            if (cls.superClass == null) return error('Class does not have a super class', expr.pos, module);
            return (context) -> context.curProxy.superClass;

          case 'trace':
            var infos:haxe.PosInfos = getPosInfos(module, expr);
            return (_) -> Reflect.makeVarArgs((args) -> {
              var v:Dynamic = args.shift();
              infos.customParams = args.length > 0 ? args : null;
              return haxe.Log.trace(v, infos);
            });

          default:
            var index:Int = stack.lastIndexOf(name);
            if (index < baseIndex)
            {
              if (classHasField(cls, module, name, false))
              {
                if (!canAccessInstanceFields) return error('Cannot access instance field ${name} here', expr.pos, module);
                return (context) -> context.curProxy.get(context, name);
              }
              else if (classHasField(cls, module, name, true))
              {
                var path:String = getClassPath(cls);
                return (context) -> context.scriptedClassInfos.get(path).getStatic(context, name);
              }
              if (index == -1)
              {
                return error('Unknown identifier ${name}', expr.pos, module);
              }
              else
              {
                return error('Cannot access ${name} here', expr.pos, module);
              }
            }
            index -= baseIndex;
            return (context) -> context.stack.get(index);
        }

      case EField(expr1, field, isSafe):
        var path:Null<String> = getTypePath(expr1);
        if (path != null)
        {
          var type:Null<ResolvedType> = resolveType(path, module);
          if (type != null)
          {
            switch (type)
            {
              case RTNativeClass(cls1):
                if (Reflect.hasField(cls1, field))
                {
                  return (context) -> Reflect.field(cls1, field);
                }
                else
                {
                  return error('Class ${path} does not have static field ${field}: ${Type.getClassFields(cls1)}', expr.pos, module);
                }

              case RTNativeEnum(enm):
                if (Reflect.hasField(enm, field))
                {
                  return (context) -> Reflect.field(enm, field);
                }
                else
                {
                  return error('Enum ${path} does not have field ${field}', expr.pos, module);
                }

              case RTScriptedType(scriptedType):
                switch (scriptedType.type)
                {
                  case MTClass(cls1):
                    if (classHasField(cls1, module, field, true))
                    {
                      var classPath:String = getClassPath(cls1);
                      return (context) -> context.scriptedClassInfos.get(classPath).getStatic(context, field);
                    }
                    else
                    {
                      return error('Scripted class ${path} does not have static field ${field}', expr.pos, module);
                    }

                  case MTEnum(enm):
                    for (enumField in enm.fields)
                    {
                      if (enumField.name == field)
                      {
                        var pack:Array<String> = enm.pack;
                        var name:String = enm.name;
                        if (enumField.args.length == 0)
                        {
                          return (context) -> new ScriptedEnum(pack, name, field, []);
                        }
                        else
                        {
                          var enumConstructor = Reflect.makeVarArgs((args:Array<Dynamic>) -> new ScriptedEnum(pack, name, field, args));
                          return (context) -> enumConstructor;
                        }
                      }
                    }
                    return error('Scripted enum ${path} does not have field ${field}', expr.pos, module);

                  case MTTypedef(_):
                    return error('Typedefs do not have fields', expr.pos, module);

                  default:
                    throw 'Should not happen';
                }

              default:
                return error('Type ${path} is not a class or enum', expr.pos, module);
            }
          }
        }

        switch (expr1.expr)
        {
          case EIdent('super'):
            if (!canAccessInstanceFields) return error('Cannot access super here', expr.pos, module);
            if (cls.superClass == null) return error('Class does not have a super class', expr.pos, module);
            var path:String = getPath(cls.superClass.pack, cls.superClass.name);
            var superType:ResolvedType = resolveType(path, module);
            switch (superType)
            {
              case RTNativeClass(_):
                var field:String = '__super_${field}';
                return (context) -> {
                  var object:Dynamic = context.curProxy.superClass;
                  if (object == null)
                  {
                    if (isSafe) return null;
                    else
                      throw error('Super class has not been initialized yet', expr1.pos, module);
                  }
                  return Reflect.getProperty(object, field);
                }

              default:
                return (context) -> {
                  var object:Dynamic = context.curProxy.superClass;
                  if (object == null)
                  {
                    if (isSafe) return null;
                    else
                      throw error('Super class has not been initialized yet', expr1.pos, module);
                  }
                  return object.get(context, field);
                }
            }
            return null;

          default:
            var action1:ScriptedAction = generateAction(module, cls, expr1);
            return (context) -> {
              var object:Dynamic = action1(context);
              if (object == null)
              {
                if (isSafe) return null;
                else
                  throw error('Field access on null', expr1.pos, module);
              }
              return Std.isOfType(object, ScriptedClass) ? object.get(context, field) : Reflect.getProperty(object, field);
            }
        }

      default:
        throw 'Should not happen';
    }
  }

  function setFieldAction(expr:Expr, action:ScriptedAction, module:Module, cls:ClassType):ScriptedAction
  {
    switch (expr.expr)
    {
      case EIdent(name):
        var index:Int = stack.lastIndexOf(name);
        if (index < baseIndex)
        {
          if (classHasField(cls, module, name, false))
          {
            if (!canAccessInstanceFields) return error('Cannot access instance field ${name} here', expr.pos, module);
            return (context) -> context.curProxy.set(name, action(context));
          }
          else if (classHasField(cls, module, name, true))
          {
            var path:String = getClassPath(cls);
            return (context) -> context.scriptedClassInfos.get(path).setStatic(name, action(context));
          }
          if (index == -1)
          {
            return error('Unknown identifier ${name}', expr.pos, module);
          }
          else
          {
            return error('Cannot access ${name} here', expr.pos, module);
          }
        }
        index -= baseIndex;
        return (context) -> context.stack.set(index, action(context));

      case EField(expr1, field, _):
        var assigneeAction:ScriptedAction = generateAction(module, cls, expr1);
        return (context) -> {
          var object:Dynamic = assigneeAction(context);
          var value:Dynamic = action(context);
          if (Std.isOfType(object, ScriptedClass)) object.set(field, value);
          else
            Reflect.setProperty(object, field, value);
          return value;
        }

      default:
        throw 'Should not happen';
    }
  }

  function classHasField(cls:ClassType, module:Module, name:String, isStatic:Bool):Bool
  {
    for (field in (isStatic ? cls.statics : cls.members))
      if (field.name == name) return true;
    if (!isStatic && cls.superClass != null)
    {
      switch (resolveType(getPath(cls.superClass.pack, cls.superClass.name), module))
      {
        case RTNativeClass(cls):
          for (field in Type.getInstanceFields(cls))
            if (field == name) return true;

        case RTScriptedType(type):
          switch (type.type)
          {
            case MTClass(superClass):
              for (field in superClass.members)
                if (field.name == name) return true;
            default:
              throw 'Should not happen';
          }

        default:
          throw 'Should not happen';
      }
    }
    return false;
  }

  function getPosInfos(module:Module, expr:Expr):haxe.PosInfos
  {
    var lineNumber:Int = 1;
    for (i in 0...module.source.length)
      if (module.source.charAt(i) == '\n' && i < expr.pos.min) lineNumber++;
    return {
      fileName: expr.pos.origin,
      lineNumber: lineNumber,
      className: traceInfo.className,
      methodName: traceInfo.methodName
    };
  }

  function getPath(pack:Array<String>, name:String):String
  {
    return '${pack.join('.')}${pack.length > 0 ? '.' : ''}${name}';
  }

  function getClassPath(cls:ClassType):String
  {
    return '${cls.pack.join('.')}${cls.pack.length > 0 ? '.' : ''}${cls.name}';
  }

  function getEnumPath(enm:EnumType):String
  {
    return '${enm.pack.join('.')}${enm.pack.length > 0 ? '.' : ''}${enm.name}';
  }

  function getTypedefPath(def:TypedefType):String
  {
    return '${def.pack.join('.')}${def.pack.length > 0 ? '.' : ''}${def.name}';
  }

  function error(message:String, pos:Position, module:Module):Dynamic
  {
    throw new CompilerError(message, pos, module.source);
  }
}

class CompilerError extends haxe.Exception
{
  var pos:Position;
  var source:String;

  public function new(message:String, pos:Position, source:String)
  {
    super(message);
    this.pos = pos;
    this.source = source;
  }

  override public function toString():String
  {
    var squigglyOffset:Int = 0;
    var minLine:Int = 1;
    var maxLine:Int = 1;
    var lineStart:Int = 0;

    for (i in 0...source.length)
    {
      if (i < pos.min) squigglyOffset++;
      if (source.charAt(i) == '\n')
      {
        if (i < pos.min)
        {
          minLine++;
          squigglyOffset = 0;
          lineStart = i + 1;
        }
        if (i < pos.max) maxLine++;
      }
    }

    if (minLine != maxLine) return '${pos.origin}:${minLine}: lines ${minLine}-${maxLine} : ${message}';

    var minChar:Int = pos.min - lineStart + 1;
    var maxChar:Int = pos.max - lineStart + 1;
    var squigglyLength:Int = pos.max - pos.min;
    var squigglyLine:String = ''.rpad(' ', squigglyOffset).rpad('~', squigglyOffset + squigglyLength + 1);
    return '${pos.origin}:${minLine}: characters ${minChar}-${maxChar} : ${message}\n${source.split('\n')[minLine - 1]}\n${squigglyLine}';
  }
}

typedef ScriptedAction = Context->Dynamic;
typedef ScriptedFunction = Context->Array<Dynamic>->Dynamic;
typedef ScriptedInstanceFunction = ScriptedClass->Context->Array<Dynamic>->Dynamic;

typedef ModuleImport =
{
  imports:Map<String, String>,
  starImports:Array<String>
}

private enum ResolvedType
{
  RTNativeClass(cls:Class<Dynamic>);
  RTNativeEnum(enm:Enum<Dynamic>);
  RTScriptedType(type:ModuleType);
}

private enum EnumCheck
{
  ECNone;
  ECIdent;
  ECAction(action:ScriptedAction);
}
