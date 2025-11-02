package iscript.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

using haxe.macro.Tools;
using StringTools;

class ScriptImplMacro
{
  static final SCRIPT_IMPL_SUFFIX:String = '_ScriptImpl_';

  static var definedClasses:Array<String> = [];

  /**
   * Class paths can be in 3 forms:
   * - "package" for all classes in a package (recursive)
   * - "package.Module" for all classes in a module
   * - "package.Module.Class" for a specific class
   * @param classPaths Array of class paths to build scripted implementations for. Defaults to none.
   */
  public static macro function build(?classPaths:Array<String>):Void
  {
    if (classPaths == null || classPaths.length == 0) return;

    var classPaths:Array<ClassPath> = classPaths.map(function(path:String):ClassPath {
      var pack:Array<String> = path.split(".");
      if (startsWithLowerCase(pack[pack.length - 1]))
      {
        return CPPackage(pack);
      }
      else
      {
        if (pack.length == 1) return CPModule([], pack[0]);
        var cls = pack.pop();
        if (startsWithLowerCase(pack[pack.length - 1])) return CPModule(pack, cls);
        var module = pack.pop();
        return CPClass(pack, module, cls);
      }
    });

    Context.onAfterTyping((moduleTypes) -> {
      for (moduleType in moduleTypes)
      {
        switch (moduleType)
        {
          case TClassDecl(_.get() => cls) if (!cls.name.endsWith(SCRIPT_IMPL_SUFFIX) && shouldBuildClass(cls, classPaths)):
            var pack:Array<String> = cls.pack;
            var module:String = cls.module.split('.').pop();
            var name:String = cls.name;

            var scriptedFields:Array<Field> = (macro class
              {
                var __scriptedClass:iscript.ScriptedClass;
                var __context:iscript.Context;
              }).fields;

            var constructor:Null<ClassField> = null;
            var fields:Array<ClassField> = [];
            var clsToCheck = cls;
            while (clsToCheck != null)
            {
              constructor ??= cls.constructor?.get();
              fields = fields.concat(clsToCheck.fields.get());
              clsToCheck = clsToCheck.superClass?.t.get();
            }

            switch (constructor.type)
            {
              case TFun(args, _):
                var argsString:String = [for (arg in args) arg.name].join(', ');
                var superCall:Expr = Context.parse('super(${argsString})', Context.currentPos());
                var fieldArgs = [
                  {name: '__scriptedClass', opt: false, type: (macro :iscript.ScriptedClass)},
                  {name: '__context', opt: false, type: (macro :iscript.Context)}
                ];
                fieldArgs = fieldArgs.concat([
                  for (arg in args)
                    {name: arg.name, opt: arg.opt, type: arg.t.toString() == 'Dynamic' ? (macro :Dynamic) : null}
                ]);
                scriptedFields.push(
                  {
                    name: 'new',
                    kind: FFun(
                      {
                        args: fieldArgs,
                        expr: macro
                        {
                          this.__scriptedClass = __scriptedClass;
                          this.__context = __context;
                          ${superCall};
                        }
                      }),
                    access: [APublic],
                    pos: Context.currentPos(),
                  });

              default:
            }

            scriptedFields.push(
              {
                name: 'toString',
                kind: FFun(
                  {
                    args: [],
                    expr: macro
                    {
                      @:privateAccess {
                        var scriptedFun = __scriptedClass.functions.get('toString');
                        if (scriptedFun != null)
                        {
                          return scriptedFun(__scriptedClass, __context, []);
                        }
                        else
                        {
                          return __scriptedClass.toString();
                        }
                      }
                    }
                  }),
                access: [APublic],
                pos: Context.currentPos(),
              });

            for (field in fields)
            {
              if (field.name == 'toString')
              {
                scriptedFields[scriptedFields.length - 1].access.push(AOverride);
                continue;
              }

              switch (field.kind)
              {
                case FMethod(MethNormal):
                  var args = switch (field.type)
                  {
                    case TFun(args, _):
                      args;

                    default:
                      throw 'Should not happen';
                  }

                  var needsReturn:Bool = switch (field.type)
                  {
                    case TFun(_, ret):
                      ret.toString() != 'Void';

                    default:
                      throw 'Should not happen';
                  }

                  var returnString:String = needsReturn ? 'return ' : '';
                  var argsString:String = [for (arg in args) arg.name].join(', ');
                  var superCall:Expr = Context.parse('${returnString}super.${field.name}(${argsString})', Context.currentPos());
                  var scriptCall:Expr = Context.parse('${returnString}scriptedFun(__scriptedClass, __context, [${argsString}])', Context.currentPos());

                  var scriptedField:Field =
                    {
                      name: field.name,
                      kind: FFun({
                        args: [
                          for (arg in args)
                            {name: arg.name, opt: arg.opt, type: arg.t.toString() == 'Dynamic' ? (macro :Dynamic) : null}
                        ],
                        expr: macro
                        {
                          @:privateAccess {
                            var scriptedFun = __scriptedClass.functions.get($v{field.name});
                            if (scriptedFun != null)
                            {
                              ${scriptCall}
                            }
                            else
                            {
                              ${superCall}
                            }
                          }
                        }
                      }),
                      access: [AOverride, (field.isPublic ? APublic : APrivate)],
                      pos: Context.currentPos(),
                    }

                  scriptedFields.push(scriptedField);

                  var superField:Field =
                    {
                      name: '__super_${field.name}',
                      kind: FFun(
                        {
                          args: [
                            for (arg in args)
                              {name: arg.name, opt: arg.opt, type: arg.t.toString() == 'Dynamic' ? (macro :Dynamic) : null}
                          ],
                          expr: macro
                          {
                            @:privateAccess {
                              ${superCall}
                            }
                          }
                        }),
                      access: [APrivate],
                      pos: Context.currentPos(),
                    }

                  scriptedFields.push(superField);

                default:
              }
            }

            var typeDefinition:TypeDefinition =
              {
                pack: pack,
                name: name + SCRIPT_IMPL_SUFFIX,
                kind: TDClass({pack: pack, name: module, sub: name}, [], false, false, false),
                fields: scriptedFields,
                pos: Context.currentPos(),
              }

            Context.defineType(typeDefinition);

          default:
        }
      }
    });
  }

  static function buildScriptImpl(cls:ClassType):Void {}

  static function shouldBuildClass(cls:ClassType, classPaths:Array<ClassPath>):Bool
  {
    var clsPath:String = '${cls.pack.join(".")}${cls.pack.length > 0 ? '.' : ''}${cls.name}';
    if (definedClasses.indexOf(clsPath) != -1) return false;

    for (simClassPath in classPaths)
    {
      switch (simClassPath)
      {
        case CPPackage(pack):
          if (pack.length > cls.pack.length) continue;
          for (i in 0...pack.length)
            if (pack[i] != cls.pack[i]) continue;
          return true;

        case CPModule(pack, module):
          if (pack.length != cls.pack.length) continue;
          for (i in 0...pack.length)
            if (pack[i] != cls.pack[i]) continue;
          if (cls.module.split('.').pop() != module) continue;
          return true;

        case CPClass(pack, module, name):
          if (pack.length != cls.pack.length) continue;
          for (i in 0...pack.length)
            if (pack[i] != cls.pack[i]) continue;
          if (cls.module.split('.').pop() != module) continue;
          if (cls.name != name) continue;
          return true;
      }
    }
    return false;
  }

  static function startsWithLowerCase(string:String):Bool
  {
    return string.charAt(0).toLowerCase() == string.charAt(0);
  }
}

enum ClassPath
{
  CPPackage(pack:Array<String>);
  CPModule(pack:Array<String>, module:String);
  CPClass(pack:Array<String>, module:String, name:String);
}
#else
class ScriptImplMacro {}
#end
