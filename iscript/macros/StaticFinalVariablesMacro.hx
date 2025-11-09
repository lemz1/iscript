package iscript.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

using haxe.macro.Tools;

class StaticFinalVariablesMacro
{
  public static macro function locateStaticFinalVariables():Array<Field>
  {
    Context.onGenerate((types) -> {
      var staticFinalVariablesMeta:Array<Expr> = [];

      for (type in types)
      {
        switch (type)
        {
          case TInst(_.get() => cls, _):
            var path:String = fullPath(cls.pack, cls.name);
            var staticFinalVariables:Array<String> = [];
            for (field in cls.statics.get())
            {
              switch (field.kind)
              {
                case FVar(read, write):
                  // for enum abstracts we allow non-final variables if the getter is inline and the setter is never
                  if (!field.isFinal && !(read.match(AccInline) && write.match(AccNever))) continue;
                  staticFinalVariables.push(field.name);

                default:
              }
            }
            if (staticFinalVariables.length == 0) continue;
            var entryData:Array<Expr> = [macro $v{path}, macro $v{staticFinalVariables}];
            staticFinalVariablesMeta.push(macro $a{entryData});

          default:
        }

        var staticFinalVariablesMacroType:Type = Context.getType('iscript.macros.StaticFinalVariablesMacro');
        var staticFinalVariablesMacroCls:ClassType = switch (staticFinalVariablesMacroType)
        {
          case TInst(_.get() => cls, _): cls;
          default: throw 'iscript.macros.StaticFinalVariablesMacro is not a class';
        }
        staticFinalVariablesMacroCls.meta.remove('staticFinalVariables');
        staticFinalVariablesMacroCls.meta.add('staticFinalVariables', staticFinalVariablesMeta, Context.currentPos());
      }
    });

    return Context.getBuildFields();
  }

  static function fullPath(pack:Array<String>, name:String):String
  {
    return '${pack.join('.')}${pack.length > 0 ? '.' : ''}$name';
  }
}
#else
import haxe.rtti.Meta;

@:build(iscript.macros.StaticFinalVariablesMacro.locateStaticFinalVariables())
class StaticFinalVariablesMacro
{
  public static function fetch():Map<String, Array<String>>
  {
    var meta = Meta.getType(StaticFinalVariablesMacro);
    if (meta.staticFinalVariables == null) throw 'StaticFinalVariablesMacro.fetch: No staticFinalVariables metadata found';

    var map:Map<String, Array<String>> = new Map<String, Array<String>>();
    for (entry in meta.staticFinalVariables)
    {
      var path:String = entry[0];
      var staticFinalVariables:Array<String> = entry[1];
      map.set(path, staticFinalVariables);
    }
    return map;
  }
}
#end
