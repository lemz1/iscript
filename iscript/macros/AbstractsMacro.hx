package iscript.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

using haxe.macro.Tools;
using StringTools;

class AbstractsMacro
{
  public static function locateAbstracts():Array<Field>
  {
    Context.onGenerate((types) -> {
      var abstractsMeta:Array<Expr> = [];

      for (type in types)
      {
        switch (type)
        {
          case TAbstract(_.get() => abst, params):
            if (abst.impl == null) continue;

            var abstPath:String = abst.pack.concat([abst.name]).join('.');

            var impl:ClassType = abst.impl.get();
            var implPath:String = impl.pack.concat([impl.name]).join('.');

            var entryData:Array<Expr> = [macro $v{abstPath}, macro $v{implPath}];
            abstractsMeta.push(macro $a{entryData});

          default:
        }
      }

      var abstractsMacroType:Type = Context.getType('iscript.macros.AbstractsMacro');
      var abstractsMacroCls:ClassType = switch (abstractsMacroType)
      {
        case TInst(_.get() => cls, _): cls;
        default: throw 'iscript.macros.AbstractsMacro is not a class';
      }
      abstractsMacroCls.meta.remove('abstracts');
      abstractsMacroCls.meta.add('abstracts', abstractsMeta, Context.currentPos());
    });

    return Context.getBuildFields();
  }
}
#else
import haxe.rtti.Meta;

@:build(iscript.macros.AbstractsMacro.locateAbstracts())
class AbstractsMacro
{
  public static function fetch():Map<String, Class<Dynamic>>
  {
    var meta = Meta.getType(AbstractsMacro);
    if (meta.abstracts == null) throw 'AbstractsMacro.fetch: No abstracts metadata found';

    var map:Map<String, Class<Dynamic>> = new Map<String, Class<Dynamic>>();
    for (entry in meta.abstracts)
    {
      var abstractPath:String = entry[0];
      var implPath:String = entry[1];
      var implCls:Class<Dynamic> = Type.resolveClass(implPath);
      if (implCls == null) continue; // trace('AbstractsMacro.fetch: Could not resolve "${implPath}"');
      map.set(abstractPath, implCls);
    }
    return map;
  }
}
#end
