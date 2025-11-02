unit Genetics;


interface


uses
  Classes, vvObjs, SysUtils;


type
  EGenError = class(Exception);
  ECrossing = class(EGenError);
  EResizeError = class(EGenError);

  TValue = Extended;

  TCommunity = class; // fwd def

  TIndividual = class
    Data: Pointer;
    Evaluated: Boolean;
    fValue: TValue;
    Community: TCommunity;

    constructor Create(aComm: TCommunity; RandomInit: Boolean);
    constructor CreateCrossed(I1, I2: TIndividual; CrossingPos: LongInt);
    constructor CreateFilled(aComm: TCommunity; var aData);
    destructor Destroy; override;

    function GetValue: TValue;
    property Value: TValue read GetValue;
  end;

  TCommunity = class(TObjList)
  protected
    fIndivSize: LongInt; // size of an individual, bits(!)

  public
    MaxSize, CrossPtsCount, GenerationNum: LongInt;

    constructor Create(aMaxSize: LongInt; aIndivSize: LongInt; aCrossPtsCount: LongInt);

    function Evaluate(var IndivData): TValue; virtual; abstract;
    procedure Comment(const s: string); virtual;

    procedure FillWithRandom;
    procedure EvaluateAll;
    procedure SortByValue; // ascending(!)
    procedure DoCrossing;
    procedure Iterate;

    function GetSizeInBytes: LongInt;
    procedure SetIndivSize(NewSize: LongInt);

    property SizeInBytes: LongInt read GetSizeInBytes;
    property IndivSize: LongInt read fIndivSize write SetIndivSize;
  end;


implementation


uses
  utfuncs;


{-- TIndividual --}
constructor TIndividual.Create(aComm: TCommunity; RandomInit: Boolean);
var
  i: LongInt;
begin
  inherited Create;

  Community := aComm;
  GetMem(Data, Community.SizeInBytes);
  if RandomInit then
    for i:=0 to Community.SizeInBytes-1 do
      TByteArray(Data^)[i] := Random(256);
  Evaluated := False;
end;
{-}
constructor TIndividual.CreateFilled(aComm: TCommunity; var aData);
begin
  Create(aComm, False);

  System.Move(aData, Data^, Community.SizeInBytes);
end;
{-}
constructor TIndividual.CreateCrossed(I1, I2: TIndividual; CrossingPos: LongInt);
var
  CrossAtByte: LongInt;
  Mask: Byte;
begin
  if I1.Community <> I2.Community then
    raise ECrossing.Create('can''t cross individuals from different communities');

  if (CrossingPos >= I1.Community.IndivSize) or (CrossingPos < 0) then
    raise ECrossing.Create('crossing position outta range (CrossingPos='
      + IntToStr(CrossingPos) + ', range=0..' + IntToStr(I1.Community.IndivSize-1) + ')'
    );

  Create(I1.Community, False);

  // cross I1 and I2 into myself

  CrossAtByte := CrossingPos shr 3;
  if CrossAtByte <> 0 then
    System.Move(I1.Data^, Data^, CrossAtByte);
  Mask := ($FF00 shr (7 - CrossingPos and $07)) and $FF;
  TByteArray(Data^)[CrossAtByte] :=
    (TByteArray(I1.Data^)[CrossAtByte] and not Mask)
    or
    (TByteArray(I2.Data^)[CrossAtByte] and Mask)
  ;
  if Community.SizeInBytes - CrossAtByte - 1 > 0 then
    System.Move(
      TByteArray(I2.Data^)[CrossAtByte+1],
      TByteArray(Data^)[CrossAtByte+1],
      Community.SizeInBytes - CrossAtByte - 1
    );
end;
{-}
destructor TIndividual.Destroy;
begin
  if Data <> nil then
    FreeMem(Data);

  inherited Destroy;
end;
{-}
function TIndividual.GetValue: TValue;
begin
  if not Evaluated then
  begin
    fValue := Community.Evaluate(Data^);
    Evaluated := True;
  end;
  Result := fValue
end;


{-- TCommunity --}
constructor TCommunity.Create(aMaxSize: LongInt; aIndivSize, aCrossPtsCount: LongInt);
begin
  inherited Create;

  MaxSize := aMaxSize;
  CrossPtsCount := aCrossPtsCount;
  GenerationNum := 0;
  fIndivSize := 0;
  IndivSize := aIndivSize;
end;
{-}
procedure TCommunity.Comment(const s: string);
begin
end;
{-}
procedure TCommunity.FillWithRandom;
var
  i: LongInt;
begin
  Comment('generating ' + IntToStr(MaxSize-Count) + ' random individual(s)...');
  while Count < MaxSize do
    Add(TIndividual.Create(Self, True));
  Comment('...done');
  EvaluateAll;
  SortByValue;
end;
{-}
function TCommunity.GetSizeInBytes;
begin
  Result := (IndivSize + 7) shr 3;
end;
{-}
procedure TCommunity.SetIndivSize(NewSize: LongInt);
begin
  if NewSize < 0 then
    raise EResizeError.Create('can''t set IndivSize to ' + IntToStr(NewSize));

  if IndivSize <> NewSize then
    FreeAll;

  fIndivSize := NewSize;
end;
{-}
  function CommSortCompare(p1, p2: Pointer): Integer;
  var
    v1, v2: TValue;
  begin
    {if (p1 = nil) or (p2 = nil) then
    begin
      Write('*'#7); ReadLn;
    end;}
    try
      v1 := (TObject(p1) as TIndividual).Value;
      v2 := (TObject(p2) as TIndividual).Value;
      if v1 < v2 then
        Result := -1
      else
        if v1 > v2 then
          Result := 1
        else
          Result := 0;
    except
      on E:Exception do
        Result := Random(2)*2 - 1;
    end;
  end;

procedure TCommunity.SortByValue; // ascending(!)
begin
  Comment('sorting...');
  Sort(CommSortCompare);
  Comment('...done');
end;
{-}
procedure TCommunity.EvaluateAll;
var
  i: Integer;
  v: TValue;
begin
  Comment('evaluating...');
  for i:=1 to Count-1 do
  begin
    //Write(i);
    v := (Items[i] as TIndividual).Value;
    //Write(#13);
  end;
  //Write(#27'[K');
  Comment('...done');
end;
{-}
procedure TCommunity.DoCrossing;

  function Cross(i1, i2: TIndividual): TIndividual;
  var
    i, CrossPos: LongInt;
    i3, i4: TIndividual;
  begin
    CrossPos := Random(IndivSize);
    i3 := TIndividual.CreateCrossed(i1, i2, CrossPos);
    i4 := TIndividual.CreateCrossed(i2, i1, CrossPos);
    for i:=2 to CrossPtsCount do
    begin
      CrossPos := Random(IndivSize);
      i1 := i3; i2 := i4;
      i3 := TIndividual.CreateCrossed(i1, i2, CrossPos);
      i4 := TIndividual.CreateCrossed(i2, i1, CrossPos);
      FreeObj(i1); FreeObj(i2);
    end;
    Add(i3);
    Add(i4);
  end;

var
  i: LongInt;
begin
  Comment('crossing...');
  if Count > 1 then
  begin
    for i:=0 to Count-2 do
      Cross(Items[i] as TIndividual, Items[i+1] as TIndividual);
    Cross(Items[0] as TIndividual, Items[Count-1] as TIndividual);
  end;
  Comment('...done');
end;
{-}
procedure TCommunity.Iterate;
var
  i: LongInt;
  uStart: UTime;
begin
  uStart := uNow;
  Comment('* advancing to next generation ('
    + IntToStr(GenerationNum) + ' -> ' + IntToStr(GenerationNum+1) + ')'
  );
  DoCrossing;
  Comment('deleting previous generation...');
  for i:=MaxSize-1 downto 0 do
  begin
    Items[i].Free;
    Items[i] := nil;
  end;
  Pack;
  Comment('...done');
  EvaluateAll;
  SortByValue;
  Comment('deleting bad individuals...');
  for i:=Count-1 downto MaxSize-1 do
  begin
    Items[i].Free;
    Items[i] := nil;
  end;
  Pack;
  Comment('...done');
  FillWithRandom;
  //Add(TIndividual.Create(Self, True));
  Inc(GenerationNum);
  Comment('* GenerationNum=' + IntToStr(GenerationNum) + ' (' +
    IntToStr(uNow-uStart) + ' sec)'
  );
end;


end.
