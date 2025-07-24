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
  TKComma; // ,
  TKDot; // .
  TKColon; // :
  TKSemicolon; // ;
  TKQuestion; // ?
  TKQuestionDot; // ?.
  TKArrow; // ->
  TKEqualsArrow; // =>
  TKInt(value:String);
  TKFloat(value:String);
  TKString(value:String, doubleQuotes:Bool);
  TKIdent(name:String);
  TKOp(op:String);
  TKMeta(name:String);
  TKFormattedString(value:String, tokens:Array<Array<Token>>);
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

typedef Metadata =
{
  name:String,
  params:Array<Expr>
};

typedef Anonymous =
{
  name:String,
  type:ComplexType,
  meta:Array<Metadata>,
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
  ?expr:Expr,
}

enum ExprDef
{
  EConst(constant:Constant);
  EPath(path:TypePath);
  EIdent(name:String);
  EField(expr:Expr, field:String);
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
  EWhile(cond:Expr, expr1:Expr, doWhile:Bool);
  ESwitch(expr:Expr, cases:Array<Case>, ?defaultExpr:Expr);
  ETry(expr:Expr, name:String, ecatch:Expr);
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
