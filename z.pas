program GenTest;

uses
  ChkMem, SysUtils, Genetics, vvObjs, Classes, utfuncs, os2base, os2def;

type
  Float = Double;

  TIndivRec = packed record
    a1, a2, a3: Float;
  end;

  TTableItem = class
    x, y: Float;
  end;

  TMyComm = class(TCommunity)
  public
    Table: TObjList;
    Log: Text;

    constructor Create(aMaxSize: LongInt; const TableFile: string);
    destructor Destroy; override;

    function Evaluate(var IndivData): TValue; override;
    procedure Comment(const s: string); override;
    procedure WriteStats;
    procedure DumpState;
    procedure RestoreState;
  end;


{-- TMyComm --}
constructor TMyComm.Create(aMaxSize: LongInt; const TableFile: string);
var
  f: Text;
  ti: TTableItem;
  x, y: Float;
begin
  inherited Create(aMaxSize, SizeOf(TIndivRec)*8, 3);

  Table := TObjList.Create;

  Assign(Log, 'z.log');
  try
    Append(Log);
  except
    on E:EInOutError do
      Rewrite(Log);
  end;

  Assign(f, TableFile); Reset(f);
  try
    while not EOF(f) do
    try
      ReadLn(f, x, y);
      ti := TTableItem.Create;
      ti.x := x; ti.y := y;
      Table.Add(ti);
    except
      on E:Exception do ;
    end;
  finally
    Close(f);
  end;
end;
{-}
destructor TMyComm.Destroy;
begin
  FreeObj(Table);

  Close(Log);

  inherited Destroy;
end;
{-}
function TMyComm.Evaluate(var IndivData): TValue;
var
  r: TIndivRec absolute IndivData;

  function f(x: Float): Float;
  begin
    try
      Result := r.a1 * Exp(r.a2 * x) + r.a3;
    except
      on E:Exception do
        Result := 1e100;
    end;
  end;

var
  i: Integer;
  x, y: Float;
begin
  try
    Result := 0;
    for i:=0 to Table.Count-1 do
    try
      x := (Table.Items[i] as TTableItem).x;
      y := (Table.Items[i] as TTableItem).y;
      Result := Result + Abs(f(x) - y);
    except
      on E:Exception do
        Result := Result + 1e100;
    end;
  except
    on E:Exception do ;
  end;
end;
{-}
procedure TMyComm.Comment(const s: string);
begin
  WriteLn(s);
  WriteLn(Log, u2str(uNow), ' þ ', s);
  Flush(Log);
end;
{-}
procedure TMyComm.WriteStats;
var
  pr: ^TIndivRec;
begin
  Comment('stats:');
  pr := (Items[0] as TIndividual).Data;
  Comment('  best individual:');
  Comment('    (' + FloatToStr(pr^.a1) + ',' + FloatToStr(pr^.a2) + ',' + FloatToStr(pr^.a3) + ')');
  Comment('    value: ' + FloatToStr((Items[0] as TIndividual).Value));
  pr := (Items[Count-1] as TIndividual).Data;
  Comment('  worst individual:');
  Comment('    (' + FloatToStr(pr^.a1) + ',' + FloatToStr(pr^.a2) + ',' + FloatToStr(pr^.a3) + ')');
  Comment('    value: ' + FloatToStr((Items[Count-1] as TIndividual).Value));
end;
{-}
procedure TMyComm.DumpState;
var
  f: Text;
  i: Integer;
  pr: ^TIndivRec;
  em: string;
begin
  em := '';
  Comment('dumping state...');
  Assign(f, 'z.dmp'); Rewrite(f);
  try
    WriteLn(f, IndivSize, #9, MaxSize, #9, CrossPtsCount, #9, GenerationNum);
    for i:=0 to Count-1 do
    try
      pr := (Items[i] as TIndividual).Data;
      WriteLn(f, pr^.a1, #9, pr^.a2, #9, pr^.a3);
    except
      on E:Exception do
        if E is EControlC then
        begin
          WriteLn('^C');
          em := E.Message;
        end;
    end;
  finally
    Close(f);
  end;
  Comment('...done');
  if em <> '' then
    raise EControlC.Create(em);
end;
{-}
procedure TMyComm.RestoreState;
var
  f: Text;
  r: TIndivRec;
  aIndivSize: LongInt;
begin
  Assign(f, 'z.dmp');
  try
    Reset(f);
    ReadLn(f, aIndivSize, MaxSize, CrossPtsCount, GenerationNum);
    IndivSize := aIndivSize;
  except
    on E:EInOutError do
      EXIT;
  end;
  Comment('restoring state...');
  try
    FreeAll;
    while not EOF(F) do
    try
      ReadLn(f, r.a1, r.a2, r.a3);
      Add(TIndividual.CreateFilled(Self, r));
    except
      on E:EInOutError do ;
    end;
  finally
    Close(f);
  end;
  Comment('...done');
end;


var
  Comm: TMyComm;

begin
  DosSetPriority(PRTYS_THREAD, 1, 2, 0);
  Randomize;
  //RandSeed := 12345;
  Comm := TMyComm.Create(1000, 'table1.txt');
  try
    Comm.RestoreState;
    Comm.FillWithRandom;
    try
      repeat
        Comm.WriteStats;
        Comm.Iterate;
        Comm.DumpState;
      until False;
    except
      on E:EControlC do
        Comm.Comment('^C pressed, quitting.');
    end;
  finally
    FreeObj(Comm);
  end;
end.
