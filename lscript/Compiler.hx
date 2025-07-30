package lscript;

import lscript.Expr;

class Compiler
{
  var modules:Array<Module>;
  var scriptedTypes:Map<String, ModuleType>;

  var curPack:Array<String>;
  var curImports:Map<String, String>;
  var curStarImports:Array<String>;

  var curReturnType:ComplexType;

  public function new()
  {
    this.modules = [];
    this.scriptedTypes = new Map<String, ModuleType>();
    this.curPack = [];
    this.curImports = new Map<String, String>();
    this.curStarImports = [];
    this.curReturnType = makeComplexType('Void');
  }

  public function compile(modules:Array<Module>):Interpreter
  {
    this.modules = modules;
    scriptedTypes.clear();
    curPack = [];
    curImports.clear();
    curStarImports = [];
    curReturnType = makeComplexType('Void');

    registerScriptedTypes();
    validateModules();
    validateScriptedTypes();

    return null;
  }

  function validateScriptedTypes():Void
  {
    for (module in modules)
    {
      curPack = module.pack;
      curImports.clear();
      curStarImports = [];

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

          default:
        }
      }
    }
  }

  function validateModules():Void
  {
    for (module in modules)
    {
      curPack = module.pack;
      curImports.clear();
      curStarImports = [];
      var canHavePackage:Bool = true;
      var gotPackage:Bool = false;

      for (type in module.types)
      {
        switch (type.type)
        {
          case MTPackage(pack):
            if (!canHavePackage) error('Package must be at the top of the module', type.pos);
            if (gotPackage) error('Can only have one package in a module', type.pos);
            curPack = pack;
            gotPackage = true;

          case MTImport(_, _, _):
            registerImport(type);

          default:
        }

        canHavePackage = false;
      }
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

  function registerImport(type:ModuleType):Void
  {
    switch (type.type)
    {
      case MTImport(path, star, name):
        if (star)
        {
          curStarImports.push(path.join('.'));
          return;
        }
        var name:String = name ?? path[path.length - 1];
        if (curImports.exists(name)) error('Import with the name ${name} already exists', type.pos);
        if (scriptedTypes.exists(name)) error('A type with the name ${name} already exists', type.pos);
        var dottedPath:String = path.join('.');
        var resolvedType:Null<Dynamic> = resolveType(dottedPath);
        if (resolvedType == null) error('Could not resolve type ${dottedPath}', type.pos);
        curImports.set(name, dottedPath);

      default:
        throw 'Expected an import but got ${type.type}';
    }
  }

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
          line: 0,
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
    throw new CompilerError(message, pos);
  }
}

class CompilerError extends haxe.Exception
{
  var pos:Position;

  public function new(message:String, pos:Position)
  {
    super(message);
    this.pos = pos;
  }

  override public function toString():String
  {
    return '${pos.origin}:${pos.line + 1} : ${message}';
  }
}

private enum ResolvedType
{
  RTNativeClass(cls:Class<Dynamic>);
  RTNativeEnum(enm:Enum<Dynamic>);
  RTScriptedType(type:ModuleType);
}
