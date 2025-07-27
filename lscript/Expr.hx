package lscript;

typedef Position =
{
  min:Int,
  max:Int,
  origin:String,
}

enum TokenDef
{
  TKEof;
  TKPOpen; // (
  TKPClosed; // )
  TKBkOpen; // [
  TKBkClosed; // ]
  TKBrOpen; // {
  TKBrClosed; // }
  TKDoubleQuote; // "
  TKSingleQuote; // '
  TKComma; // ,
  TKDot; // .
  TKColon; // :
  TKSemicolon; // ;
  TKDollar; // $
  TKQuestion; // ?
  TKQuestionDot; // ?.
  TKArrow; // ->
  TKEqualsArrow; // =>
  TKInt(value:String);
  TKFloat(value:String);
  TKString(value:String);
  TKIdent(name:String);
  TKOp(op:String);
  TKMeta(name:String);
}

typedef Token =
{
  token:TokenDef,
  pos:Position,
};

typedef TypePath =
{
  pack:Array<String>,
  name:String,
  params:Array<ComplexType>,
}

typedef MetadataEntry =
{
  name:String,
  params:Array<Expr>
};

typedef Metadata = Array<MetadataEntry>;

typedef Anonymous =
{
  name:String,
  type:ComplexType,
  meta:Metadata,
}

enum ComplexTypeDef
{
  TPath(path:TypePath);
  TFunction(args:Array<ComplexType>, ret:ComplexType);
  TAnonymous(fields:Array<Anonymous>);
  TParent(type:ComplexType);
  TOptional(type:ComplexType);
  TNamed(name:String, type:ComplexType);
}

typedef ComplexType =
{
  type:ComplexTypeDef,
  pos:Position,
}

enum Constant
{
  CNull;
  CBool(value:Bool);
  CInt(value:Int);
  CFloat(value:Float);
  CString(value:String);
}

typedef Var =
{
  name:String,
  ?type:ComplexType,
  ?expr:Expr,
}

typedef Argument =
{
  name:String,
  opt:Bool,
  ?type:ComplexType,
  ?expr:Expr,
}

typedef ObjectField =
{
  name:String,
  expr:Expr,
}

typedef Case =
{
  values:Array<Expr>,
  expr:Expr,
  ?guard:Expr,
}

typedef Catch =
{
  name:String,
  expr:Expr,
  ?type:ComplexType,
}

enum ExprDef
{
  EConst(constant:Constant);
  EIdent(name:String);
  EField(expr:Expr, field:String, isSafe:Bool);
  EVars(vars:Array<Var>);
  EBinop(op:String, expr1:Expr, expr2:Expr);
  EUnop(op:String, postfix:Bool, expr:Expr);
  EParent(expr:Expr);
  EArray(expr1:Expr, expr2:Expr);
  EArrayDecl(exprs:Array<Expr>);
  EObjectDecl(fields:Array<ObjectField>);
  ECall(expr:Expr, args:Array<Expr>);
  ENew(path:TypePath, args:Array<Expr>);
  EFunction(args:Array<Argument>, expr:Expr, ?name:String, ?ret:ComplexType);
  EBlock(exprs:Array<Expr>);
  EFor(name:String, it:Expr, expr:Expr);
  EIf(cond:Expr, expr1:Expr, ?expr2:Expr);
  EWhile(cond:Expr, expr:Expr, doWhile:Bool);
  ESwitch(expr:Expr, cases:Array<Case>, ?defaultExpr:Expr);
  ETry(expr:Expr, catches:Array<Catch>);
  EThrow(expr:Expr);
  EReturn(?expr:Expr);
  EBreak;
  EContinue;
  ETernary(cond:Expr, eif:Expr, eelse:Expr);
  ECheckType(expr:Expr, type:ComplexType);
  EMeta(name:String, args:Array<Expr>, expr:Expr);
}

typedef Expr =
{
  expr:ExprDef,
  pos:Position,
};

enum Access
{
  APublic;
  APrivate;
  AStatic;
  AExtern;
  AInline;
  AMacro;
  ADynamic;
  AOverride;
  AFinal;
}

typedef TypeParam =
{
  name:String,
  constraints:Array<ComplexType>,
}

enum ClassFieldType
{
  CFVar(get:String, set:String, ?type:ComplexType, ?expr:Expr);
  CFFunction(args:Array<Argument>, expr:Expr, params:Array<TypeParam>, ?ret:ComplexType);
}

typedef ClassField =
{
  name:String,
  type:ClassFieldType,
  access:Array<Access>,
  meta:Metadata,
  pos:Position,
}

typedef ClassType =
{
  pack:Array<String>,
  name:String,
  params:Array<TypeParam>,
  superClass:Null<TypePath>,
  interfaces:Array<TypePath>,
  members:Array<ClassField>,
  statics:Array<ClassField>,
  meta:Metadata,
}

typedef EnumArgument =
{
  name:String,
  type:ComplexType,
  opt:Bool,
}

typedef EnumField =
{
  name:String,
  args:Array<EnumArgument>,
}

typedef EnumType =
{
  pack:Array<String>,
  name:String,
  params:Array<ComplexType>,
  fields:Array<EnumField>,
  meta:Metadata,
}

enum ModuleTypeDef
{
  MTPackage(pack:Array<String>);
  MTImport(path:Array<String>, star:Bool, name:Null<String>);
  MTClass(type:ClassType);
  MTEnum(type:EnumType);
  MTTypedef(name:String, params:Array<ComplexType>, type:ComplexType);
}

typedef ModuleType =
{
  type:ModuleTypeDef,
  pos:Position,
}
