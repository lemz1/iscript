package iscript;

import iscript.macros.StaticFinalVariablesMacro;

class MacroData
{
  public static var staticFinalVariables(get, null):Map<String, Array<String>>;

  static function get_staticFinalVariables():Map<String, Array<String>>
  {
    return staticFinalVariables == null ? staticFinalVariables = StaticFinalVariablesMacro.fetch() : staticFinalVariables;
  }
}
