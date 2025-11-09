package iscript;

import iscript.macros.StaticFinalVariablesMacro;
import iscript.macros.AbstractsMacro;

class MacroData
{
  public static var staticFinalVariables(get, null):Map<String, Array<String>>;

  static function get_staticFinalVariables():Map<String, Array<String>>
  {
    return staticFinalVariables == null ? staticFinalVariables = StaticFinalVariablesMacro.fetch() : staticFinalVariables;
  }

  public static var abstracts(get, null):Map<String, Class<Dynamic>>;

  static function get_abstracts():Map<String, Class<Dynamic>>
  {
    return abstracts == null ? abstracts = AbstractsMacro.fetch() : abstracts;
  }
}
