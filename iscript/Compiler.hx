package iscript;

import iscript.Expr;
import iscript.ScriptedClass;

using iscript.Tools;
using StringTools;

class Compiler
{
  var modules:Array<Module>;
  var scriptedTypes:Map<String, ModuleType>;

  var moduleImports:Map<Module,
    {
      imports:Map<String, String>,
      starImports:Array<String>
    }>;

  var curModule:Module;
  var curImports(get, never):Map<String, String>;
  var curStarImports(get, never):Array<String>;

  var expectedReturnType:ComplexType;
  var stack:Array<String>;
  var baseIndex:Int;

  public function new()
  {
    this.modules = [];
    this.scriptedTypes = new Map<String, ModuleType>();
    this.moduleImports = new Map<Module,
      {
        imports:Map<String, String>,
        starImports:Array<String>
      }>();
    this.curModule = null;
    this.expectedReturnType = makeComplexType('Void');
    this.stack = [];
    this.baseIndex = 0;
  }

  public function compile(modules:Array<Module>):Context
  {
    this.modules = modules;
    scriptedTypes.clear();
    moduleImports.clear();
    curModule = null;
    expectedReturnType = makeComplexType('Void');
    stack = [];
    baseIndex = 0;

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
      curModule = module;

      for (type in module.types)
      {
        switch (type.type)
        {
          case MTClass(cls):
            var decl:ScriptedClassDecl = new ScriptedClassDecl(cls.pack, cls.name);

            for (field in cls.members.concat(cls.statics))
            {
              switch (field.type)
              {
                case CFVar(get, set, type, expr):
                  stack = [];
                  baseIndex = 0;

                  var action:Null<ScriptedAction> = expr != null ? generateAction(context, expr) : null;

                  if (field.access.contains(AStatic))
                  {
                    decl.staticVariables.set(field.name, action);
                  }
                  else
                  {
                    decl.memberVariables.set(field.name, action);
                  }

                case CFFunction(args, expr, params, ret):
                  stack = [for (arg in args) arg.name];
                  baseIndex = 0;

                  var action = generateAction(context, expr);

                  var fun:ScriptedAction = (c) -> {
                    var oldBaseIndex:Int = c.stack.baseIndex;
                    var oldLength:Int = c.stack.length;
                    var r:Dynamic = action(c);
                    c.stack.restore(oldBaseIndex, oldLength);
                    return r;
                  }

                  if (field.access.contains(AStatic))
                  {
                    decl.staticFunctions.set(field.name, fun);
                  }
                  else
                  {
                    decl.memberFunctions.set(field.name, fun);
                  }
              }
            }

            context.scriptedClassDecls.set(getClassPath(cls), decl);

          default:
        }
      }
    }

    return context;
  }

  function generateAction(context:Context, expr:Expr):ScriptedAction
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

      case EIdent(name):
        var index:Int = stack.lastIndexOf(name);
        if (index < baseIndex)
        {
          return error('Unknown identifier ${name}', expr.pos);
        }
        return (c) -> c.stack.get(index);

      case EField(expr1, field, isSafe):
        return error('Field access not implemented yet', expr.pos);

      case EVars(vars):
        var actions:Array<ScriptedAction> = [];
        for (v in vars)
        {
          stack.push(v.name);
          actions.push(v.expr != null ? generateAction(context, v.expr) : (_) -> null);
        }
        return (c) -> {
          for (action in actions)
            c.stack.push(action(c));
          return null;
        };

      case EBinop(op, expr1, expr2):
        if (op.endsWith('=') && op != '==' && op != '!=')
        {
          var assignee:Int = switch (expr1.expr)
          {
            case EIdent(name):
              stack.lastIndexOf(name);
            default:
              error('TODO', expr1.pos);
          }
          var action2:ScriptedAction = generateAction(context, expr2);

          switch (op)
          {
            case '=': return (c) -> c.stack.set(assignee, action2(c));
            case '+=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) + action2(c));
            case '-=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) - action2(c));
            case '*=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) * action2(c));
            case '/=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) / action2(c));
            case '&=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) & action2(c));
            case '|=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) | action2(c));
            case '^=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) ^ action2(c));
            case '%=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) % action2(c));
            case '??=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) ?? action2(c));
            case '>>=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) >> action2(c));
            case '<<=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) << action2(c));
            case '>>>=': return (c) -> c.stack.set(assignee, c.stack.get(assignee) >>> action2(c));
            default: throw 'wtf?';
          }
        }
        else
        {
          var action1:ScriptedAction = generateAction(context, expr1);
          var action2:ScriptedAction = generateAction(context, expr2);

          switch (op)
          {
            case '+': return (c) -> action1(c) + action2(c);
            case '-': return (c) -> action1(c) - action2(c);
            case '*': return (c) -> action1(c) * action2(c);
            case '/': return (c) -> action1(c) / action2(c);
            case '<': return (c) -> action1(c) < action2(c);
            case '>': return (c) -> action1(c) > action2(c);
            case '&': return (c) -> action1(c) & action2(c);
            case '|': return (c) -> action1(c) | action2(c);
            case '^': return (c) -> action1(c) ^ action2(c);
            case '%': return (c) -> action1(c) % action2(c);
            case '>=': return (c) -> action1(c) >= action2(c);
            case '<=': return (c) -> action1(c) <= action2(c);
            case '==': return (c) -> action1(c) == action2(c);
            case '!=': return (c) -> action1(c) != action2(c);
            case '&&': return (c) -> action1(c) && action2(c);
            case '||': return (c) -> action1(c) || action2(c);
            case '??': return (c) -> action1(c) ?? action2(c);
            case '<<': return (c) -> action1(c) << action2(c);
            case '>>': return (c) -> action1(c) >> action2(c);
            case '>>>': return (c) -> action1(c) >>> action2(c);
            case '...': return (c) -> action1(c)...action2(c);
            case 'is': return (c) -> Std.isOfType(action1(c), action2(c));
            default: throw 'wtf?';
          }
        }

      case EUnop(op, postfix, expr1):
        if (op == '++' || op == '--')
        {
          var assignee:Int = switch (expr1.expr)
          {
            case EIdent(name):
              stack.lastIndexOf(name);
            default:
              error('TODO', expr1.pos);
          }
          switch (op)
          {
            case '++':
              if (postfix)
              {
                return (c) -> {
                  var r:Dynamic = c.stack.get(assignee);
                  c.stack.set(assignee, r + 1);
                  return r;
                }
              }
              else
              {
                return (c) -> c.stack.set(assignee, c.stack.get(assignee) + 1);
              }

            case '--':
              if (postfix)
              {
                return (c) -> {
                  var r:Dynamic = c.stack.get(assignee);
                  c.stack.set(assignee, r - 1);
                  return r;
                }
              }
              else
              {
                return (c) -> c.stack.set(assignee, c.stack.get(assignee) - 1);
              }

            default: throw 'wtf?';
          }
        }
        else
        {
          var action1:ScriptedAction = generateAction(context, expr1);
          switch (op)
          {
            case '-': return (c) -> -action1(c);
            case '~': return (c) -> ~action1(c);
            case '!': return (c) -> !action1(c);
            default: throw 'wtf?';
          }
        }

      case EParent(expr1):
        return generateAction(context, expr1);

      case EArray(expr1, expr2):
        var action1:ScriptedAction = generateAction(context, expr1);
        var action2:ScriptedAction = generateAction(context, expr2);
        return (c) -> action1(c)[action2(c)];

      case EArrayDecl(exprs):
        var actions:Array<ScriptedAction> = [for (expr1 in exprs) generateAction(context, expr1)];
        return (c) -> [for (action in actions) action(c)];

      case EObjectDecl(fields):
        var names:Array<String> = [];
        var actions:Array<ScriptedAction> = [];
        for (field in fields)
        {
          names.push(field.name);
          actions.push(generateAction(context, field.expr));
        }
        return (c) -> {
          var object:Dynamic = {};
          for (i in 0...actions.length)
            Reflect.setField(object, names[i], actions[i](c));
          return object;
        }

      case ECall(expr1, args):
        var action1:ScriptedAction = generateAction(context, expr1);
        var actionArgs:Array<ScriptedAction> = [for (arg in args) generateAction(context, arg)];
        return (c) -> {
          for (action in actionArgs)
            c.stack.push(action(c));
          var r:Dynamic = action1(c)(c);
          c.stack.restore(c.stack.baseIndex, c.stack.length - actionArgs.length);
          return r;
        }

      case ENew(path, args):
        var actionArgs:Array<ScriptedAction> = [for (arg in args) generateAction(context, arg)];
        return (c) -> {
          var oldLength:Int = c.stack.length;
          for (action in actionArgs)
            c.stack.push(action(c));
          var r:Dynamic = null;
          c.stack.restore(c.stack.baseIndex, oldLength);
          return r;
        }

      case EFunction(args, expr1, name, ret):
        var oldStackBaseIndex:Int = baseIndex;
        var oldStackLength:Int = stack.length;
        for (arg in args)
          stack.push(arg.name);
        var action1:ScriptedAction = generateAction(context, expr1);
        stack.resize(oldStackLength);
        baseIndex = oldStackBaseIndex;
        var argLength:Int = args.length;
        var fun = (c:Context) -> {
          var oldBaseIndex:Int = c.stack.baseIndex;
          var oldLength:Int = c.stack.length;
          c.stack.baseIndex = c.stack.length - argLength;
          var r:Dynamic = action1(c);
          c.stack.restore(oldBaseIndex, oldLength);
          return r;
        }
        if (name != null)
        {
          stack.push(name);
          return (c) -> {
            c.stack.push(fun);
            return fun;
          }
        }
        else
        {
          return (_) -> fun;
        }

      case EBlock(exprs):
        if (exprs.length == 0) return (_) -> null;
        var oldStackLength:Int = stack.length;
        var actions:Array<ScriptedAction> = [];
        for (expr1 in exprs)
          actions.push(generateAction(context, expr1));
        stack.resize(oldStackLength);
        return (c) -> {
          var oldBaseIndex:Int = c.stack.baseIndex;
          var oldLength:Int = c.stack.length;
          for (i in 0...actions.length - 1)
            actions[i](c);
          var r:Dynamic = actions[actions.length - 1](c);
          c.stack.restore(oldBaseIndex, oldLength);
          return r;
        }

      case EFor(name, it, expr1):
        var actionIt:ScriptedAction = generateAction(context, it);
        var action1:ScriptedAction = generateAction(context, expr1);
        stack.push(name);
        return (c) -> {
          c.stack.push(null);
          var iterator:Dynamic = actionIt(c);
          if (iterator.iterator != null) iterator = iterator.iterator();
          for (value in (iterator : Iterator<Dynamic>))
          {
            var oldLength:Int = c.stack.length;
            c.stack.set(c.stack.length - 1, value);
            action1(c);
            c.stack.restore(c.stack.baseIndex, oldLength);
          }
          c.stack.pop();
          return null;
        }
        stack.pop();

      case EIf(cond, expr1, expr2):
        var actionCond:ScriptedAction = generateAction(context, cond);
        var action1:ScriptedAction = generateAction(context, expr1);
        var action2:ScriptedAction = generateAction(context, expr2);
        return (c) -> {
          var oldLength:Int = c.stack.length;
          var r:Dynamic = null;
          if (actionCond(c)) r = action1(c)
          else
            r = action2(c);
          c.stack.restore(c.stack.baseIndex, oldLength);
          return r;
        }

      case EWhile(cond, expr1, doWhile):
        var actionCond:ScriptedAction = generateAction(context, cond);
        var action1:ScriptedAction = generateAction(context, expr1);
        if (doWhile)
        {
          return (c) -> {
            do
            {
              var oldLength:Int = c.stack.length;
              action1(c);
              c.stack.restore(c.stack.baseIndex, oldLength);
            }
            while (actionCond(c));
            return null;
          }
        }
        else
        {
          return (c) -> {
            while (actionCond(c))
            {
              var oldLength:Int = c.stack.length;
              action1(c);
              c.stack.restore(c.stack.baseIndex, oldLength);
            }
            return null;
          }
        }

      case ESwitch(expr1, cases, defaultExpr):
        return error('TODO', expr.pos);

      case ETry(expr1, name, catchExpr, type):
        var action1:ScriptedAction = generateAction(context, expr1);
        stack.push(name);
        var actionCatch:ScriptedAction = generateAction(context, catchExpr);
        stack.pop();
        return (c) -> {
          try
          {
            return action1(c);
          }
          catch (e:Dynamic)
          {
            c.stack.push(e);
            var r:Dynamic = actionCatch(c);
            c.stack.pop();
            return r;
          }
        };

      case EThrow(expr1):
        var action1:ScriptedAction = generateAction(context, expr1);
        return (c) -> throw action1(c);

      case EReturn(expr1):
        if (expr1 == null) return (_) -> null;
        var action:ScriptedAction = generateAction(context, expr1);
        return (c) -> action(c);

      case EBreak:
        return error('TODO', expr.pos);

      case EContinue:
        return error('TODO', expr.pos);

      case ETernary(cond, eif, eelse):
        var actionCond:ScriptedAction = generateAction(context, cond);
        var actionEIf:ScriptedAction = generateAction(context, eif);
        var actionEElse:ScriptedAction = generateAction(context, eelse);
        return (c) -> actionCond(c) ? actionEIf(c) : actionEElse(c);

      case ECheckType(expr1, type):
        var action1:ScriptedAction = generateAction(context, expr1);
        return (c) -> action1(c);

      case EMeta(name, args, expr1):
        var action1:ScriptedAction = generateAction(context, expr1);
        return (c) -> action1(c);
    }
  }

  function validateScriptedTypes():Void
  {
    for (module in modules)
    {
      curModule = module;

      for (type in module.types)
      {
        switch (type.type)
        {
          case MTImport(_, _, _):
            registerImport(type);

          case MTClass(cls):
            if (cls.superClass != null)
            {
              var path:String = getPath(cls.superClass.pack, cls.superClass.name);
              if (resolveType(path) == null) error('Could not resolve super class ${path}', type.pos);
            }

            for (intface in cls.interfaces)
            {
              var path:String = getPath(intface.pack, intface.name);
              if (resolveType(path) == null) error('Could not resolve interface ${path}', type.pos);
            }

          case MTTypedef(def):
            ensureTypeExists(def.type);

          default:
        }
      }
    }
  }

  function ensureTypeExists(type:ComplexType):Void
  {
    switch (type.type)
    {
      case CTPath(path):
        if (resolveType(getPath(path.pack, path.name)) == null) error('Could not resolve type ${type.type.toString()}', type.pos);

      case CTFunction(args, ret):
        for (arg in args)
          ensureTypeExists(arg);
        ensureTypeExists(ret);

      case CTAnonymous(fields):
        for (field in fields)
          ensureTypeExists(field.type);

      case CTParent(type1):
        ensureTypeExists(type1);

      case CTOptional(type1):
        ensureTypeExists(type1);

      case CTNamed(_, type1):
        ensureTypeExists(type1);
    }
  }

  function validateModules():Void
  {
    for (module in modules)
    {
      curModule = module;

      var imports =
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
            if (!canHavePackage) error('Package must be at the top of the module', type.pos);
            if (gotPackage) error('Can only have one package in a module', type.pos);
            gotPackage = true;

          case MTImport(path, star, name):
            if (star)
            {
              imports.starImports.push(path.join('.'));
              return;
            }
            var name:String = name ?? path[path.length - 1];
            if (imports.imports.exists(name)) error('Import with the name ${name} already exists', type.pos);
            if (scriptedTypes.exists(name)) error('A type with the name ${name} already exists', type.pos);
            var dottedPath:String = path.join('.');
            var resolvedType:Null<Dynamic> = resolveType(dottedPath);
            if (resolvedType == null) error('Could not resolve type ${dottedPath}', type.pos);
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
      curModule = module;

      for (type in module.types)
      {
        switch (type.type)
        {
          case MTClass(cls):
            var path:String = getClassPath(cls);
            if (resolveType(path) != null) error('Redefinition of type ${path}', type.pos);
            scriptedTypes.set(path, type);

          case MTEnum(enm):
            var path:String = getEnumPath(enm);
            if (resolveType(path) != null) error('Redefinition of type ${path}', type.pos);
            scriptedTypes.set(path, type);

          case MTTypedef(def):
            var path:String = getTypedefPath(def);
            if (resolveType(path) != null) error('Redefinition of type ${path}', type.pos);
            scriptedTypes.set(path, type);

          default:
        }
      }
    }
  }

  function registerImport(type:ModuleType):Void {}

  function makeComplexType(name:String, ?pack:Array<String>, ?params:Array<ComplexType>):ComplexType
  {
    return {
      type: CTPath(
        {
          pack: pack ?? [],
          name: name,
          params: params ?? []
        }),
      pos:
        {
          min: 0,
          max: 0,
          origin: 'Dummy'
        }
    }
  }

  function resolveType(path:String):Null<ResolvedType>
  {
    var type:Null<Class<Dynamic>> = Type.resolveClass(path);
    if (type != null) return RTNativeClass(type);
    var type:Null<Enum<Dynamic>> = Type.resolveEnum(path);
    if (type != null) return RTNativeEnum(type);
    var type:Null<ModuleType> = scriptedTypes.get(path);
    if (type != null) return RTScriptedType(type);

    if (path.split('.').length == 1)
    {
      var importedPath:Null<String> = curImports.get(path);
      if (importedPath != null)
      {
        var type:Null<Class<Dynamic>> = Type.resolveClass(importedPath);
        if (type != null) return RTNativeClass(type);
        var type:Null<Enum<Dynamic>> = Type.resolveEnum(importedPath);
        if (type != null) return RTNativeEnum(type);
        var type:Null<ModuleType> = scriptedTypes.get(importedPath);
        if (type != null) return RTScriptedType(type);
      }

      for (starPack in curStarImports)
      {
        var starPath:String = starPack + path;
        var type:Null<Class<Dynamic>> = Type.resolveClass(starPath);
        if (type != null) return RTNativeClass(type);
        var type:Null<Enum<Dynamic>> = Type.resolveEnum(starPath);
        if (type != null) return RTNativeEnum(type);
        var type:Null<ModuleType> = scriptedTypes.get(starPath);
        if (type != null) return RTScriptedType(type);
      }
    }

    return null;
  }

  function getPath(pack:Array<String>, name:String):String
  {
    return '${pack.join('.')}${pack.length > 0 ? '.' : ''}${name}';
  }

  function getClassPath(type:ClassType):String
  {
    return '${type.pack.join('.')}${type.pack.length > 0 ? '.' : ''}${type.name}';
  }

  function getEnumPath(type:EnumType):String
  {
    return '${type.pack.join('.')}${type.pack.length > 0 ? '.' : ''}${type.name}';
  }

  function getTypedefPath(type:TypedefType):String
  {
    return '${type.pack.join('.')}${type.pack.length > 0 ? '.' : ''}${type.name}';
  }

  function error(message:String, pos:Position):Dynamic
  {
    throw new CompilerError(message, pos, curModule.source);
  }

  function get_curImports():Map<String, String>
  {
    return moduleImports.get(curModule).imports;
  }

  function get_curStarImports():Array<String>
  {
    return moduleImports.get(curModule).starImports;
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

private enum ResolvedType
{
  RTNativeClass(cls:Class<Dynamic>);
  RTNativeEnum(enm:Enum<Dynamic>);
  RTScriptedType(type:ModuleType);
}
