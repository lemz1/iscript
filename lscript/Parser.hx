package lscript;

import lscript.Expr;

using lscript.Tools;
using StringTools;

class Parser
{
  static final BINOP_PRECEDENCE:Map<String, Int> = [
    '=' => 1,
    '+=' => 1,
    '-=' => 1,
    '*=' => 1,
    '/=' => 1,
    '%=' => 1,
    '<<=' => 1,
    '>>=' => 1,
    '>>>=' => 1,
    '|=' => 1,
    '&=' => 1,
    '^=' => 1,
    '??=' => 1,
    '=>' => 1,
    '??' => 2,
    '||' => 3,
    '&&' => 4,
    '...' => 5,
    '==' => 6,
    '!=' => 6,
    '>' => 6,
    '<' => 6,
    '>=' => 6,
    '<=' => 6,
    '|' => 7,
    '^' => 7,
    '&' => 7,
    '<<' => 8,
    '>>' => 8,
    '>>>' => 8,
    '+' => 10,
    '-' => 10,
    '*' => 11,
    '/' => 11,
    '%' => 12,
    'is' => 13,
  ];

  static final RIGHT_ASSOCIATIVE:Array<String> = [
    '=', '+=', '-=', '*=', '/=', '%=', '<<=', '>>=', '>>>=', '|=', '&=', '^=', '??=', '=>', '??'
  ];

  var source:String;
  var origin:String;

  var lexer:Lexer;
  var curToken:Token;

  public function new() {}

  /**
   * Parse the given source code and return an expression.
   * @param source The source code to parse.
   * @throws ParserError If an error occurs during parsing.
   * @param origin The origin for error reporting, defaults to 'LScript'.
   * @return Expr
   */
  public function parse(source:String, origin:String = 'LScript'):Expr
  {
    this.source = source;
    this.origin = origin;

    lexer = new Lexer(source, origin);
    var exprs:Array<Expr> = [];

    nextToken();
    while (curToken.token != TKEof)
    {
      var expr:Expr = parseFullExpr();
      exprs.push(expr);
    }

    if (exprs.length == 1 && isBlock(exprs[0])) return exprs[0];
    else if (exprs.length == 0) return makeExpr(EBlock(exprs), 0, 0);
    else
      return makeExpr(EBlock(exprs), exprs[0].pos.min, exprs[exprs.length - 1].pos.max);
  }

  function parseFullExpr():Expr
  {
    var expr:Expr = parseExpr();

    if (!maybe(TKSemicolon) && !isBlock(expr)) return error('Expected ${TKSemicolon.toString()} but got ${curToken.token.toString()}');
    else if (maybe(TKSemicolon)) nextToken();

    return expr;
  }

  function isBlock(expr:Expr):Bool
  {
    switch (expr.expr)
    {
      case EVars(vars):
        return vars[vars.length - 1].expr != null ? isBlock(vars[vars.length - 1].expr) : false;

      case EObjectDecl(_):
        return true;

      case EFunction(_, expr1, _, _):
        return isBlock(expr1);

      case EBlock(_):
        return true;

      case EFor(_, _, expr1):
        return isBlock(expr1);

      case EIf(_, expr1, expr2):
        return expr2 != null ? isBlock(expr2) : isBlock(expr1);

      case EWhile(_, expr1, doWhile):
        return doWhile ? false : isBlock(expr1);

      case ESwitch(_, _, _):
        return true;

      case ETry(_, _, _):
        return true;

      case EThrow(expr1):
        return isBlock(expr1);

      case EReturn(expr1):
        return expr1 != null ? isBlock(expr1) : false;

      case ETernary(_, _, eelse):
        return isBlock(eelse);

      case EMeta(_, _, expr1):
        return isBlock(expr1);

      default:
        return false;
    }
  }

  function parseExpr():Expr
  {
    var expr:Expr = parsePrimary();

    var binop:Expr = parseBinop(0, expr);

    return parseArray(binop);
  }

  function parsePrimary():Expr
  {
    final pos:Position = curToken.pos;
    switch (curToken.token)
    {
      case TKInt(value):
        nextToken();
        return makeExpr(EConst(CInt(Std.parseInt(value))), pos.min, pos.max);

      case TKFloat(value):
        nextToken();
        return makeExpr(EConst(CFloat(Std.parseFloat(value))), pos.min, pos.max);

      case TKString(value, isFormatted):
        nextToken();
        return makeExpr(EConst(CString(value)), pos.min, pos.max);

      case TKIdent(_):
        return parseIdent();

      case TKPOpen:
        return parseParent();

      case TKBkOpen:
        return parseBrackets();

      case TKBrOpen:
        return parseBraces();

      default:
        return error('Unexpected ${curToken.token.toString()}');
    }
  }

  function parseParent():Expr
  {
    final pos:Position = curToken.pos;
    ensure(TKPOpen);
    nextToken();

    final isEmpty:Bool = maybe(TKPClosed);

    var firstExpr:Null<Expr> = null;
    var args:Array<Argument> = [];
    if (!isEmpty)
    {
      var opt:Bool = false;
      if (maybe(TKQuestion))
      {
        nextToken();
        opt = true;
      }
      switch (curToken.token)
      {
        case TKIdent(name):
          firstExpr = parseIdent();
          if (maybe(TKColon))
          {
            nextToken();
            var type:ComplexType = parseComplexType();
            if (!maybe(TKComma) && !maybe(TKOp('=')))
            {
              ensure(TKPClosed);
              nextToken();
              if (!maybe(TKArrow) && !opt)
              {
                return makeExpr(EParent(makeExpr(ECheckType(firstExpr, type), firstExpr.pos.min, type.pos.max)), pos.min, curToken.pos.max);
              }
              else
              {
                ensure(TKArrow);
                nextToken();
                var expr:Expr = parseLambdaBody();
                return makeExpr(EFunction([
                  {
                    name: name,
                    opt: opt,
                    type: type
                  }
                ], expr), pos.min, expr.pos.max);
              }
            }
            else
            {
              var expr:Null<Expr> = null;
              if (maybe(TKOp('=')))
              {
                nextToken();
                expr = parseExpr();
              }
              args.push(
                {
                  name: name,
                  opt: opt,
                  type: type,
                  expr: expr
                });
            }
          }
          else
          {
            var expr:Null<Expr> = null;
            if (maybe(TKOp('=')))
            {
              nextToken();
              expr = parseExpr();
            }
            args.push(
              {
                name: name,
                opt: opt,
                expr: expr
              });
          }
        default:
          if (opt) error('Expected an identifier but got ${curToken.token.toString()}');
          firstExpr = parseExpr();
          ensure(TKPClosed);
          final maxPos:Int = curToken.pos.max;
          nextToken();
          return makeExpr(EParent(firstExpr), pos.min, maxPos);
      }

      while (true)
      {
        if (!maybe(TKComma)) break;
        nextToken();
        var argOpt:Bool = false;
        if (maybe(TKQuestion))
        {
          nextToken();
          argOpt = true;
        }
        var argName:String = switch (curToken.token)
        {
          case TKIdent(name):
            name;
          default:
            error('Unexpected ${curToken.token.toString()}');
        }
        nextToken();
        var argType:Null<ComplexType> = null;
        if (maybe(TKColon))
        {
          nextToken();
          argType = parseComplexType();
        }
        var argExpr:Null<Expr> = null;
        if (maybe(TKOp('=')))
        {
          nextToken();
          argExpr = parseExpr();
        }
        args.push(
          {
            name: argName,
            opt: argOpt,
            type: argType,
            expr: argExpr
          });
      }
    }

    ensure(TKPClosed);
    final maxPos:Int = curToken.pos.max;
    nextToken();

    if (args.length == 1 && !maybe(TKArrow)) return makeExpr(EParent(firstExpr), pos.min, maxPos);

    ensure(TKArrow);
    nextToken();

    var expr:Expr = parseLambdaBody();

    return makeExpr(EFunction(args, expr), pos.min, expr.pos.max);
  }

  function parseLambdaBody():Expr
  {
    final pos:Position = curToken.pos;
    var expr:Expr = parseExpr();
    switch (expr.expr)
    {
      case EObjectDecl([]):
        return makeExpr(EBlock([]), expr.pos.min, expr.pos.max);
      default:
    }
    return makeExpr(EReturn(expr), expr.pos.min, expr.pos.max);
  }

  function parseBrackets():Expr
  {
    final pos:Position = curToken.pos;
    ensure(TKBkOpen);
    nextToken();
    var exprs:Array<Expr> = [];
    while (true)
    {
      var expr:Expr = parseExpr();
      exprs.push(expr);
      if (!maybe(TKComma)) break;
      nextToken();
    }
    ensure(TKBkClosed);
    nextToken();

    return makeExpr(EArrayDecl(exprs), pos.min, curToken.pos.max);
  }

  function parseBraces():Expr
  {
    final pos:Position = curToken.pos;

    ensure(TKBrOpen);
    nextToken();

    if (maybe(TKBrClosed))
    {
      nextToken();
      return makeExpr(EObjectDecl([]), pos.min, curToken.pos.max);
    }

    var isObjectDecl:Bool = false;
    var previousToken:Null<Token> = curToken;

    var exprs:Array<Expr> = [];
    var fields:Array<ObjectField> = [];
    try
    {
      var expr:Expr = parseFullExpr();
      exprs.push(expr);
    }
    catch (e:ParserError)
    {
      switch (previousToken.token)
      {
        case TKIdent(name):
          if (!maybe(TKColon)) throw e;
          nextToken();
          var fieldExpr:Expr = parseExpr();
          fields.push({name: name, expr: fieldExpr});
          isObjectDecl = true;
        default:
          throw e;
      }
    }

    if (isObjectDecl)
    {
      var startLoop = false;
      if (maybe(TKComma))
      {
        nextToken();
        startLoop = true;
      }
      while (startLoop)
      {
        var fieldName:String = switch (curToken.token)
        {
          case TKIdent(name):
            name;
          default:
            error('Expected an identifier but got ${curToken.token.toString()}');
        }
        var fieldExpr:Expr = parseExpr();
        fields.push({name: fieldName, expr: fieldExpr});

        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKBrClosed);
      final maxPos:Int = curToken.pos.max;
      nextToken();

      return makeExpr(EObjectDecl(fields), pos.min, maxPos);
    }
    else
    {
      final startLoop:Bool = !maybe(TKBrClosed);
      var maxPos:Int = curToken.pos.max;
      while (startLoop)
      {
        var expr:Expr = parseFullExpr();
        exprs.push(expr);

        if (maybe(TKBrClosed))
        {
          maxPos = curToken.pos.max;
          break;
        }
      }
      nextToken();
      return makeExpr(EBlock(exprs), pos.min, maxPos);
    }
  }

  function parseIdent():Expr
  {
    final pos:Position = curToken.pos;
    final name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected identifier but found ${curToken.token.toString()}');
    };
    switch (name)
    {
      case 'true':
        nextToken();
        return makeExpr(EConst(CBool(true)), pos.min, pos.max);

      case 'false':
        nextToken();
        return makeExpr(EConst(CBool(false)), pos.min, pos.max);

      case 'null':
        nextToken();
        return makeExpr(EConst(CNull), pos.min, pos.max);

      case 'for':
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var name:String = switch (curToken.token)
        {
          case TKIdent(name):
            nextToken();
            name;
          default:
            error('Expected identifier but found ${curToken.token.toString()}');
        };
        ensure(TKIdent('in'));
        nextToken();
        var iterator:Expr = parseExpr();
        ensure(TKPClosed);
        nextToken();
        var expr:Expr = parseExpr();
        return makeExpr(EFor(name, iterator, expr), pos.min, expr.pos.max);

      case 'if':
        nextToken();
        return error('');

      case 'var':
        nextToken();
        var maxPos:Int = pos.max;
        var vars:Array<Var> = [];
        while (true)
        {
          final v = parseVar();

          vars.push(v.v);
          maxPos = v.pos.max;

          if (!maybe(TKComma)) break;
          nextToken();
        }

        return makeExpr(EVars(vars), pos.min, maxPos);

      default:
        nextToken();
        return makeExpr(EIdent(name), pos.min, pos.max);
    }
  }

  function parseVar():{v:Var, pos:Position}
  {
    var pos:Position = curToken.pos;
    var varName:String = switch (curToken.token)
    {
      case TKIdent(varName):
        varName;
      default:
        error('Expected variable name but found ${curToken.token.toString()}');
    }
    pos.max = curToken.pos.max;
    nextToken();

    var varType:Null<ComplexType> = null;
    if (maybe(TKColon))
    {
      nextToken();
      varType = parseComplexType();
    }

    var varExpr:Null<Expr> = null;
    if (maybe(TKOp('=')))
    {
      nextToken();
      varExpr = parseExpr();
      pos.max = varExpr.pos.max;
    }

    return {
      v:
        {
          name: varName,
          type: varType,
          expr: varExpr
        },
      pos: pos
    };
  }

  /**
   * @param checkForArrow Ignore this argument
   */
  function parseComplexType(checkForArrow:Bool = true):ComplexType
  {
    final pos:Position = curToken.pos;
    var type:ComplexType;

    switch (curToken.token)
    {
      case TKIdent(name):
        var maxPos:Int = pos.max;
        var typePack:Array<String> = [];
        var typeVarName:Null<String> = null;
        var startLoop:Bool = false;
        nextToken();
        if (maybe(TKColon))
        {
          nextToken();
          typeVarName = name;
          startLoop = true;
        }
        else
        {
          typePack.push(name);
          if (maybe(TKDot))
          {
            nextToken();
            startLoop = true;
          }
        }

        while (startLoop)
        {
          switch (curToken.token)
          {
            case TKIdent(path):
              maxPos = curToken.pos.max;
              typePack.push(path);
              nextToken();
              if (!maybe(TKDot)) break;
              nextToken();
            default:
              error('Expected type path but found ${curToken.token.toString()}');
          }
        }
        var typeName:String = typePack.pop();

        var typeParams:Array<ComplexType> = [];
        if (maybe(TKOp('<')))
        {
          nextToken();
          while (true)
          {
            typeParams.push(parseComplexType());
            if (!maybe(TKComma)) break;
            nextToken();
          }
          ensure(TKOp('>'));
          maxPos = curToken.pos.max;
          nextToken();
        }

        type = makeComplexType(TPath(
          {
            pack: typePack,
            name: typeName,
            params: typeParams
          }), pos.min, maxPos);

        if (typeVarName != null) type = makeComplexType(TNamed(typeVarName, type), type.pos.min, type.pos.max);

      case TKBrOpen:
        nextToken();
        var fields:Array<Anonymous> = [];
        var useVarStyle:Null<Bool> = null;

        while (true)
        {
          var fieldName:String;
          var fieldType:ComplexType;
          var fieldMeta:Array<Metadata> = [];
          var shouldBreak:Bool = false;

          while (true)
          {
            switch (curToken.token)
            {
              case TKMeta(_):
                fieldMeta.push(parseMetadata());
              default:
                break;
            }
          }

          if (useVarStyle == null) useVarStyle = maybe(TKIdent('var'));

          if (useVarStyle)
          {
            ensure(TKIdent('var'));
            nextToken();
            final v = parseVar();
            if (v.v.expr != null) error('Expression not allowed here', v.v.expr.pos);
            fieldName = v.v.name;
            if (v.v.type == null) error('Explicit type required for field $fieldName', v.pos);
            fieldType = v.v.type;
            ensure(TKSemicolon);
            nextToken();
            if (maybe(TKBrClosed)) shouldBreak = true;
          }
          else
          {
            if (maybe(TKQuestion))
            {
              fieldMeta.push({name: ':optional', params: []});
              nextToken();
            }

            fieldName = switch (curToken.token)
            {
              case TKIdent(name):
                name;
              default:
                error('Expected field name but found ${curToken.token.toString()}');
            };
            nextToken();

            ensure(TKColon);
            nextToken();

            fieldType = parseComplexType();

            if (!maybe(TKComma)) shouldBreak = true;
            else
              nextToken();
          }

          fields.push(
            {
              name: fieldName,
              type: fieldType,
              meta: fieldMeta
            });

          if (shouldBreak) break;
        }
        ensure(TKBrClosed);
        var maxPos:Int = curToken.pos.max;
        nextToken();

        type = makeComplexType(TAnonymous(fields), pos.min, maxPos);

      case TKPOpen:
        nextToken();
        var args:Array<ComplexType> = [];
        var hasMultipleTypes:Bool = false;
        var hasNamedType:Bool = false;
        while (true)
        {
          var arg:ComplexType = parseComplexType();
          args.push(arg);
          if (!maybe(TKComma)) break;
          nextToken();
          hasMultipleTypes = true;
        }
        ensure(TKPClosed);
        nextToken();

        if (hasMultipleTypes || hasNamedType)
        {
          if (!maybe(TKArrow)) error('Expected ${TKArrow.toString()} for a function type but got ${curToken.token.toString()}');
          nextToken();
          var ret:ComplexType = parseComplexType(false);
          return makeComplexType(TFunction(args, ret), pos.min, ret.pos.max);
        }

        type = makeComplexType(TParent(args[0]), pos.min, args[0].pos.max);

      case TKQuestion:
        nextToken();
        var innerType:ComplexType = parseComplexType(false);
        type = makeComplexType(TOptional(innerType), pos.min, innerType.pos.max);

      default:
        return error('Unexpected ${curToken.token.toString()}', pos);
    }

    if (checkForArrow && maybe(TKArrow))
    {
      nextToken();
      var args:Array<ComplexType> = [type];
      while (true)
      {
        var arg:ComplexType = parseComplexType(false);
        args.push(arg);
        if (!maybe(TKArrow)) break;
        nextToken();
      }
      var ret:ComplexType = args.pop();
      return makeComplexType(TFunction(args, ret), pos.min, ret.pos.max);
    }

    return type;
  }

  function parseMetadata():Metadata
  {
    var name:String = switch (curToken.token)
    {
      case TKMeta(name):
        name;
      default:
        error('Expected metadata but found ${curToken.token.toString()}');
    }
    nextToken();

    var params:Array<Expr> = [];
    if (maybe(TKPOpen))
    {
      nextToken();
      while (true)
      {
        final expr:Expr = parseExpr();
        params.push(expr);
        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKPClosed);
      nextToken();
    }

    return {name: name, params: params};
  }

  function parseArray(expr:Expr):Expr
  {
    if (!maybe(TKBkOpen)) return expr;
    nextToken();
    var index:Expr = parseExpr();
    ensure(TKBkClosed);
    final maxPos:Int = curToken.pos.max;
    nextToken();
    return makeExpr(EArray(expr, index), expr.pos.min, maxPos);
  }

  function parseBinop(exprPrecedence:Int, leftHandSide:Expr):Expr
  {
    while (true)
    {
      final precedence:Int = getPrecedence();

      if (precedence < exprPrecedence) return leftHandSide;

      final op:String = switch (curToken.token)
      {
        case TKOp(op):
          op;
        default: error('Expected binary operator but found ${curToken.token.toString()}');
      };
      nextToken();

      var rightHandSide:Expr = parsePrimary();

      final nextPrecedence:Int = getPrecedence();
      final isRightAssociative:Bool = RIGHT_ASSOCIATIVE.contains(op);

      if (precedence < nextPrecedence || isRightAssociative) rightHandSide = parseBinop(precedence + (isRightAssociative ? 0 : 1), rightHandSide);

      leftHandSide = makeExpr(EBinop(op, leftHandSide, rightHandSide), leftHandSide.pos.min, rightHandSide.pos.max);
    }
  }

  function getPrecedence():Int
  {
    switch (curToken.token)
    {
      case TKOp(op):
        return BINOP_PRECEDENCE.get(op) ?? error('Unknown binary operator ${op}');
      default:
        return -1;
    }
  }

  function nextToken():Void
  {
    curToken = lexer.nextToken();
  }

  function ensure(token:TokenDef):Void
  {
    if (!Type.enumEq(curToken.token, token)) error('Expected ${token.toString()} but found ${curToken.token.toString()}');
  }

  function maybe(token:TokenDef):Bool
  {
    return Type.enumEq(curToken.token, token);
  }

  function error(message:String, ?pos:Position):Dynamic
  {
    throw new ParserError(message, pos ?? curToken.pos, source);
  }

  function makeExpr(expr:ExprDef, min:Int, max:Int):Expr
  {
    return {
      expr: expr,
      pos:
        {
          min: min,
          max: max,
          origin: origin
        }
    };
  }

  function makeComplexType(type:ComplexTypeDef, min:Int, max:Int):ComplexType
  {
    return {
      type: type,
      pos:
        {
          min: min,
          max: max,
          origin: origin
        }
    };
  }
}

class ParserError extends haxe.Exception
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
      if (source.charAt(i) == '\n')
      {
        if (i < pos.min)
        {
          minLine++;
          lineStart = i + 1;
        }
        if (i < pos.max) maxLine++;
      }
      if (i < pos.min) squigglyOffset++;
    }

    var minChar:Int = pos.min - lineStart + 1;
    var maxChar:Int = pos.max - lineStart + 1;

    if (minLine != maxLine)
    {
      return '${pos.origin}:${minLine}: lines ${minLine}-${maxLine} : ${message}';
    }
    var squigglyLine:String = ''.rpad(' ', squigglyOffset) + '~';
    return '${pos.origin}:${minLine}: characters ${minChar}-${maxChar} : ${message}\n${source.split('\n')[minLine - 1]}\n${squigglyLine}';
  }
}
