package iscript;

import iscript.Expr;

using iscript.Tools;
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
  var curPack:Array<String>;

  public function new() {}

  /**
   * Parse the given source code and return the parsed module.
   * @param source The source code to parse.
   * @throws ParserError If an error occurs during parsing.
   * @param origin The origin for error reporting, defaults to 'iscript'.
   * @return The module
   */
  public function parse(source:String, origin:String = 'iscript'):Module
  {
    this.source = source;
    this.origin = origin;

    lexer = new Lexer(source, origin);
    curPack = [];

    var types:Array<ModuleType> = [];

    nextToken();
    while (curToken.token != TKEof)
    {
      var type:ModuleType = parseModuleType();
      types.push(type);
    }

    return {
      source: source,
      pack: curPack,
      types: types
    };
  }

  function parseModuleType():ModuleType
  {
    var meta:Metadata = [];
    while (true)
    {
      switch (curToken.token)
      {
        case TKMeta(_):
          meta.push(parseMetadata());
        default:
          break;
      }
    }

    switch (curToken.token)
    {
      case TKIdent('package'):
        return parsePackage();

      case TKIdent('import'):
        return parseImport();

      case TKIdent('class'):
        return parseClassType(meta);

      case TKIdent('enum'):
        return parseEnumType(meta);

      case TKIdent('typedef'):
        return parseTypedef();

      default:
        return error('Unexpected ${curToken.token.toString()}');
    }
  }

  function parsePackage():ModuleType
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKIdent('package'));
    nextToken();
    var pack:Array<String> = [];
    while (!maybe(TKSemicolon))
    {
      switch (curToken.token)
      {
        case TKIdent(name):
          if (name != name.toLowerCase()) return error('Package needs to be lower case');
          pack.push(name);
          nextToken();
          if (!maybe(TKDot)) break;
          nextToken();
        default:
          error('Unexpected ${curToken.token.toString()}');
      }
    }
    ensure(TKSemicolon);
    pos.max = curToken.pos.max;
    nextToken();
    curPack = pack;
    return makeModuleType(MTPackage(pack), pos.min, pos.max);
  }

  function parseImport():ModuleType
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKIdent('import'));
    nextToken();
    var path:Array<String> = [];
    var star:Bool = false;
    var name:Null<String> = null;
    while (!maybe(TKSemicolon))
    {
      switch (curToken.token)
      {
        case TKIdent(name):
          path.push(name);
          nextToken();
          if (!maybe(TKDot)) break;
          nextToken();
          if (maybe(TKOp('*')))
          {
            nextToken();
            star = true;
            break;
          }
        default:
          error('Unexpected ${curToken.token.toString()}');
      }
    }
    if (path.length == 0) return error('Import needs a type path');
    if (maybe(TKIdent('as')) && !star)
    {
      nextToken();
      name = switch (curToken.token)
      {
        case TKIdent(name):
          name;
        default:
          error('Expected a name but got ${curToken.token.toString()}');
      }
      nextToken();
    }
    ensure(TKSemicolon);
    pos.max = curToken.pos.max;
    nextToken();
    return makeModuleType(MTImport(path, star, name), pos.min, pos.max);
  }

  function parseClassType(meta:Metadata):ModuleType
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKIdent('class'));
    nextToken();
    var name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected an identifier but got ${curToken.token.toString()}');
    }
    if (name.charAt(0) != name.charAt(0).toUpperCase()) error('Type name must start with an upper case letter');
    nextToken();
    var params:Array<TypeParam> = parseDeclaredParams();
    var superClass:Null<TypePath> = null;
    if (maybe(TKIdent('extends')))
    {
      nextToken();
      superClass = parseTypePath();
    }
    var interfaces:Array<TypePath> = [];
    while (maybe(TKIdent('implements')))
    {
      nextToken();
      interfaces.push(parseTypePath());
    }
    ensure(TKBrOpen);
    nextToken();
    var members:Array<ClassField> = [];
    var statics:Array<ClassField> = [];
    while (true)
    {
      var meta:Metadata = [];
      while (true)
      {
        switch (curToken.token)
        {
          case TKMeta(_):
            meta.push(parseMetadata());
          default:
            break;
        }
      }
      var access:Array<Access> = parseAccess();

      switch (curToken.token)
      {
        case TKIdent('var'):
          var field:ClassField = parseClassVar(false, access, meta);
          if (field.access.contains(AStatic)) statics.push(field);
          else
            members.push(field);

        case TKIdent('function'):
          var field:ClassField = parseClassFunction(access, meta);
          if (field.access.contains(AStatic)) statics.push(field);
          else
            members.push(field);

        case TKBrClosed:
          break;

        default:
          if (access.contains(AFinal))
          {
            var field:ClassField = parseClassVar(true, access, meta);
            if (field.access.contains(AStatic)) statics.push(field);
            else
              members.push(field);
          }
          else
          {
            error('Unexpected ${curToken.token.toString()}');
          }
      }
    }
    ensure(TKBrClosed);
    pos.max = curToken.pos.max;
    nextToken();
    return {
      type: MTClass(
        {
          pack: curPack,
          name: name,
          params: params,
          superClass: superClass,
          interfaces: interfaces,
          members: members,
          statics: statics,
          meta: meta
        }),
      pos: pos
    };
  }

  function parseAccess():Array<Access>
  {
    var access:Array<Access> = [];
    while (true)
    {
      switch (curToken.token)
      {
        case TKIdent('private'):
          if (access.contains(APrivate)) error('Duplicate access modifier private');
          if (access.contains(APublic)) error('access modifier private conflics with access modifier public');
          access.push(APrivate);

        case TKIdent('public'):
          if (access.contains(APublic)) error('Duplicate access modifier public');
          if (access.contains(APrivate)) error('access modifier public conflics with access modifier private');
          access.push(APublic);

        case TKIdent('static'):
          if (access.contains(AStatic)) error('Duplicate access modifier static');
          access.push(AStatic);

        case TKIdent('extern'):
          if (access.contains(AExtern)) error('Duplicate access modifier extern');
          access.push(AExtern);

        case TKIdent('inline'):
          if (access.contains(AInline)) error('Duplicate access modifier inline');
          access.push(AInline);

        case TKIdent('macro'):
          if (access.contains(AMacro)) error('Duplicate access modifier macro');
          access.push(AMacro);

        case TKIdent('dynamic'):
          if (access.contains(ADynamic)) error('Duplicate access modifier dynamic');
          access.push(ADynamic);

        case TKIdent('override'):
          if (access.contains(AOverride)) error('Duplicate access modifier override');
          access.push(AOverride);

        case TKIdent('final'):
          if (access.contains(AFinal)) error('Duplicate access modifier final');
          access.push(AFinal);

        default:
          return access;
      }
      nextToken();
    }
  }

  function parseClassVar(isFinal:Bool, access:Array<Access>, meta:Metadata):ClassField
  {
    var pos:Position = Reflect.copy(curToken.pos);
    if (!isFinal)
    {
      ensure(TKIdent('var'));
      nextToken();
    }

    var name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected an identifier but got ${curToken.token.toString()}');
    }
    pos.max = curToken.pos.max;
    nextToken();

    var getter:String = 'default';
    var setter:String = 'default';
    if (maybe(TKPOpen))
    {
      nextToken();
      switch (curToken.token)
      {
        case TKIdent(name):
          getter = name;
        default:
          error('Expected an identifier but got ${curToken.token.toString()}');
      }
      nextToken();
      ensure(TKComma);
      nextToken();
      switch (curToken.token)
      {
        case TKIdent(name):
          setter = name;
        default:
          error('Expected an identifier but got ${curToken.token.toString()}');
      }
      nextToken();
      ensure(TKPClosed);
      pos.max = curToken.pos.max;
      nextToken();
    }

    var type:Null<ComplexType> = null;
    if (maybe(TKColon))
    {
      nextToken();
      type = parseComplexType();
      pos.max = type.pos.max;
    }

    var expr:Null<Expr> = null;
    if (maybe(TKOp('=')))
    {
      nextToken();
      expr = parseExpr();
      pos.max = expr.pos.max;
    }

    if (expr == null || !isBlock(expr))
    {
      ensure(TKSemicolon);
      pos.max = curToken.pos.max;
      nextToken();
    }

    return makeClassField(name, CFVar(getter, setter, type, expr), access, meta, pos.min, pos.max);
  }

  function parseClassFunction(access:Array<Access>, meta:Metadata):ClassField
  {
    var pos = curToken.pos;
    ensure(TKIdent('function'));
    nextToken();

    var name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected an indentifier but got ${curToken.token.toString()}');
    }
    nextToken();

    var params:Array<TypeParam> = parseDeclaredParams();

    var args:Array<Argument> = [];
    ensure(TKPOpen);
    nextToken();
    while (!maybe(TKPClosed))
    {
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
          error('Expected an identifier but got ${curToken.token.toString()}');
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

      if (!maybe(TKComma)) break;
      nextToken();
    }
    ensure(TKPClosed);
    nextToken();

    var ret:Null<ComplexType> = null;
    if (maybe(TKColon))
    {
      nextToken();
      ret = parseComplexType();
    }

    var expr:Expr = parseFullExpr();
    pos.max = expr.pos.max;

    return makeClassField(name, CFFunction(args, expr, params, ret), access, meta, pos.min, pos.max);
  }

  function parseEnumType(meta:Metadata):ModuleType
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKIdent('enum'));
    nextToken();

    var name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected an identifier but got ${curToken.token.toString()}');
    }
    if (name.charAt(0) != name.charAt(0).toUpperCase()) error('Type must start with an upper case letter');
    nextToken();

    var params:Array<ComplexType> = parseDefinedParams().r;

    var fields:Array<EnumField> = [];
    ensure(TKBrOpen);
    nextToken();
    while (!maybe(TKBrClosed))
    {
      var enumName:String = switch (curToken.token)
      {
        case TKIdent(name):
          name;
        default:
          error('Expected an identifier but got ${curToken.token.toString()}');
      }
      nextToken();

      var enumArgs:Array<EnumArgument> = [];
      if (maybe(TKPOpen))
      {
        nextToken();
        while (!maybe(TKPClosed))
        {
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
              error('Expected an identifier but got ${curToken.token.toString()}');
          }
          nextToken();

          ensure(TKColon);
          nextToken();

          var argType:ComplexType = parseComplexType();

          enumArgs.push(
            {
              name: argName,
              type: argType,
              opt: argOpt
            });

          if (!maybe(TKComma)) break;
          nextToken();
        }
        ensure(TKPClosed);
        nextToken();
      }

      ensure(TKSemicolon);
      nextToken();

      fields.push(
        {
          name: enumName,
          args: enumArgs
        });
    }
    ensure(TKBrClosed);
    nextToken();

    return makeModuleType(MTEnum(
      {
        pack: curPack,
        name: name,
        params: params,
        fields: fields,
        meta: meta
      }), pos.min, pos.max);
  }

  function parseTypedef():ModuleType
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKIdent('typedef'));
    nextToken();
    var name:String = switch (curToken.token)
    {
      case TKIdent(name):
        name;
      default:
        error('Expected a name but got ${curToken.token.toString()}');
    }
    if (name.charAt(0) != name.charAt(0).toUpperCase()) error('Type name must start with an upper case letter');
    nextToken();
    var params:Array<ComplexType> = parseDefinedParams().r;
    ensure(TKOp('='));
    nextToken();
    var type:ComplexType = parseComplexType();
    pos.max = type.pos.max;
    if (maybe(TKSemicolon))
    {
      pos.max = curToken.pos.max;
      nextToken();
    }
    return makeModuleType(MTTypedef(
      {
        pack: curPack,
        name: name,
        params: params,
        type: type
      }), pos.min, pos.max);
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

      case EWhile(_, expr, doWhile):
        return doWhile ? false : isBlock(expr);

      case ESwitch(_, _, _):
        return true;

      case ETry(_, _, catchExpr, _):
        return isBlock(catchExpr);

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

    var expr:Expr = parseBinopMaybe(0, expr);

    var expr:Expr = parseTernaryMaybe(expr);

    return expr;
  }

  function parsePrimary():Expr
  {
    var expr:Expr = switch (curToken.token)
    {
      case TKInt(_):
        parseInt();

      case TKFloat(_):
        parseFloat();

      case TKDoubleQuote:
        parseString();

      case TKSingleQuote:
        parseFormattedString();

      case TKIdent(_):
        parseIdent();

      case TKPOpen:
        parseParent();

      case TKBkOpen:
        parseBrackets();

      case TKBrOpen:
        parseBraces();

      case TKOp(_):
        parseUnopPrefix();

      case TKMeta(_):
        parseMetaExpr();

      default:
        error('Unexpected ${curToken.token.toString()}');
    }

    switch (expr.expr)
    {
      case EBlock(_):
        return expr;
      default:
    }

    var expr:Expr = parsePostfixMaybe(expr);

    var expr:Expr = parseFieldMaybe(expr);

    return expr;
  }

  function parseInt():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    switch (curToken.token)
    {
      case TKInt(value):
        nextToken();
        return makeExpr(EConst(CInt(Std.parseInt(value))), pos.min, pos.max);
      default:
        return error('Expected an integer but got ${curToken.token.toString()}');
    }
  }

  function parseFloat():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    switch (curToken.token)
    {
      case TKFloat(value):
        nextToken();
        return makeExpr(EConst(CFloat(Std.parseFloat(value))), pos.min, pos.max);
      default:
        return error('Expected a float but got ${curToken.token.toString()}');
    }
  }

  function parseString():Expr
  {
    ensure(TKDoubleQuote);
    var pos:Position = Reflect.copy(curToken.pos);
    nextToken();
    switch (curToken.token)
    {
      case TKString(value):
        nextToken();
        ensure(TKDoubleQuote);
        pos.max = curToken.pos.max;
        nextToken();
        return makeExpr(EConst(CString(value)), pos.min, pos.max);
      default:
        return error('Expected a string but got ${curToken.token.toString()}');
    }
  }

  function parseFormattedString():Expr
  {
    ensure(TKSingleQuote);
    var pos:Position = Reflect.copy(curToken.pos);
    nextToken();
    var expr:Null<Expr> = null;
    var string:String = '';
    while (!maybe(TKSingleQuote))
    {
      switch (curToken.token)
      {
        case TKString(value):
          string += value;
          pos.max = curToken.pos.max;
          nextToken();

        case TKDollar:
          if (string.length > 0 || expr == null)
          {
            var stringExpr:Expr = makeExpr(EConst(CString(string)), pos.min, pos.max);
            if (expr == null) expr = stringExpr;
            else
              expr = makeExpr(EBinop('+', expr, stringExpr), expr.pos.min, pos.max);
          }
          string = '';
          nextToken();
          if (maybe(TKBrOpen))
          {
            nextToken();
            var formatExpr:Expr = parseExpr();
            ensure(TKBrClosed);
            pos.max = curToken.pos.max;
            nextToken();
            expr = makeExpr(EBinop('+', expr, makeExpr(EParent(formatExpr), formatExpr.pos.min, formatExpr.pos.max)), expr.pos.min, pos.max);
          }
          else
          {
            var identExpr:Expr = parseIdent();
            switch (identExpr.expr)
            {
              case EIdent(_):
              default:
                error('Expected an identifier', identExpr.pos);
            }
            pos.max = identExpr.pos.max;
            expr = makeExpr(EBinop('+', expr, identExpr), expr.pos.min, pos.max);
          }

        default:
          return error('Unexpected ${curToken.token.toString()}');
      }
    }
    pos.max = curToken.pos.max;
    nextToken();

    if (string.length == 0 && expr != null) return expr;

    var stringExpr:Expr = makeExpr(EConst(CString(string)), pos.min, pos.max);
    return expr != null ? makeExpr(EBinop('+', expr, stringExpr), expr.pos.min, pos.max) : stringExpr;
  }

  function parseIdent():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    var name:String = switch (curToken.token)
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

      case 'break':
        nextToken();
        return makeExpr(EBreak, pos.min, pos.max);

      case 'continue':
        nextToken();
        return makeExpr(EContinue, pos.min, pos.max);

      case 'for':
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var varName:String = switch (curToken.token)
        {
          case TKIdent(varName):
            nextToken();
            varName;
          default:
            error('Expected identifier but found ${curToken.token.toString()}');
        };
        ensure(TKIdent('in'));
        nextToken();
        var iterator:Expr = parseExpr();
        ensure(TKPClosed);
        nextToken();
        var expr:Expr = parseExpr();
        return makeExpr(EFor(varName, iterator, expr), pos.min, expr.pos.max);

      case 'if':
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var cond:Expr = parseExpr();
        ensure(TKPClosed);
        nextToken();
        var expr1:Expr = parseExpr();
        if (maybe(TKSemicolon))
        {
          expr1 = makeExpr(EBlock([expr1]), expr1.pos.min, expr1.pos.max);
          nextToken();
        }
        var expr2:Null<Expr> = null;
        if (maybe(TKIdent('else')))
        {
          nextToken();
          expr2 = parseExpr();
        }
        return makeExpr(EIf(cond, expr1, expr2), pos.min, expr2?.pos.max ?? expr1.pos.max);

      case 'do':
        nextToken();
        var expr:Expr = parseExpr();
        ensure(TKIdent('while'));
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var cond:Expr = parseExpr();
        ensure(TKPClosed);
        pos.max = curToken.pos.max;
        nextToken();
        return makeExpr(EWhile(cond, expr, true), pos.min, pos.max);

      case 'while':
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var cond:Expr = parseExpr();
        ensure(TKPClosed);
        nextToken();
        var expr:Expr = parseExpr();
        return makeExpr(EWhile(cond, expr, false), pos.min, expr.pos.max);

      case 'switch':
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var expr:Expr = parseExpr();
        ensure(TKPClosed);
        nextToken();

        ensure(TKBrOpen);
        nextToken();
        var cases:Array<Case> = [];
        var defaultExpr:Null<Expr> = null;
        while (!maybe(TKBrClosed))
        {
          if (maybe(TKIdent('default')))
          {
            if (defaultExpr != null) error('Duplicate default');
            nextToken();
            ensure(TKColon);
            nextToken();
            var exprs:Array<Expr> = [];
            while (!maybe(TKBrClosed) && !maybe(TKIdent('case')) && !maybe(TKIdent('default')))
            {
              var expr1:Expr = parseFullExpr();
              exprs.push(expr1);
            }
            var exprPosMin:Int = exprs.length > 0 ? exprs[0].pos.min : pos.min;
            var exprPosMax:Int = exprs.length > 0 ? exprs[exprs.length - 1].pos.max : pos.max;
            defaultExpr = makeExpr(EBlock(exprs), exprPosMin, exprPosMax);
          }
          else if (maybe(TKIdent('case')))
          {
            nextToken();
            var values:Array<Expr> = [];
            while (true)
            {
              var value:Expr = parseExpr();
              values.push(value);
              if (!maybe(TKOp('|'))) break;
              nextToken();
            }
            var guard:Null<Expr> = null;
            if (maybe(TKIdent('if')))
            {
              nextToken();
              ensure(TKPOpen);
              nextToken();
              guard = parseExpr();
              ensure(TKPClosed);
              nextToken();
            }
            ensure(TKColon);
            nextToken();
            var exprs:Array<Expr> = [];
            while (!maybe(TKBrClosed) && !maybe(TKIdent('case')) && !maybe(TKIdent('default')))
            {
              var expr1:Expr = parseFullExpr();
              exprs.push(expr1);
            }
            var exprPosMin:Int = exprs.length > 0 ? exprs[0].pos.min : pos.min;
            var exprPosMax:Int = exprs.length > 0 ? exprs[exprs.length - 1].pos.max : pos.max;
            var caseExpr:Expr = makeExpr(EBlock(exprs), exprPosMin, exprPosMax);
            cases.push(
              {
                values: values,
                expr: caseExpr,
                guard: guard
              });
          }
          else
          {
            error('Expected case or default but got ${curToken.token.toString()}');
          }
        }
        ensure(TKBrClosed);
        pos.max = curToken.pos.max;
        nextToken();

        return makeExpr(ESwitch(expr, cases, defaultExpr), pos.min, pos.max);

      case 'var':
        nextToken();
        var vars:Array<Var> = [];
        while (true)
        {
          var v = parseVar();

          vars.push(v.v);
          pos.max = v.pos.max;

          if (!maybe(TKComma)) break;
          nextToken();
        }

        return makeExpr(EVars(vars), pos.min, pos.max);

      case 'return':
        nextToken();
        var expr:Null<Expr> = null;
        if (!maybe(TKSemicolon))
        {
          expr = parseExpr();
        }
        return makeExpr(EReturn(expr), pos.min, expr != null ? expr.pos.max : pos.max);

      case 'throw':
        nextToken();
        var expr:Expr = parseExpr();
        return makeExpr(EThrow(expr), pos.min, expr.pos.max);

      case 'try':
        nextToken();
        var expr:Expr = parseExpr();

        ensure(TKIdent('catch'));
        nextToken();
        ensure(TKPOpen);
        nextToken();
        var name:String = switch (curToken.token)
        {
          case TKIdent(name):
            name;
          default:
            error('Expected an identifier but got ${curToken.token.toString()}');
        }
        nextToken();
        var type:Null<ComplexType> = null;
        if (maybe(TKColon))
        {
          nextToken();
          type = parseComplexType();
        }
        ensure(TKPClosed);
        nextToken();
        var catchExpr:Expr = parseExpr();

        return makeExpr(ETry(expr, name, catchExpr, type), pos.min, catchExpr.pos.max);

      case 'function':
        nextToken();
        var name:Null<String> = switch (curToken.token)
        {
          case TKIdent(name):
            nextToken();
            name;
          default:
            null;
        }

        ensure(TKPOpen);
        nextToken();
        var args:Array<Argument> = [];
        while (!maybe(TKPClosed))
        {
          var argOpt:Bool = false;
          if (maybe(TKQuestion))
          {
            nextToken();
            argOpt = true;
          }
          var argName:String = switch (curToken.token)
          {
            case TKIdent(name):
              nextToken();
              name;
            default:
              error('Expected an argument name but got ${curToken.token.toString()}', curToken.pos);
          }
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

          if (!maybe(TKComma)) break;
          nextToken();
        }
        ensure(TKPClosed);
        nextToken();

        var ret:Null<ComplexType> = null;
        if (maybe(TKColon))
        {
          nextToken();
          ret = parseComplexType();
        }

        var expr:Expr = parseExpr();

        return makeExpr(EFunction(args, expr, name, ret), pos.min, expr.pos.max);

      case 'new':
        nextToken();
        var path:TypePath = parseTypePath();

        ensure(TKPOpen);
        nextToken();
        var args:Array<Expr> = [];
        while (!maybe(TKPClosed))
        {
          var arg:Expr = parseExpr();
          args.push(arg);
          if (!maybe(TKComma)) break;
          nextToken();
        }
        ensure(TKPClosed);
        pos.max = curToken.pos.max;
        nextToken();

        return makeExpr(ENew(path, args), pos.min, pos.max);

      default:
        nextToken();
        return makeExpr(EIdent(name), pos.min, pos.max);
    }
  }

  function parseParent():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKPOpen);
    nextToken();

    var isEmpty:Bool = maybe(TKPClosed);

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
      var a = 5;
      switch (curToken.token)
      {
        case TKIdent(name):
          firstExpr = parseExpr();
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
            switch (firstExpr.expr)
            {
              case EBinop('=', _, expr2):
                args.push(
                  {
                    name: name,
                    opt: opt,
                    expr: expr2
                  });
              case EIdent(name):
                args.push(
                  {
                    name: name,
                    opt: opt
                  });
              default:
                ensure(TKPClosed);
                pos.max = curToken.pos.max;
                nextToken();
                return makeExpr(EParent(firstExpr), pos.min, pos.max);
            }
          }
        default:
          if (opt) error('Expected an identifier but got ${curToken.token.toString()}');
          firstExpr = parseExpr();
          ensure(TKPClosed);
          pos.max = curToken.pos.max;
          nextToken();
          return makeExpr(EParent(firstExpr), pos.min, pos.max);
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
    pos.max = curToken.pos.max;
    nextToken();

    if (args.length == 1 && !maybe(TKArrow)) return makeExpr(EParent(firstExpr), pos.min, pos.max);

    ensure(TKArrow);
    nextToken();

    var expr:Expr = parseLambdaBody();

    return makeExpr(EFunction(args, expr), pos.min, expr.pos.max);
  }

  function parseBrackets():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    ensure(TKBkOpen);
    nextToken();
    var exprs:Array<Expr> = [];
    var isListComp:Bool = false;
    while (true)
    {
      var expr:Expr = parseExpr();
      switch (expr.expr)
      {
        case EFor(_, _, _):
          if (exprs.length > 0) error('List comprehension only works with a singular for loop in the array', expr.pos);
          exprs.push(parseListComprehension(expr));
          isListComp = true;
          break;
        default:
          exprs.push(expr);
      }
      if (!maybe(TKComma)) break;
      nextToken();
    }
    ensure(TKBkClosed);
    nextToken();

    if (isListComp) return exprs[0];
    else
      return makeExpr(EArrayDecl(exprs), pos.min, curToken.pos.max);
  }

  function parseBraces():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);

    ensure(TKBrOpen);
    nextToken();

    if (maybe(TKBrClosed))
    {
      nextToken();
      return makeExpr(EObjectDecl([]), pos.min, curToken.pos.max);
    }

    var isObjectDecl:Bool = false;
    var previousToken:Token = curToken;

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
      pos.max = curToken.pos.max;
      nextToken();

      return makeExpr(EObjectDecl(fields), pos.min, pos.max);
    }
    else
    {
      var startLoop:Bool = !maybe(TKBrClosed);
      pos.max = curToken.pos.max;
      while (startLoop)
      {
        var expr:Expr = parseFullExpr();
        exprs.push(expr);

        if (maybe(TKBrClosed))
        {
          pos.max = curToken.pos.max;
          break;
        }
      }
      nextToken();
      return makeExpr(EBlock(exprs), pos.min, pos.max);
    }
  }

  function parseUnopPrefix():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    var op:String = switch (curToken.token)
    {
      case TKOp(op):
        if (['-', '!', '~', '--', '++'].contains(op)) op else error('Unexpected ${curToken.token.toString()}');
      default:
        error('Unexpected ${curToken.token.toString()}');
    }
    nextToken();
    var expr:Expr = parsePrimary();
    return makeExpr(EUnop(op, false, expr), pos.min, expr.pos.max);
  }

  function parseMetaExpr():Expr
  {
    var pos:Position = Reflect.copy(curToken.pos);
    var name:String = switch (curToken.token)
    {
      case TKMeta(name):
        name;
      default:
        error('Expected metadata but got ${curToken.token.toString()}');
    }
    nextToken();
    var args:Array<Expr> = [];
    if (maybe(TKPOpen))
    {
      nextToken();
      while (!maybe(TKPClosed))
      {
        var argExpr:Expr = parseExpr();
        args.push(argExpr);
        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKPClosed);
      nextToken();
    }
    var expr:Expr = parseExpr();
    return makeExpr(EMeta(name, args, expr), pos.min, expr.pos.max);
  }

  function parseTernaryMaybe(expr:Expr):Expr
  {
    if (!maybe(TKQuestion)) return expr;
    nextToken();

    var eif:Expr = parseExpr();

    ensure(TKColon);
    nextToken();

    var eelse:Expr = parseExpr();

    return makeExpr(ETernary(expr, eif, eelse), expr.pos.min, eelse.pos.max);
  }

  function parseLambdaBody():Expr
  {
    var expr:Expr = parseExpr();
    switch (expr.expr)
    {
      case EObjectDecl([]):
        return makeExpr(EBlock([]), expr.pos.min, expr.pos.max);
      default:
    }
    return makeExpr(EReturn(expr), expr.pos.min, expr.pos.max);
  }

  function parseListComprehension(expr:Expr):Expr
  {
    switch (expr.expr)
    {
      case EFor(name, it, expr1):
        var blockExpr:Expr =
          {
            var varExpr:Expr =
              {
                var arrayExpr:Expr = makeExpr(EArrayDecl([]), expr.pos.min, expr.pos.max);
                var listCompVar:Var = {name: '__listCompArray__', expr: arrayExpr}
                makeExpr(EVars([listCompVar]), expr.pos.min, expr.pos.max);
              }

            var forExpr:Expr =
              {
                var pushExpr:Expr =
                  {
                    var identExpr:Expr = makeExpr(EIdent('__listCompArray__'), expr.pos.min, expr.pos.max);
                    var fieldExpr:Expr = makeExpr(EField(identExpr, 'push', false), expr.pos.min, expr.pos.max);
                    makeExpr(ECall(fieldExpr, [expr1]), expr.pos.min, expr.pos.max);
                  }
                makeExpr(EFor(name, it, pushExpr), expr.pos.min, expr.pos.max);
              }

            var identExpr:Expr = makeExpr(EIdent('__listCompArray__'), expr.pos.min, expr.pos.max);

            makeExpr(EBlock([varExpr, forExpr, identExpr]), expr.pos.min, expr.pos.max);
          }
        return makeExpr(EParent(blockExpr), expr.pos.min, expr.pos.max);

      default:
        return error('Expected a for loop', expr.pos);
    }
    return null;
  }

  function parseVar():{v:Var, pos:Position}
  {
    var pos:Position = Reflect.copy(curToken.pos);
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
    var pos:Position = Reflect.copy(curToken.pos);
    var type:ComplexType;

    switch (curToken.token)
    {
      case TKIdent(name):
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
              pos.max = curToken.pos.max;
              typePack.push(path);
              nextToken();
              if (!maybe(TKDot)) break;
              nextToken();
            default:
              error('Expected type path but found ${curToken.token.toString()}');
          }
        }
        var typeName:String = typePack.pop();

        var typeParams = parseDefinedParams();
        if (typeParams.r.length > 0) pos.max = typeParams.pos.max;

        type = makeComplexType(CTPath(
          {
            pack: typePack,
            name: typeName,
            params: typeParams.r
          }), pos.min, pos.max);

        if (typeVarName != null) type = makeComplexType(CTNamed(typeVarName, type), type.pos.min, type.pos.max);

      case TKBrOpen:
        nextToken();
        var fields:Array<Anonymous> = [];
        var useVarStyle:Null<Bool> = null;

        while (true)
        {
          var fieldName:String;
          var fieldType:ComplexType;
          var fieldMeta:Metadata = [];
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
            var v = parseVar();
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
        pos.max = curToken.pos.max;
        nextToken();

        type = makeComplexType(CTAnonymous(fields), pos.min, pos.max);

      case TKPOpen:
        nextToken();
        var args:Array<ComplexType> = [];
        var hasMultipleTypes:Bool = false;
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

        if (hasMultipleTypes)
        {
          if (!maybe(TKArrow)) error('Expected ${TKArrow.toString()} for a function type but got ${curToken.token.toString()}');
          nextToken();
          var ret:ComplexType = parseComplexType(false);
          return makeComplexType(CTFunction(args, ret), pos.min, ret.pos.max);
        }

        type = makeComplexType(CTParent(args[0]), pos.min, args[0].pos.max);

      case TKQuestion:
        nextToken();
        var innerType:ComplexType = parseComplexType(false);
        type = makeComplexType(CTOptional(innerType), pos.min, innerType.pos.max);

      default:
        return error('Unexpected ${curToken.token.toString()}');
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
      return makeComplexType(CTFunction(args, ret), pos.min, ret.pos.max);
    }

    return type;
  }

  function parseMetadata():MetadataEntry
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
        var expr:Expr = parseExpr();
        params.push(expr);
        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKPClosed);
      nextToken();
    }

    return {name: name, params: params};
  }

  function parseFieldMaybe(expr:Expr):Expr
  {
    var pos:Position = Reflect.copy(expr.pos);
    if (!maybe(TKDot) && !maybe(TKQuestionDot)) return expr;
    var isSafe:Bool = maybe(TKQuestionDot);
    nextToken();
    var fieldExpr:Expr = expr;
    while (true)
    {
      switch (curToken.token)
      {
        case TKIdent(name):
          var identExpr:Expr = parseIdent();
          fieldExpr = makeExpr(EField(fieldExpr, name, isSafe), pos.min, identExpr.pos.max);
          fieldExpr = parsePostfixMaybe(fieldExpr);
        default:
          error('Expected a field name but got ${curToken.token.toString()}');
      }
      if (!maybe(TKDot) && !maybe(TKQuestionDot)) break;
      isSafe = maybe(TKQuestionDot);
      nextToken();
    }
    return fieldExpr;
  }

  function parsePostfixMaybe(expr:Expr):Expr
  {
    var pos:Position = Reflect.copy(expr.pos);
    var postfixExpr:Expr = expr;
    while (true)
    {
      if (maybe(TKPOpen)) // Function call
      {
        nextToken();
        var args:Array<Expr> = [];
        while (!maybe(TKPClosed))
        {
          var arg:Expr = parseExpr();
          args.push(arg);
          if (!maybe(TKComma)) break;
          nextToken();
        }
        ensure(TKPClosed);
        pos.max = curToken.pos.max;
        nextToken();
        postfixExpr = makeExpr(ECall(postfixExpr, args), pos.min, pos.max);
      }
      else if (maybe(TKBkOpen)) // Array access
      {
        nextToken();
        var index:Expr = parseExpr();
        ensure(TKBkClosed);
        pos.max = curToken.pos.max;
        nextToken();
        postfixExpr = makeExpr(EArray(postfixExpr, index), pos.min, pos.max);
      }
      else
      {
        break;
      }
    }

    var op:String = switch (curToken.token) // Unary operator
    {
      case TKOp(op):
        if (['--', '++'].contains(op)) op else return postfixExpr;
      default:
        return postfixExpr;
    }
    pos.max = curToken.pos.max;
    nextToken();
    return makeExpr(EUnop(op, true, postfixExpr), pos.min, pos.max);
  }

  function parseBinopMaybe(exprPrecedence:Int, leftHandSide:Expr):Expr
  {
    while (true)
    {
      var precedence:Int = getPrecedence();

      if (precedence < exprPrecedence) return leftHandSide;

      var op:String = switch (curToken.token)
      {
        case TKOp(op):
          op;
        default: error('Expected binary operator but found ${curToken.token.toString()}');
      };
      nextToken();

      var rightHandSide:Expr = parsePrimary();

      var nextPrecedence:Int = getPrecedence();
      var isRightAssociative:Bool = RIGHT_ASSOCIATIVE.contains(op);

      if (precedence < nextPrecedence || isRightAssociative) rightHandSide = parseBinopMaybe(precedence + (isRightAssociative ? 0 : 1), rightHandSide);

      leftHandSide = makeExpr(EBinop(op, leftHandSide, rightHandSide), leftHandSide.pos.min, rightHandSide.pos.max);
    }
  }

  function parseTypePath():TypePath
  {
    var pack:Array<String> = [];
    while (true)
    {
      switch (curToken.token)
      {
        case TKIdent(name):
          pack.push(name);
          nextToken();
          if (!maybe(TKDot)) break;
          nextToken();
        default:
          error('Expected a type path but got ${curToken.token.toString()}');
      }
    }
    var name:String = pack.pop();
    var params:Array<ComplexType> = parseDefinedParams().r;
    return {pack: pack, name: name, params: params};
  }

  function parseDeclaredParams():Array<TypeParam>
  {
    var params:Array<TypeParam> = [];
    if (maybe(TKOp('<')))
    {
      nextToken();
      while (true)
      {
        var name:String = switch (curToken.token)
        {
          case TKIdent(name):
            name;
          default:
            error('Expected an identifier but got ${curToken.token.toString()}');
        }
        nextToken();

        var constraints:Array<ComplexType> = [];
        if (maybe(TKColon))
        {
          nextToken();
          while (true)
          {
            var constraint:ComplexType = parseComplexType();
            constraints.push(constraint);
            if (!maybe(TKOp('&'))) break;
            nextToken();
          }
        }
        params.push({name: name, constraints: constraints});
        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKOp('>'));
      nextToken();
    }
    return params;
  }

  function parseDefinedParams():{r:Array<ComplexType>, pos:Position}
  {
    var pos:Position = Reflect.copy(curToken.pos);
    var params:Array<ComplexType> = [];
    if (maybe(TKOp('<')))
    {
      nextToken();
      while (true)
      {
        var param:ComplexType = parseComplexType();
        params.push(param);
        if (!maybe(TKComma)) break;
        nextToken();
      }
      ensure(TKOp('>'));
      pos.max = curToken.pos.max;
      nextToken();
    }
    return {r: params, pos: pos};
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
      pos: makePos(min, max)
    };
  }

  function makeModuleType(type:ModuleTypeDef, min:Int, max:Int):ModuleType
  {
    return {
      type: type,
      pos: makePos(min, max)
    };
  }

  function makeClassField(name:String, type:ClassFieldType, access:Array<Access>, meta:Metadata, min:Int, max:Int):ClassField
  {
    return {
      name: name,
      type: type,
      access: access,
      meta: meta,
      pos: makePos(min, max)
    };
  }

  function makeComplexType(type:ComplexTypeDef, min:Int, max:Int):ComplexType
  {
    return {
      type: type,
      pos: makePos(min, max)
    };
  }

  function makePos(min:Int, max:Int):Position
  {
    return {
      min: min,
      max: max,
      origin: origin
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
